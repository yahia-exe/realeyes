import SwiftUI
import FirebaseAuth

struct VerificationView: View {
    @EnvironmentObject var auth: AuthManager
    @FocusState private var codeFocused: Bool
    @State private var code = ""
    @State private var submitting = false

    var body: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 0) {
                Spacer()

                // ── Icon ──────────────────────────────────────────────────────
                ZStack {
                    Circle()
                        .fill(Color.snAccent.opacity(0.12))
                        .frame(width: 130, height: 130)
                        .blur(radius: 28)
                    Circle()
                        .fill(LinearGradient.accentGradientDiag.opacity(0.25))
                        .frame(width: 90, height: 90)
                        .overlay(Circle().strokeBorder(Color.snAccent.opacity(0.5), lineWidth: 1.2))
                    Image(systemName: "envelope.badge.fill")
                        .font(.system(size: 36))
                        .foregroundStyle(LinearGradient.accentGradient)
                }
                .padding(.bottom, 28)

                // ── Title ─────────────────────────────────────────────────────
                Text("Check Your Email")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(.white)

                Text("We sent a 6-digit code to")
                    .font(.system(size: 14, design: .rounded))
                    .foregroundColor(.snMuted)
                    .padding(.top, 6)

                Text(auth.currentUser?.email ?? "your email")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.snAccent)
                    .padding(.bottom, 32)

                // ── Code entry ────────────────────────────────────────────────
                codeBoxes
                    .padding(.bottom, 24)

                // ── Error / info ──────────────────────────────────────────────
                if let msg = auth.errorMessage {
                    HStack(spacing: 6) {
                        Image(systemName: msg.contains("sent") || msg.contains("New")
                              ? "checkmark.circle.fill"
                              : "exclamationmark.circle.fill")
                            .font(.system(size: 12))
                        Text(msg)
                            .font(.system(size: 12, design: .rounded))
                    }
                    .foregroundColor(msg.contains("sent") || msg.contains("New")
                                     ? .snSuccess : .snDanger)
                    .padding(.horizontal, 28)
                    .padding(.bottom, 16)
                    .transition(.opacity)
                }

                Spacer()

                // ── Actions ───────────────────────────────────────────────────
                VStack(spacing: 12) {
                    PrimaryButton(
                        label: submitting ? "Verifying…" : "Verify Account",
                        icon:  submitting ? "ellipsis"   : "checkmark"
                    ) {
                        guard !submitting, code.count == 6 else {
                            if code.count < 6 { auth.errorMessage = "Enter the full 6-digit code." }
                            return
                        }
                        submitting = true
                        Task {
                            await auth.verifyCode(code)
                            submitting = false
                        }
                    }
                    .disabled(submitting)
                    .padding(.horizontal, 28)

                    Button {
                        code = ""
                        auth.errorMessage = nil
                        Task { await auth.resendVerification() }
                    } label: {
                        Text("Resend code")
                            .font(.system(size: 13, design: .rounded))
                            .foregroundColor(.snMuted)
                    }

                    Button { auth.signOut() } label: {
                        Text("Use a different account")
                            .font(.system(size: 12, design: .rounded))
                            .foregroundColor(.snMuted.opacity(0.6))
                    }
                }
                .padding(.bottom, 50)
            }
        }
        .onAppear { codeFocused = true }
        .animation(.spring(response: 0.3), value: auth.errorMessage)
    }

    // MARK: - Code boxes

    private var codeBoxes: some View {
        ZStack {
            // Hidden real input
            TextField("", text: $code)
                #if os(iOS)
                .keyboardType(.numberPad)
                #endif
                .frame(width: 1, height: 1)
                .opacity(0.001)
                .focused($codeFocused)
                .onChange(of: code) { _, v in
                    code = String(v.filter(\.isNumber).prefix(6))
                }

            // Visual boxes
            HStack(spacing: 10) {
                ForEach(0..<6, id: \.self) { i in
                    let chars = Array(code)
                    let ch    = i < chars.count ? String(chars[i]) : ""
                    let active = (i == chars.count || (i == 5 && chars.count == 6)) && codeFocused

                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.snBgCard)
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(
                                active ? Color.snAccent : (ch.isEmpty ? Color.snBorder : Color.snAccent.opacity(0.45)),
                                lineWidth: active ? 2 : 1
                            )
                        Text(ch.isEmpty ? "" : ch)
                            .font(.system(size: 24, weight: .bold, design: .monospaced))
                            .foregroundColor(.white)
                    }
                    .frame(width: 46, height: 58)
                    .animation(.spring(response: 0.2), value: code)
                }
            }
            .onTapGesture { codeFocused = true }
        }
    }
}

#Preview {
    VerificationView().environmentObject(AuthManager())
}
