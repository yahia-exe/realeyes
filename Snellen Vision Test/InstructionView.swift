import SwiftUI
import AVFoundation

struct InstructionView: View {
    let selectedEye: String
    let inputMode: InputMode
    let onBack: () -> Void
    let onBegin: () -> Void

    @State private var spoken = false
    @State private var pulse = false
    @State private var voice: AVSpeechSynthesisVoice? = nil
    @State private var audioPlayer: AVAudioPlayer? = nil

    private let synthesizer = AVSpeechSynthesizer()

    // Map (eye, mode) → bundled MP3 filename
    private var audioFilename: String? {
        switch (selectedEye, inputMode) {
        case ("Both Eyes", .typing):  return "instructions_both_typing"
        case ("Both Eyes", .voice):   return "instructions_both_voice"
        case ("Left Eye",  .typing):  return "instructions_left_typing"
        case ("Left Eye",  .voice):   return "instructions_left_voice"
        case ("Right Eye", .typing): return "instructions_right_typing"
        case ("Right Eye", .voice):  return "instructions_right_voice"
        default: return nil
        }
    }

    private var eyeInstruction: String {
        switch selectedEye {
        case "Left Eye":  return "Cover your right eye."
        case "Right Eye": return "Cover your left eye."
        default:          return "Keep both eyes open."
        }
    }

    private var inputInstruction: String {
        inputMode == .typing
            ? "Type the letters you see and press Submit."
            : "Say the letters you see and press Submit."
    }

    private var eyeIcon: String {
        selectedEye == "Both Eyes" ? "eyes" : "eye.slash"
    }

    var body: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 0) {

                // ── Back button ───────────────────────────────────────
                HStack {
                    BackButton(action: {
                        audioPlayer?.stop()
                        synthesizer.stopSpeaking(at: .immediate)
                        resetAudioSession()
                        onBack()
                    })
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 56)

                Spacer()

                // ── Icon ──────────────────────────────────────────────
                ZStack {
                    Circle()
                        .fill(Color.snAccent.opacity(pulse ? 0.18 : 0.08))
                        .frame(width: 160, height: 160)
                        .animation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true), value: pulse)
                    Circle()
                        .fill(LinearGradient.accentGradientDiag.opacity(0.3))
                        .frame(width: 100, height: 100)
                        .overlay(Circle().strokeBorder(Color.snAccent.opacity(0.5), lineWidth: 1.2))
                    Image(systemName: eyeIcon)
                        .font(.system(size: 42))
                        .foregroundStyle(LinearGradient.accentGradient)
                }
                .padding(.bottom, 48)

                // ── Instructions ──────────────────────────────────────
                VStack(spacing: 28) {
                    instructionRow(number: "1", text: eyeInstruction,    icon: eyeIcon)
                    instructionRow(number: "2", text: inputInstruction,   icon: inputMode == .typing ? "keyboard" : "mic.fill")
                    instructionRow(number: "3", text: "Answer each line to the best of your ability and view your results at the end.", icon: "list.bullet.clipboard")
                }
                .padding(.horizontal, 32)

                Spacer()

                // ── Begin button ──────────────────────────────────────
                VStack(spacing: 10) {
                    PrimaryButton(label: "Begin Test", icon: "play.fill") {
                        audioPlayer?.stop()
                        synthesizer.stopSpeaking(at: .immediate)
                        resetAudioSession()
                        onBegin()
                    }
                    .padding(.horizontal, 24)

                    if !spoken {
                        Text("Reading instructions aloud…")
                            .font(.system(size: 12, design: .rounded))
                            .foregroundColor(.snMuted.opacity(0.6))
                    }
                }
                .padding(.bottom, 56)
            }
        }
        .onAppear {
            pulse = true
            if let filename = audioFilename,
               let url = Bundle.main.url(forResource: filename, withExtension: "mp3") {
                playAudio(url: url)
            } else {
                loadVoiceThenSpeak()
            }
        }
        .onDisappear {
            // Only deactivate session if audio is still playing (not already stopped by a button tap)
            if let player = audioPlayer, player.isPlaying {
                player.stop()
                resetAudioSession()
            }
            audioPlayer = nil
            synthesizer.stopSpeaking(at: .immediate)
        }
    }

    // MARK: - Row builder

    @ViewBuilder
    private func instructionRow(number: String, text: String, icon: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.snAccent.opacity(0.15))
                    .frame(width: 36, height: 36)
                Text(number)
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundColor(.snAccent)
            }
            Text(text)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Audio file playback

    private func playAudio(url: URL) {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: .duckOthers)
        try? AVAudioSession.sharedInstance().setActive(true)
        audioPlayer = try? AVAudioPlayer(contentsOf: url)
        audioPlayer?.play()
        // Mark as spoken after estimated duration so the hint disappears
        let duration = audioPlayer?.duration ?? 8
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) { spoken = true }
    }

    // MARK: - TTS

    private func loadVoiceThenSpeak() {
        if #available(iOS 17.0, *) {
            AVSpeechSynthesizer.requestPersonalVoiceAuthorization { status in
                DispatchQueue.main.async {
                    if status == .authorized,
                       let pv = AVSpeechSynthesisVoice.speechVoices().first(where: { $0.voiceTraits.contains(.isPersonalVoice) }) {
                        self.voice = pv
                    } else {
                        self.voice = Self.bestAvailableVoice()
                    }
                    self.speak()
                }
            }
        } else {
            voice = Self.bestAvailableVoice()
            speak()
        }
    }

    private static func bestAvailableVoice() -> AVSpeechSynthesisVoice? {
        let all = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("en-US") }
        // Premium neural voices sound genuinely human — user must download one in
        // Settings → Accessibility → Spoken Content → Voices → English
        if let premium = all.first(where: { $0.quality == .premium }) { return premium }
        if let enhanced = all.first(where: { $0.quality == .enhanced }) { return enhanced }
        // Last resort: try known Siri-bundle identifiers
        let siriIDs = ["com.apple.ttsbundle.siri_female_en-US_compact",
                       "com.apple.ttsbundle.siri_male_en-US_compact"]
        return siriIDs.compactMap { AVSpeechSynthesisVoice(identifier: $0) }.first
            ?? AVSpeechSynthesisVoice(language: "en-US")
    }

    private func speak() {
        let eyeLine: String = {
            switch selectedEye {
            case "Left Eye":  return "Cover your right eye."
            case "Right Eye": return "Cover your left eye."
            default:          return "Keep both eyes open."
            }
        }()
        let inputLine = inputMode == .typing
            ? "Type the letters you see and press Submit."
            : "Say the letters you see and press Submit."
        let script = "\(eyeLine) \(inputLine) Answer each line to the best of your ability, and view your results at the end."

        let utt = AVSpeechUtterance(string: script)
        utt.voice = voice
        utt.rate = 0.50
        utt.pitchMultiplier = 1.0
        utt.volume = 1.0

        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: .duckOthers)
        try? AVAudioSession.sharedInstance().setActive(true)

        synthesizer.speak(utt)
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { spoken = true }
    }

    // Relinquish audio session so SpeechEngine can claim the microphone
    private func resetAudioSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
