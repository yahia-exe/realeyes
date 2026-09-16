import SwiftUI
import AVFoundation

enum DistanceMode { case manual, camera }

struct SetupView: View {
    @Binding var selectedEye: String
    @Binding var visionCorrection: String
    @Binding var inputMode: InputMode
    let onBack: () -> Void
    let onContinue: (Double, Bool) -> Void   // (distance, useCameraDistance)

    @State private var viewingDistance: Double = 0
    @State private var distanceMode: DistanceMode = .manual
    @State private var inputText: String = ""
    @State private var inputError: String? = nil
    @FocusState private var fieldFocused: Bool
    @StateObject private var cam = CameraDistanceManager()
    @State private var audioPlayer: AVAudioPlayer?

    let eyeOptions = [
        ("Both Eyes", "eyes"),
        ("Left Eye",  "eye"),
        ("Right Eye", "eye"),
    ]
    let correctionOptions = [
        ("Without Correction", "eye.slash"),
        ("With Glasses",       "eyeglasses"),
        ("With Contacts",      "circle.circle"),
    ]

    var cmLabel: String {
        guard viewingDistance > 0 else { return "" }
        return String(format: "≈ %.0f cm", viewingDistance * 2.54)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {

                // ── Back + Header ────────────────────────────────────────────
                HStack {
                    BackButton(action: onBack)
                    Spacer()
                }
                .padding(.top, 56)

                VStack(spacing: 6) {
                    Text("Setup")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text("Personalise your test before starting")
                        .font(.system(size: 14, design: .rounded))
                        .foregroundColor(.snMuted)
                }
                .padding(.bottom, 4)

                // ── How it works ─────────────────────────────────────────────
                SnellenCard {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionLabel(text: "HOW IT WORKS")
                        InstructionRow(number: "1",
                            text: "Set your viewing distance — type your arm length or use the camera to detect it automatically")
                        InstructionRow(number: "2",
                            text: "Hold your phone at that distance and read each line of letters")
                        InstructionRow(number: "3",
                            text: "The smallest line you pass represents your visual acuity")
                    }
                }

                // ── Distance card ────────────────────────────────────────────
                SnellenCard {
                    VStack(alignment: .leading, spacing: 16) {
                        SectionLabel(text: "VIEWING DISTANCE")

                        // Mode toggle
                        HStack(spacing: 0) {
                            modeTab("Arm Length", icon: "ruler", mode: .manual)
                            modeTab("Camera",     icon: "camera.fill", mode: .camera)
                        }
                        .background(Color.snBgBase)
                        .clipShape(Capsule())
                        .overlay(Capsule().strokeBorder(Color.snBorder, lineWidth: 1))

                        if distanceMode == .manual {
                            manualInput
                        } else {
                            cameraInput
                        }
                    }
                }

                // ── Eye selection ────────────────────────────────────────────
                SnellenCard {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionLabel(text: "EYE TO TEST")
                        ForEach(eyeOptions, id: \.0) { label, icon in
                            SelectionRow(label: label, icon: icon,
                                         isSelected: selectedEye == label,
                                         onTap: { selectedEye = label })
                        }
                    }
                }

