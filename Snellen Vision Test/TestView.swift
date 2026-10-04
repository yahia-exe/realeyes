import SwiftUI
import Speech
import AVFoundation

// MARK: - Speech engine (plain class, no SwiftUI observation needed)

final class SpeechEngine {
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()
    private var running = false

    func start(onResult: @escaping (String) -> Void) {
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            guard status == .authorized, let self else { return }
            AVAudioApplication.requestRecordPermission { granted in
                guard granted else { return }
                DispatchQueue.main.async { try? self.beginSession(onResult: onResult) }
            }
        }
    }

    private func beginSession(onResult: @escaping (String) -> Void) throws {
        // Reclaim the audio session for recording (overrides any prior .playback session)
        try AVAudioSession.sharedInstance().setCategory(.record, mode: .measurement, options: .duckOthers)
        try AVAudioSession.sharedInstance().setActive(true, options: .notifyOthersOnDeactivation)

        stop()
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        // Tell the recognizer to expect individual letters from the pool
        req.contextualStrings = LETTER_POOL + LETTER_POOL.map { $0.lowercased() }
        req.taskHint = .dictation
        request = req
        task = recognizer?.recognitionTask(with: req) { result, _ in
            guard let result else { return }
            // Pick the highest-confidence alternative, keep all letters for full transparency
            let best = result.transcriptions
                .compactMap { t -> (String, Float)? in
                    let letters = String(t.formattedString.uppercased().filter { $0.isLetter })
                    guard !letters.isEmpty else { return nil }
                    let conf = t.segments.map(\.confidence).reduce(0, +) /
                               Float(max(t.segments.count, 1))
                    return (letters, conf)
                }
                .max(by: { $0.1 < $1.1 })?.0
            if let best { onResult(best) }
        }
        let node = audioEngine.inputNode
        let fmt  = node.outputFormat(forBus: 0)
        node.installTap(onBus: 0, bufferSize: 4096, format: fmt) { buf, _ in req.append(buf) }
        audioEngine.prepare()
        try audioEngine.start()
        running = true
    }

    func stop() {
        guard running else { return }
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        running = false
    }
}

// MARK: - Test view

struct TestView: View {
    let fixedDistance: Double        // arm-length value entered in Setup
    let useCameraDistance: Bool      // true = camera mode, false = fixed
    let inputMode: InputMode
    let onBack: () -> Void
    let onFinish: ([LineResult]) -> Void

    @EnvironmentObject var cam: CameraDistanceManager

    @FocusState private var typingFocused: Bool
    @State private var lines: [TestLine] = buildTestLines()
    @State private var index: Int = 0
    @State private var results: [LineResult] = []
    @State private var typedInput: String = ""
    @State private var lineOutcome: LineOutcome = .pending
    @State private var cardPulse: Bool = false
    @State private var isRecording = false
    @State private var recognizedText = ""
    // Pre-computed bar heights — stable, never change on redraw
    private let barHeights: [CGFloat] = [14, 24, 18, 28, 16, 22, 12, 26]

    // Plain class stored in @State — persists across redraws, no observation needed
    @State private var speech = SpeechEngine()
    // Smoothed distance — only updates when camera distance changes by > 3 inches for 1 second
    @State private var displayDistance: Double = 20
    @State private var distanceUpdateTimer: Timer? = nil

    enum LineOutcome { case pending, pass, fail }

    var current: TestLine? { index < lines.count ? lines[index] : nil }
    var progress: CGFloat { lines.isEmpty ? 0 : CGFloat(index) / CGFloat(lines.count) }

