import SwiftUI
import FirebaseAuth

struct HistoryView: View {
    @EnvironmentObject var auth: AuthManager
    @Environment(\.dismiss) private var dismiss
    @State private var selected: SavedResult? = nil

    private let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 0) {
                // ── Header ───────────────────────────────────────────────────
                HStack {
                    BackButton(action: { dismiss() })

                    VStack(alignment: .leading, spacing: 4) {
                        Text("History")
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        if let email = auth.currentUser?.email {
                            Text(email)
                                .font(.system(size: 12, design: .rounded))
                                .foregroundColor(.snMuted)
                        }
                    }
                    Spacer()
                    Button {
                        auth.signOut()
                        dismiss()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .font(.system(size: 13))
                            Text("Sign Out")
                                .font(.system(size: 13, design: .rounded))
                        }
                        .foregroundColor(.snDanger)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.snDanger.opacity(0.1))
                        .clipShape(Capsule())
                        .overlay(Capsule().strokeBorder(Color.snDanger.opacity(0.3), lineWidth: 1))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 60)
                .padding(.bottom, 20)

                // ── List ─────────────────────────────────────────────────────
                if auth.history.isEmpty {
                    Spacer()
                    VStack(spacing: 12) {
                        Image(systemName: "clock.badge.questionmark")
                            .font(.system(size: 40))
                            .foregroundColor(.snMuted)
                        Text("No tests saved yet")
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .foregroundColor(.snSubtext)
                        Text("Complete a test to see your history here")
                            .font(.system(size: 13, design: .rounded))
                            .foregroundColor(.snMuted)
                            .multilineTextAlignment(.center)
                    }
                    Spacer()
                } else {
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 12) {
                            ForEach(auth.history) { result in
                                Button { selected = result } label: {
                                    historyRow(result)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 40)
                    }
                }
            }
        }
        .sheet(item: $selected) { result in
            HistoryDetailView(result: result)
                .environmentObject(auth)
        }
    }

    // MARK: - Row

    private func historyRow(_ result: SavedResult) -> some View {
        SnellenCard {
            HStack(spacing: 14) {
                // Acuity badge
                VStack(spacing: 2) {
                    Text(result.bestAcuity)
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .foregroundStyle(LinearGradient.accentGradient)
                    Text("acuity")
                        .font(.system(size: 9, design: .rounded))
                        .foregroundColor(.snMuted)
                }
                .frame(width: 64)

                // Divider
                Rectangle()
                    .fill(Color.snBorder)
                    .frame(width: 1, height: 44)

                // Details
                VStack(alignment: .leading, spacing: 5) {
                    Text(dateFormatter.string(from: result.date))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)

                    HStack(spacing: 6) {
                        miniTag(result.eye)
                        miniTag(result.correction.replacingOccurrences(of: "Without ", with: "No "))
                    }
                }

                Spacer()

                // Pass count
                VStack(spacing: 2) {
                    Text("\(result.passedLines)/\(result.totalLines)")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(result.passedLines >= result.totalLines / 2 ? .snSuccess : .snDanger)
                    Text("passed")
                        .font(.system(size: 9, design: .rounded))
                        .foregroundColor(.snMuted)
                }
            }
        }
    }

    private func miniTag(_ label: String) -> some View {
        Text(label)
            .font(.system(size: 10, design: .rounded))
            .foregroundColor(.snMuted)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Color.snBgBase)
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(Color.snBorder, lineWidth: 1))
    }
}

#Preview {
    HistoryView().environmentObject(AuthManager())
}

// MARK: - History detail sheet

struct HistoryDetailView: View {
    let result: SavedResult
    @EnvironmentObject var auth: AuthManager
    @Environment(\.dismiss) private var dismiss

    // Email state
    private enum MailState: Equatable {
        case idle, sending, sent, failed(String)
        static func == (lhs: MailState, rhs: MailState) -> Bool {
            switch (lhs, rhs) {
            case (.idle,.idle),(.sending,.sending),(.sent,.sent): return true
            case (.failed(let a),.failed(let b)): return a == b
            default: return false
            }
        }
    }
    @State private var mailState: MailState = .idle

    private var interp: (label: String, color: String) { interpretAcuity(result.bestAcuity) }

    private let dateFmt: DateFormatter = {
        let f = DateFormatter(); f.dateStyle = .long; f.timeStyle = .short; return f
    }()

