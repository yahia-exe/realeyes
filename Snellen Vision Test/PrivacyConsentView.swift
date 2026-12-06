import SwiftUI
#if os(iOS)
import SafariServices

// MARK: - In-app browser wrapper (iOS only)

struct SafariView: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }
    func updateUIViewController(_ vc: SFSafariViewController, context: Context) {}
}
#endif

// MARK: - Privacy consent screen

struct PrivacyConsentView: View {
    @Binding var hasAccepted: Bool
    @State private var hasOpenedPolicy = false
    @State private var showPolicy = false

    private let policyURL = URL(string: "https://realeyes-privacy.netlify.app")!

    var body: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 0) {
                Spacer().frame(height: 60)

                // ── Logo ──────────────────────────────────────────────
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

                Text("Before You Begin")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text("Please review our Privacy Policy")
                    .font(.system(size: 14, design: .rounded))
                    .foregroundColor(.snMuted)
                    .padding(.top, 4)
                    .padding(.bottom, 28)

                // ── Policy summary card ───────────────────────────────
                SnellenCard {
                    ScrollView(showsIndicators: true) {
                        VStack(alignment: .leading, spacing: 14) {
                            policySection(
                                icon: "exclamationmark.triangle.fill",
                                title: "Not a Medical Tool",
                                body: "RealEyes is a general wellness screening app, not a medical device. Results are not a diagnosis and do not replace a professional eye exam. Always consult a qualified eye care provider for medical advice."
                            )
                            Divider().background(Color.snBorder)
                            policySection(
                                icon: "camera.fill",
                                title: "Camera",
                                body: "Used only to measure your distance from the screen. No photos or video are stored."
                            )
                            Divider().background(Color.snBorder)
                            policySection(
                                icon: "mic.fill",
                                title: "Microphone",
                                body: "Used only to hear spoken letters during the test. Audio is never recorded or transmitted."
                            )
                            Divider().background(Color.snBorder)
                            policySection(
                                icon: "envelope.fill",
                                title: "Email",
                                body: "Your email is used to create your account and send a verification code. It is never sold or shared."
                            )
                            Divider().background(Color.snBorder)
                            policySection(
                                icon: "chart.bar.fill",
                                title: "Test Results",
                                body: "Your vision test results are stored securely in your account so you can track them over time."
                            )
                        }
                        .padding(.vertical, 4)
                    }
                    .frame(maxHeight: 260)
                }
                .padding(.horizontal, 20)

                // ── Read policy button ────────────────────────────────
                Button {
                    hasOpenedPolicy = true
                    showPolicy = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: hasOpenedPolicy ? "checkmark.circle.fill" : "doc.text.fill")
                            .font(.system(size: 13))
                        Text(hasOpenedPolicy ? "Privacy Policy read" : "Read Privacy Policy")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                    }
                    .foregroundColor(hasOpenedPolicy ? .snSuccess : .snAccent)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 20)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(
                                hasOpenedPolicy ? Color.snSuccess.opacity(0.4) : Color.snAccent.opacity(0.3),
                                lineWidth: 1
                            )
                    )
                }
                .padding(.top, 16)
                .animation(.easeInOut(duration: 0.2), value: hasOpenedPolicy)

                if !hasOpenedPolicy {
                    Text("You must read the Privacy Policy before continuing")
                        .font(.system(size: 11, design: .rounded))
                        .foregroundColor(.snMuted.opacity(0.6))
                        .padding(.top, 8)
                }

                Spacer()

                // ── Agree button ──────────────────────────────────────
                VStack(spacing: 10) {
                    PrimaryButton(label: "I Agree & Continue", icon: "checkmark") {
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) {
                            hasAccepted = true
                        }
                    }
                    .disabled(!hasOpenedPolicy)
                    .opacity(hasOpenedPolicy ? 1 : 0.4)
                    .padding(.horizontal, 20)

                    Text("By tapping Agree you accept the Privacy Policy.\nIf you are under 13, a parent or guardian must accept on your behalf.")
                        .font(.system(size: 11, design: .rounded))
                        .foregroundColor(.snMuted.opacity(0.6))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                }
                .padding(.bottom, 48)
            }
        }
        #if os(iOS)
        .sheet(isPresented: $showPolicy) {
            SafariView(url: policyURL)
                .ignoresSafeArea()
        }
        #else
        .sheet(isPresented: $showPolicy) {
            VStack {
                Link("Open Privacy Policy", destination: policyURL)
                    .padding()
                Button("Close") { showPolicy = false }
                    .padding()
            }
        }
        #endif
    }

    @ViewBuilder
    private func policySection(icon: String, title: String, body: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(.snAccent)
                .frame(width: 22, alignment: .center)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                Text(body)
                    .font(.system(size: 13, design: .rounded))
                    .foregroundColor(.snMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