    var effectiveDistance: Double {
        if useCameraDistance {
            return cam.estimatedDistanceIn > 8 ? cam.estimatedDistanceIn : fixedDistance
        }
        return fixedDistance
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            chartCard
            Spacer()
            inputArea
        }
        .onTapGesture { typingFocused = false }
        .onAppear {
            lines = buildTestLines()
            displayDistance = effectiveDistance
        }
        .onChange(of: effectiveDistance) { _, newVal in
            if abs(newVal - displayDistance) > 3 {
                // Only start a timer if one isn't already pending
                if distanceUpdateTimer == nil {
                    distanceUpdateTimer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: false) { _ in
                        DispatchQueue.main.async {
                            displayDistance = effectiveDistance
                            distanceUpdateTimer = nil
                        }
                    }
                }
            } else {
                // Came back within range — cancel any pending update
                distanceUpdateTimer?.invalidate()
                distanceUpdateTimer = nil
            }
        }
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack {
            BackButton(action: onBack)

            VStack(alignment: .leading, spacing: 2) {
                Text("Line \(index + 1) of \(lines.count)")
                    .font(.system(size: 12, design: .rounded))
                    .foregroundColor(.snMuted)
                Text(current?.acuity ?? "—")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(LinearGradient.accentGradient)
            }
            Spacer()
            // Live distance pill
            HStack(spacing: 5) {
                Circle()
                    .fill(cam.faceDetected ? Color.snSuccess : Color.snDanger)
                    .frame(width: 6, height: 6)
                Text(cam.faceDetected
                     ? String(format: "%.0f in", cam.estimatedDistanceIn)
                     : "No face")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(.snMuted)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.snBgCard)
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(Color.snBorder, lineWidth: 1))
            .padding(.trailing, 10)

            ProgressRing(progress: progress).frame(width: 46, height: 46)
        }
        .padding(.horizontal, 24)
        .padding(.top, 60)
        .padding(.bottom, 16)
    }

    // MARK: Chart card

    private var chartCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(Color.white)
                .shadow(color: Color.snAccent.opacity(cardPulse ? 0.25 : 0.08),
                        radius: 30, x: 0, y: 10)
                .overlay(
                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .strokeBorder(Color.snAccent.opacity(0.2), lineWidth: 1)
                )
                .animation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true),
                           value: cardPulse)

            if let line = current {
                let fontSize = snellenFontSize(acuity: line.acuity, distanceInches: displayDistance)
                VStack(spacing: 20) {
                    Text(line.letters.joined(separator: "  "))
                        .font(.system(size: fontSize, weight: .bold, design: .monospaced))
                        .foregroundColor(.black)
                        .lineLimit(1)
                        .fixedSize()          // never clip or compress — true physical size
                        .padding(.horizontal, 24)
                        .id("\(line.id)-\(Int(displayDistance))")

                    if lineOutcome != .pending {
                        HStack(spacing: 6) {
                            Image(systemName: lineOutcome == .pass
                                  ? "checkmark.circle.fill" : "xmark.circle.fill")
                            Text(lineOutcome == .pass ? "Passed" : "Failed")
                        }
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(lineOutcome == .pass ? .snSuccess : .snDanger)
                        .padding(.horizontal, 16).padding(.vertical, 7)
                        .background(Capsule().fill(
                            (lineOutcome == .pass ? Color.snSuccess : Color.snDanger).opacity(0.12)
                        ))
                        .transition(.scale.combined(with: .opacity))
                    }
                }
                .padding(40)
                .animation(.spring(response: 0.35), value: lineOutcome)
            }
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 180)
        .onAppear { cardPulse = true }
    }

    // MARK: Input area

    private var inputArea: some View {
        VStack(spacing: 14) {
            if inputMode == .typing { typingPanel } else { voicePanel }

            Button("Skip this line") { skipLine() }
                .font(.system(size: 13, design: .rounded))
                .foregroundColor(.snMuted.opacity(0.7))
                .padding(.bottom, 32)
        }
        .padding(.horizontal, 20)
    }

    private var typingPanel: some View {
        SnellenCard {
            VStack(spacing: 14) {
                TextField("TYPE LETTERS HERE…", text: $typedInput)
                    .font(.system(size: 28, weight: .bold, design: .monospaced))
                    .multilineTextAlignment(.center)
                    .foregroundColor(.white)
                    .focused($typingFocused)
                    #if os(iOS)
                    .textInputAutocapitalization(.characters)
                    #endif
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .submitLabel(.done)
                    #endif
                    .onChange(of: typedInput) { _, val in
                        let up = val.uppercased()
                        if up != val { typedInput = up }
                    }
                    .onSubmit { submitAnswer() }

                Divider().background(Color.snBorder)

                Button(action: submitAnswer) {
                    Text("Submit")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(LinearGradient.accentGradient)
                        .clipShape(Capsule())
                }
                .disabled(typedInput.isEmpty)
                .opacity(typedInput.isEmpty ? 0.5 : 1)
            }
        }
    }

    private var voicePanel: some View {
        SnellenCard {
            VStack(spacing: 16) {

                // Fixed-height display area — never resizes
                ZStack {
                    // Recognized text + restart (shown when there's text)
                    HStack(alignment: .center, spacing: 12) {
                        Text(recognizedText.isEmpty ? " " : recognizedText)
                            .font(.system(size: 28, weight: .bold, design: .monospaced))
                            .foregroundColor(.snAccent)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .opacity(recognizedText.isEmpty ? 0 : 1)

                        Button(action: restartRecording) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.snMuted)
                                .padding(10)
                                .background(Color.snBgBase)
                                .clipShape(Circle())
                                .overlay(Circle().strokeBorder(Color.snBorder, lineWidth: 1))
                        }
                        .opacity(recognizedText.isEmpty ? 0 : 1)
                    }

                    // Waveform bars (shown while recording and no text yet)
                    HStack(spacing: 5) {
                        ForEach(barHeights.indices, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Color.snAccent)
                                .frame(width: 4, height: barHeights[i])
                                .animation(
                                    .easeInOut(duration: Double.random(in: 0.35...0.55))
                                        .repeatForever(autoreverses: true)
                                        .delay(Double(i) * 0.08),
                                    value: isRecording
                                )
                        }
                        Text("Listening…")
                            .font(.system(size: 14, design: .rounded))
                            .foregroundColor(.snMuted)
                            .padding(.leading, 4)
                    }
                    .opacity(isRecording && recognizedText.isEmpty ? 1 : 0)
                }
                .frame(height: 40)
                .animation(.easeInOut(duration: 0.2), value: recognizedText.isEmpty)

                // Mic button — fixed size, never shifts layout
                Button(action: toggleRecording) {
                    HStack(spacing: 10) {
                        Image(systemName: isRecording ? "stop.circle.fill" : "mic.fill")
                            .font(.system(size: 18))
                        Text(isRecording ? "Stop & Submit" : "Tap to Speak")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(isRecording ? .white : .black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(isRecording ? Color.snDanger : Color.snAccent)
                    .clipShape(Capsule())
                    .shadow(color: (isRecording ? Color.snDanger : Color.snAccent).opacity(0.45),
                            radius: 14)
                }
                .animation(.spring(response: 0.3), value: isRecording)
            }
        }
    }

    // MARK: Logic

    func submitAnswer() {
        guard let line = current else { return }
        let input = inputMode == .typing ? typedInput : recognizedText
        let strict = index < 3   // lines 1–3 (20/200, 20/100, 20/70): zero errors required
        let (errors, passed) = scoreLine(expected: line.letters, input: input, strict: strict)
        results.append(LineResult(acuity: line.acuity, letters: line.letters,
                                  userInput: input, errors: errors, passed: passed))
        withAnimation(.spring()) { lineOutcome = passed ? .pass : .fail }
        speech.stop(); isRecording = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { advance() }
    }

    func advance() {
        withAnimation(.spring()) { lineOutcome = .pending }
        typedInput = ""; recognizedText = ""
        if index + 1 >= lines.count { onFinish(results) }
        else { withAnimation(.spring(response: 0.4)) { index += 1 } }
    }

    func skipLine() {
        guard let line = current else { return }
        results.append(LineResult(acuity: line.acuity, letters: line.letters,
                                  userInput: "", errors: line.letters.count, passed: false))
        advance()
    }

    func toggleRecording() {
        if isRecording {
            speech.stop(); isRecording = false
            if !recognizedText.isEmpty { submitAnswer() }
        } else {
            speech.start { text in DispatchQueue.main.async { self.recognizedText = text } }
            isRecording = true
        }
    }

    func restartRecording() {
        speech.stop()
        recognizedText = ""
        isRecording = false
        // Brief delay so the audio session resets cleanly
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            speech.start { text in DispatchQueue.main.async { self.recognizedText = text } }
            isRecording = true
        }
    }
}

// MARK: - Progress ring

private struct ProgressRing: View {
    let progress: CGFloat
    var body: some View {
        ZStack {
            Circle().stroke(Color.snBorder, lineWidth: 4)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(LinearGradient.accentGradient,
                        style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(), value: progress)
            Text("\(Int(progress * 100))%")
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundColor(.snMuted)
        }
    }
}

#Preview {
    ZStack {
        AmbientBackground()
        TestView(fixedDistance: 20, useCameraDistance: false, inputMode: .typing, onBack: {}, onFinish: { _ in })
            .environmentObject(CameraDistanceManager())
    }
}