    var body: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 0) {
                // ── Header bar ───────────────────────────────────────────────
                HStack {
                    BackButton(action: { dismiss() })
                    Spacer()
                    VStack(spacing: 2) {
                        Text(dateFmt.string(from: result.date))
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(.snMuted)
                    }
                    Spacer()
                    // Balance the back button
                    Color.clear.frame(width: 72, height: 1)
                }
                .padding(.horizontal, 20)
                .padding(.top, 60)
                .padding(.bottom, 16)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {

                        // ── Score hero ───────────────────────────────────────
                        VStack(spacing: 14) {
                            scoreCircle
                            Text("Test Result")
                                .font(.system(size: 26, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                            HStack(spacing: 6) {
                                tag(icon: "eye.fill",    label: result.eye)
                                tag(icon: "eyeglasses",  label: result.correction.replacingOccurrences(of: "Without ", with: "No "))
                                tag(icon: "checkmark",   label: "\(result.passedLines)/\(result.totalLines) passed")
                            }
                        }

                        // ── Interpretation ───────────────────────────────────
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
                                }
                            }
                        }

                        // ── Line breakdown ───────────────────────────────────
                        SnellenCard {
                            VStack(alignment: .leading, spacing: 14) {
                                SectionLabel(text: "LINE BREAKDOWN")
                                ForEach(Array(result.lines.enumerated()), id: \.offset) { i, line in
                                    VStack(spacing: 0) {
                                        HStack(spacing: 10) {
                                            Circle()
                                                .fill(line.passed ? Color.snSuccess : Color.snDanger)
                                                .frame(width: 8, height: 8)
                                            Text(line.acuity)
                                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                                .foregroundColor(.white)
                                                .frame(width: 62, alignment: .leading)
                                            Text(line.letters.joined(separator: " "))
                                                .font(.system(size: 13, design: .monospaced))
                                                .foregroundColor(.snMuted)
                                            Spacer()
                                            errBadge(line.errors)
                                        }
                                        .padding(.vertical, 8)

                                        if i < result.lines.count - 1 {
                                            Divider().background(Color.snBorder.opacity(0.5))
                                        }
                                    }
                                }
                            }
                        }

                        // ── Answer review ────────────────────────────────────
                        SnellenCard {
                            VStack(alignment: .leading, spacing: 14) {
                                SectionLabel(text: "YOUR ANSWERS")
                                ForEach(Array(result.lines.enumerated()), id: \.offset) { i, line in
                                    VStack(spacing: 0) {
                                        HStack(spacing: 10) {
                                            Text(line.acuity)
                                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                                .foregroundColor(.snSubtext)
                                                .frame(width: 62, alignment: .leading)
                                            Text(line.userInput.isEmpty ? "—" : line.userInput)
                                                .font(.system(size: 14, weight: .bold, design: .monospaced))
                                                .foregroundColor(line.passed ? .snSuccess : .snDanger)
                                            Spacer()
                                            Text("expected:")
                                                .font(.system(size: 10, design: .rounded))
                                                .foregroundColor(.snMuted)
                                            Text(line.letters.joined(separator: " "))
                                                .font(.system(size: 12, design: .monospaced))
                                                .foregroundColor(.snMuted)
                                        }
                                        .padding(.vertical, 7)

                                        if i < result.lines.count - 1 {
                                            Divider().background(Color.snBorder.opacity(0.5))
                                        }
                                    }
                                }
                            }
                        }

                        // ── Disclaimer ───────────────────────────────────────
                        SnellenCard(padding: 14) {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.snAccent.opacity(0.7))
                                    .font(.system(size: 13))
                                Text("This is a screening tool only and does not replace a professional eye examination.")
                                    .font(.system(size: 12, design: .rounded))
                                    .foregroundColor(.snMuted)
                                    .lineSpacing(3)
                            }
                        }

                        // ── Email button ─────────────────────────────────────
                        if auth.currentUser?.email != nil {
                            emailButton
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 48)
                }
            }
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
                .overlay(Circle().strokeBorder(LinearGradient.accentGradient, lineWidth: 2))
                .shadow(color: Color.snAccent.opacity(0.3), radius: 20)
            VStack(spacing: 2) {
                Text(result.bestAcuity)
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .foregroundStyle(LinearGradient.accentGradient)
                Text("Best Acuity")
                    .font(.system(size: 11, design: .rounded))
                    .foregroundColor(.snMuted)
            }
        }
    }

    private func tag(icon: String, label: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 10))
            Text(label).font(.system(size: 11, design: .rounded))
        }
        .foregroundColor(.snSubtext)
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(Capsule().fill(Color.snBgCard)
            .overlay(Capsule().strokeBorder(Color.snBorder, lineWidth: 1)))
    }

    private func errBadge(_ count: Int) -> some View {
        let c: Color = count == 0 ? .snSuccess : count <= 1 ? .snAccent : .snDanger
        return Text(count == 0 ? "Perfect" : "\(count) err")
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundColor(c)
            .padding(.horizontal, 9).padding(.vertical, 4)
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

    // MARK: - Email

    private var emailButton: some View {
        Button {
            guard mailState == .idle else { return }
            Task { await sendEmail() }
        } label: {
            HStack(spacing: 8) {
                if mailState == .sending {
                    ProgressView().progressViewStyle(.circular).tint(.snMuted).scaleEffect(0.85)
                } else {
                    Image(systemName: mailState == .sent ? "checkmark.circle.fill" : "envelope")
                        .font(.system(size: 15))
                        .foregroundColor(mailState == .sent ? .snSuccess : .snMuted)
                }
                Text(emailLabel)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundColor(mailState == .sent ? .snSuccess : .snMuted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color.snBgCard)
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(
                mailState == .sent ? Color.snSuccess.opacity(0.5) : Color.snBorder, lineWidth: 1))
        }
        .disabled(mailState != .idle)
        .animation(.spring(response: 0.3), value: mailState)
    }

    private var emailLabel: String {
        switch mailState {
        case .idle:          return "Email These Results"
        case .sending:       return "Sending…"
        case .sent:          return "Results Sent!"
        case .failed(let e): return e
        }
    }

    private func sendEmail() async {
        guard let email = auth.currentUser?.email else { return }
        mailState = .sending
        // Convert SavedLine → LineResult so we can reuse buildResultsHTML
        let lines = result.lines.map {
            LineResult(acuity: $0.acuity, letters: $0.letters,
                       userInput: $0.userInput, errors: $0.errors, passed: $0.passed)
        }
        do {
            try await EmailService.sendHTML(
                to: email,
                subject: "Your RealEyes Vision Test Results",
                html: buildResultsHTML(results: lines, eye: result.eye, correction: result.correction)
            )
            mailState = .sent
        } catch {
            mailState = .failed(error.localizedDescription)
            try? await Task.sleep(for: .seconds(4))
            if case .failed = mailState { mailState = .idle }
        }
    }
}
