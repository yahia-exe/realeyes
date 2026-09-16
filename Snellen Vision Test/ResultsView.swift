import SwiftUI
import FirebaseAuth

struct ResultsView: View {
    let results: [LineResult]
    let eye: String
    let correction: String
    let onRetake: () -> Void
    let onHome: () -> Void
    var onHistory: (() -> Void)? = nil

    @EnvironmentObject var auth: AuthManager
    @State private var saved = false

    // MARK: - Email state
    private enum MailState: Equatable {
        case idle, sending, sent, failed(String)
        static func == (lhs: MailState, rhs: MailState) -> Bool {
            switch (lhs, rhs) {
            case (.idle, .idle), (.sending, .sending), (.sent, .sent): return true
            case (.failed(let a), .failed(let b)): return a == b
            default: return false
            }
        }
    }
    @State private var mailState: MailState = .idle

    private var best: String { bestAcuity(from: results) }
    private var passed: Int  { results.filter(\.passed).count }
    private var interp: (label: String, color: String) { interpretAcuity(best) }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 22) {

                // ── Score hero ───────────────────────────────────────────────
                VStack(spacing: 14) {
                    scoreCircle
                        .padding(.top, 64)

                    Text("Test Complete")
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .foregroundColor(.white)

                    HStack(spacing: 6) {
                        eyeTag
                        correctionTag
                        passTag
                    }
                }

                // ── Interpretation ───────────────────────────────────────────
                SnellenCard {
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 20))
                            .foregroundStyle(LinearGradient.accentGradient)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("What this means")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundColor(.snSubtext)
                            Text(interp.label)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundColor(interpretColor)
                                .lineSpacing(2)
                        }
                    }
                }

                // ── Line breakdown ───────────────────────────────────────────
                SnellenCard {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionLabel(text: "LINE BREAKDOWN")

                        ForEach(Array(results.enumerated()), id: \.element.id) { i, result in
                            VStack(spacing: 0) {
                                HStack(spacing: 10) {
                                    // pass/fail dot
                                    Circle()
                                        .fill(result.passed ? Color.snSuccess : Color.snDanger)
                                        .frame(width: 8, height: 8)

                                    Text(result.acuity)
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                        .foregroundColor(.white)
                                        .frame(width: 62, alignment: .leading)

                                    Text(result.letters.joined(separator: " "))
                                        .font(.system(size: 13, design: .monospaced))
                                        .foregroundColor(.snMuted)

                                    Spacer()

                                    errBadge(result.errors)
                                }
                                .padding(.vertical, 8)

                                if i < results.count - 1 {
                                    Divider().background(Color.snBorder.opacity(0.5))
                                }
                            }
                        }
                    }
                }

                // ── Disclaimer ───────────────────────────────────────────────
                SnellenCard(padding: 16) {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.snAccent.opacity(0.7))
                            .font(.system(size: 14))
                        Text("This is a screening tool only and does not replace a professional eye examination.")
                            .font(.system(size: 12, design: .rounded))
                            .foregroundColor(.snMuted)
                            .lineSpacing(3)
                    }
                }

                // ── Actions ──────────────────────────────────────────────────
                VStack(spacing: 12) {
                    PrimaryButton(label: "Retake Test", icon: "arrow.clockwise", action: onRetake)

                    // Email results button — signed-in users only
                    if auth.currentUser?.email != nil && !auth.isGuest {
                        emailButton
                    } else if auth.isGuest {
                        Button { auth.signOut() } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "person.crop.circle.badge.plus")
                                    .font(.system(size: 14))
                                Text("Sign in to save & email results")
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                            }
                            .foregroundColor(.snMuted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Color.snBgCard)
                            .clipShape(Capsule())
                            .overlay(Capsule().strokeBorder(Color.snBorder, lineWidth: 1))
                        }
                    }

                    if let onHistory {
                        GhostButton(label: "View History", action: onHistory)
                    }
                    GhostButton(label: "Back to Home", action: onHome)
                }
                .padding(.bottom, 48)
            }
            .padding(.horizontal, 20)
        }
        .onAppear {
            guard !saved, auth.currentUser != nil, !auth.isGuest else { return }
            saved = true
            Task { await auth.saveResult(eye: eye, correction: correction, results: results) }
        }
    }

    // MARK: - Email sub-view

    private var emailButton: some View {
        Button {
            guard mailState == .idle else { return }
            Task { await sendResultsEmail() }
        } label: {
            HStack(spacing: 8) {
                Group {
                    if mailState == .sending {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(.snMuted)
                            .scaleEffect(0.85)
                    } else {
                        Image(systemName: mailState == .sent ? "checkmark.circle.fill" : "envelope")
                            .font(.system(size: 15))
                            .foregroundColor(mailState == .sent ? .snSuccess : .snMuted)
                    }
                }
                Text(buttonLabel)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundColor(mailState == .sent ? .snSuccess : .snMuted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color.snBgCard)
            .clipShape(Capsule())
            .overlay(
                Capsule().strokeBorder(
                    mailState == .sent ? Color.snSuccess.opacity(0.5) : Color.snBorder,
                    lineWidth: 1
                )
            )
        }
        .disabled(mailState != .idle)
        .animation(.spring(response: 0.3), value: mailState)
    }

    private var buttonLabel: String {
        switch mailState {
        case .idle:           return "Email My Results"
        case .sending:        return "Sending…"
        case .sent:           return "Results Sent!"
        case .failed(let e):  return e
        }
    }

    private func sendResultsEmail() async {
        guard let email = auth.currentUser?.email else { return }
        mailState = .sending
        do {
            try await EmailService.sendHTML(
                to: email,
                subject: "Your RealEyes Vision Test Results",
                html: buildResultsHTML(results: results, eye: eye, correction: correction)
            )
            mailState = .sent
        } catch {
            mailState = .failed(error.localizedDescription)
            // Reset after 4 seconds so the user can retry
            try? await Task.sleep(for: .seconds(4))
            if case .failed = mailState { mailState = .idle }
        }
    }

    // MARK: - Sub-views

    private var scoreCircle: some View {
        ZStack {
            Circle()
                .fill(Color.snAccent.opacity(0.08))
                .frame(width: 160, height: 160)
                .blur(radius: 30)

            Circle()
                .fill(Color.snBgCard)
                .frame(width: 130, height: 130)
                .overlay(
                    Circle()
                        .strokeBorder(LinearGradient.accentGradient, lineWidth: 2)
                )
                .shadow(color: Color.snAccent.opacity(0.3), radius: 20)

            VStack(spacing: 2) {
                Text(best)
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .foregroundStyle(LinearGradient.accentGradient)
                Text("Best Acuity")
                    .font(.system(size: 11, design: .rounded))
                    .foregroundColor(.snMuted)
            }
        }
    }

    private var eyeTag: some View {
        tag(icon: "eye.fill", label: eye)
    }

    private var correctionTag: some View {
        tag(icon: "eyeglasses", label: correction.replacingOccurrences(of: "Without ", with: "No "))
    }

    private var passTag: some View {
        tag(icon: "checkmark", label: "\(passed)/\(results.count) passed")
    }

    private func tag(icon: String, label: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 10))
            Text(label).font(.system(size: 11, design: .rounded))
        }
        .foregroundColor(.snSubtext)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            Capsule().fill(Color.snBgCard)
                .overlay(Capsule().strokeBorder(Color.snBorder, lineWidth: 1))
        )
    }

    private func errBadge(_ count: Int) -> some View {
        let c: Color = count == 0 ? .snSuccess : count <= 1 ? .snAccent : .snDanger
        return Text(count == 0 ? "Perfect" : "\(count) err")
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundColor(c)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Capsule().fill(c.opacity(0.14)))
    }

    private var interpretColor: Color {
        switch interp.color {
        case "success": return .snSuccess
        case "accent":  return .snAccent
        case "danger":  return .snDanger
        default:        return .snMuted
        }
    }
}

#Preview {
    let mockResults = SNELLEN_LEVELS.map { level in
        LineResult(
            acuity: level.acuity,
            letters: (0..<level.letterCount).map { _ in LETTER_POOL.randomElement()! },
            userInput: "EFPT",
            errors: [0, 0, 1, 2, 0, 1, 0, 2, 3].randomElement()!,
            passed: Bool.random()
        )
    }
    ZStack {
        AmbientBackground()
        ResultsView(
            results: mockResults,
            eye: "Both Eyes",
            correction: "Without Correction",
            onRetake: {},
            onHome: {}
        )
        .environmentObject(AuthManager())
    }
}
