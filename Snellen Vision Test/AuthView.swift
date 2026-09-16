import SwiftUI

struct AuthView: View {
    @EnvironmentObject var auth: AuthManager

    @State private var email = ""
    @State private var password = ""
    @State private var isSignUp = false
    @State private var showReset = false
    @FocusState private var focus: Field?

    enum Field { case email, password }

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    Spacer().frame(height: 80)

                    // ── Logo ────────────────────────────────────────────────
                    ZStack {
                        Circle()
                            .fill(Color.snAccent.opacity(0.12))
                            .frame(width: 130, height: 130)
                            .blur(radius: 28)
                        Circle()
                            .fill(LinearGradient.accentGradientDiag.opacity(0.25))
                            .frame(width: 90, height: 90)
                            .overlay(Circle().strokeBorder(Color.snAccent.opacity(0.5), lineWidth: 1.2))
                        Image(systemName: "eye.fill")
                            .font(.system(size: 38))
                            .foregroundStyle(LinearGradient.accentGradient)
                    }
                    .padding(.bottom, 24)

                    // ── Title ────────────────────────────────────────────────
                    Text(isSignUp ? "Create Account" : "Welcome Back")
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text(isSignUp ? "Sign up to save your results" : "Sign in to view your history")
                        .font(.system(size: 14, design: .rounded))
                        .foregroundColor(.snMuted)
                        .padding(.top, 4)
                        .padding(.bottom, 32)

                    // ── Fields ───────────────────────────────────────────────
                    SnellenCard {
                        VStack(spacing: 14) {
                            authField(placeholder: "Email address",
                                      icon: "envelope.fill",
                                      text: $email,
                                      field: .email,
                                      isEmail: true)

                            Divider().background(Color.snBorder)

                            authField(placeholder: "Password",
                                      icon: "lock.fill",
                                      text: $password,
                                      field: .password,
                                      isSecure: true)
                        }
                    }
                    .padding(.horizontal, 20)

                    // ── Error / info message ─────────────────────────────────
                    if let msg = auth.errorMessage {
                        HStack(spacing: 6) {
                            Image(systemName: msg.contains("sent") ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                                .font(.system(size: 12))
                            Text(msg)
                                .font(.system(size: 12, design: .rounded))
                        }
                        .foregroundColor(msg.contains("sent") ? .snSuccess : .snDanger)
                        .padding(.horizontal, 28)
                        .padding(.top, 10)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    // ── Primary action ───────────────────────────────────────
                    PrimaryButton(
                        label: auth.isLoading ? "Please wait…" : (isSignUp ? "Create Account" : "Sign In"),
                        icon: auth.isLoading ? "ellipsis" : "arrow.right"
                    ) {
                        focus = nil
                        Task {
                            if isSignUp { await auth.signUp(email: email, password: password) }
                            else        { await auth.signIn(email: email, password: password) }
                        }
                    }
                    .disabled(email.isEmpty || password.isEmpty || auth.isLoading)
                    .opacity(email.isEmpty || password.isEmpty ? 0.5 : 1)
                    .padding(.horizontal, 20)
                    .padding(.top, 20)

                    // ── Toggle sign-in / sign-up ─────────────────────────────
                    Button {
                        withAnimation(.spring(response: 0.3)) {
                            isSignUp.toggle()
                            auth.errorMessage = nil
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(isSignUp ? "Already have an account?" : "Don't have an account?")
                                .foregroundColor(.snMuted)
                            Text(isSignUp ? "Sign In" : "Sign Up")
                                .foregroundColor(.snAccent)
                        }
                        .font(.system(size: 13, design: .rounded))
                    }
                    .padding(.top, 16)

                    // ── Forgot password ──────────────────────────────────────
                    if !isSignUp {
                        Button {
                            guard !email.isEmpty else {
                                auth.errorMessage = "Enter your email first"
                                return
                            }
                            Task { await auth.resetPassword(email: email) }
                        } label: {
                            Text("Forgot password?")
                                .font(.system(size: 12, design: .rounded))
                                .foregroundColor(.snMuted.opacity(0.6))
                        }
                        .padding(.top, 8)
                    }

                    // ── Guest access ─────────────────────────────────────────
                    VStack(spacing: 6) {
                        HStack {
                            Rectangle().fill(Color.snBorder).frame(height: 1)
                            Text("or").font(.system(size: 11, design: .rounded)).foregroundColor(.snMuted)
                            Rectangle().fill(Color.snBorder).frame(height: 1)
                        }
                        .padding(.horizontal, 20)

                        Button { auth.continueAsGuest() } label: {
                            Text("Continue as Guest")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundColor(.snMuted)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(Color.snBgCard)
                                .clipShape(Capsule())
                                .overlay(Capsule().strokeBorder(Color.snBorder, lineWidth: 1))
                        }
                        .padding(.horizontal, 20)

                        Text("History and email results require an account")
                            .font(.system(size: 11, design: .rounded))
                            .foregroundColor(.snMuted.opacity(0.6))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 40)
                    }
                    .padding(.top, 20)

                    Spacer().frame(height: 60)
                }
            }
            #if os(iOS)
            .scrollDismissesKeyboard(.immediately)
            #endif
            .onTapGesture { focus = nil }
        }
    }

    // MARK: - Field builder

    @ViewBuilder
    private func authField(placeholder: String, icon: String,
                           text: Binding<String>, field: Field,
                           isEmail: Bool = false,
                           isSecure: Bool = false) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(.snMuted)
                .frame(width: 20)

            if isSecure {
                SecureField(placeholder, text: text)
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(.white)
                    .focused($focus, equals: field)
                    .autocorrectionDisabled()
            } else {
                TextField(placeholder, text: text)
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(.white)
                    .focused($focus, equals: field)
                    #if os(iOS)
                    .keyboardType(isEmail ? .emailAddress : .default)
                    .textInputAutocapitalization(.never)
                    #endif
                    .autocorrectionDisabled()
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    AuthView().environmentObject(AuthManager())
}