                // ── Vision correction ────────────────────────────────────────
                SnellenCard {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionLabel(text: "VISION CORRECTION")
                        ForEach(correctionOptions, id: \.0) { label, icon in
                            SelectionRow(label: label, icon: icon,
                                         isSelected: visionCorrection == label,
                                         onTap: { visionCorrection = label })
                        }
                    }
                }

                // ── Input mode ───────────────────────────────────────────────
                SnellenCard {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionLabel(text: "ANSWER MODE")
                        SelectionRow(label: "Type answers", icon: "keyboard",
                                     isSelected: inputMode == .typing,
                                     onTap: { inputMode = .typing })
                        SelectionRow(label: "Speak answers", icon: "mic.fill",
                                     isSelected: inputMode == .voice,
                                     onTap: { inputMode = .voice })
                    }
                }

                // ── CTA ──────────────────────────────────────────────────────
                PrimaryButton(label: "Start Test", icon: "arrow.right") {
                    fieldFocused = false
                    if viewingDistance <= 0 {
                        withAnimation {
                            inputError = distanceMode == .manual
                                ? "Please enter your arm length first"
                                : "No face detected — move into frame"
                        }
                    } else {
                        cam.stop()
                        audioPlayer?.stop()
                        audioPlayer = nil
                        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
                        onContinue(viewingDistance, distanceMode == .camera)
                    }
                }
                .padding(.top, 4)
                .padding(.bottom, 48)
            }
            .padding(.horizontal, 20)
        }
        #if os(iOS)
        .scrollDismissesKeyboard(.immediately)
        #endif
        .onTapGesture { fieldFocused = false }
        .onAppear {
            if viewingDistance > 0 { inputText = "\(Int(viewingDistance))" }
            playHowItWorks()
        }
        .onDisappear {
            cam.stop()
            // Only stop audio if it's still playing (not already stopped by the Start Test button)
            if let player = audioPlayer, player.isPlaying {
                player.stop()
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
            audioPlayer = nil
        }
        .onChange(of: cam.estimatedDistanceIn) { _, dist in
            if distanceMode == .camera && dist > 0 {
                viewingDistance = dist
            }
        }
        .onChange(of: distanceMode) { _, mode in
            if mode == .camera {
                viewingDistance = 0
                cam.start()
            } else {
                cam.stop()
                viewingDistance = 0
                inputText = ""
            }
        }
    }

    // MARK: - How it works audio

    private func playHowItWorks() {
        guard let url = Bundle.main.url(forResource: "setup_how_it_works", withExtension: "mp3") else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: .duckOthers)
        try? AVAudioSession.sharedInstance().setActive(true)
        audioPlayer = try? AVAudioPlayer(contentsOf: url)
        audioPlayer?.play()
    }

    // MARK: - Mode tab button

    private func modeTab(_ label: String, icon: String, mode: DistanceMode) -> some View {
        Button {
            withAnimation(.spring(response: 0.3)) { distanceMode = mode }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 13))
                Text(label).font(.system(size: 14, weight: .semibold, design: .rounded))
            }
            .foregroundColor(distanceMode == mode ? .black : .snMuted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(distanceMode == mode ? Color.snAccent : Color.clear)
            .clipShape(Capsule())
        }
    }

    // MARK: - Manual arm-length input

    private var manualInput: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Big number display
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(viewingDistance > 0 ? "\(Int(viewingDistance))" : "—")
                    .font(.system(size: 52, weight: .black, design: .rounded))
                    .foregroundStyle(viewingDistance > 0
                        ? AnyShapeStyle(LinearGradient.accentGradient)
                        : AnyShapeStyle(Color.snMuted))
                    .contentTransition(.numericText())
                Text("in")
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .foregroundColor(.snAccent.opacity(viewingDistance > 0 ? 1 : 0.3))
                Spacer()
                if viewingDistance > 0 {
                    Text(cmLabel)
                        .font(.system(size: 14, design: .rounded))
                        .foregroundColor(.snMuted)
                        .transition(.opacity)
                }
            }
            .animation(.spring(response: 0.3), value: viewingDistance)

            // Text field
            HStack(spacing: 12) {
                TextField("e.g. 20", text: $inputText)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                    .focused($fieldFocused)
                    .onChange(of: inputText) { _, _ in
                        inputError = nil
                        applyInput()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.snBgBase)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(
                                        inputError != nil ? Color.snDanger
                                            : fieldFocused ? Color.snAccent : Color.snBorder,
                                        lineWidth: 1
                                    )
                            )
                    )
                    .animation(.easeInOut(duration: 0.15), value: fieldFocused)

                Text("inches")
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(.snMuted)
            }

            if let err = inputError {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.circle.fill").font(.system(size: 12))
                    Text(err).font(.system(size: 12, design: .rounded))
                }
                .foregroundColor(.snDanger)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            HStack(spacing: 6) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 11))
                    .foregroundColor(.snAccent.opacity(0.7))
                Text("Measure from your eye to your outstretched hand — typically 18–24 inches")
                    .font(.system(size: 12, design: .rounded))
                    .foregroundColor(.snMuted)
                    .lineSpacing(2)
            }
        }
    }

    // MARK: - Camera distance view

    private var cameraInput: some View {
        VStack(spacing: 12) {
            if cam.permissionDenied {
                // Permission denied state
                VStack(spacing: 10) {
                    Image(systemName: "camera.slash.fill")
                        .font(.system(size: 32))
                        .foregroundColor(.snMuted)
                    Text("Camera access denied")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.snSubtext)
                    Text("Go to Settings → Privacy → Camera to allow access")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.snMuted)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
            } else {
                // Camera preview + distance overlay
                ZStack(alignment: .bottom) {
                    CameraPreview(session: cam.previewSession)
                        .frame(height: 200)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(Color.snBorder, lineWidth: 1)
                        )

                    // Distance pill overlay
                    VStack(spacing: 4) {
                        if cam.faceDetected {
                            HStack(spacing: 6) {
                                Circle().fill(Color.snSuccess).frame(width: 7, height: 7)
                                Text(String(format: "%.0f in  •  %.0f cm",
                                            cam.estimatedDistanceIn,
                                            cam.estimatedDistanceIn * 2.54))
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundColor(.white)
                            }
                        } else {
                            HStack(spacing: 6) {
                                Circle().fill(Color.snDanger).frame(width: 7, height: 7)
                                Text("No face detected — look at the camera")
                                    .font(.system(size: 13, design: .rounded))
                                    .foregroundColor(.white)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .padding(.bottom, 10)
                }

                // Live acuity display
                if cam.faceDetected && cam.estimatedDistanceIn > 0 {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(Int(cam.estimatedDistanceIn))")
                            .font(.system(size: 48, weight: .black, design: .rounded))
                            .foregroundStyle(LinearGradient.accentGradient)
                            .contentTransition(.numericText())
                        Text("in")
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .foregroundColor(.snAccent)
                        Spacer()
                        Text(String(format: "≈ %.0f cm", cam.estimatedDistanceIn * 2.54))
                            .font(.system(size: 14, design: .rounded))
                            .foregroundColor(.snMuted)
                    }
                    .animation(.spring(response: 0.4), value: cam.estimatedDistanceIn)
                }
            }

            HStack(spacing: 6) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 11))
                    .foregroundColor(.snAccent.opacity(0.7))
                Text("Point the front camera at your face. Distance updates live.")
                    .font(.system(size: 12, design: .rounded))
                    .foregroundColor(.snMuted)
                    .lineSpacing(2)
            }
        }
    }

    // MARK: - Input validation

    private func applyInput() {
        let cleaned = inputText.trimmingCharacters(in: .whitespaces)
        guard !cleaned.isEmpty else { viewingDistance = 0; return }
        if let val = Double(cleaned) {
            if val < 8        { inputError = "Too short — minimum 8 inches";  viewingDistance = 0 }
            else if val > 60  { inputError = "Too far — maximum 60 inches";   viewingDistance = 0 }
            else              { viewingDistance = val; inputError = nil }
        } else {
            inputError = "Enter a number (e.g. 20)"
            viewingDistance = 0
        }
    }
}

#Preview {
    ZStack {
        AmbientBackground()
        SetupView(
            selectedEye: .constant("Both Eyes"),
            visionCorrection: .constant("Without Correction"),
            inputMode: .constant(.typing),
            onBack: {},
            onContinue: { _, _ in }
        )
    }
}
