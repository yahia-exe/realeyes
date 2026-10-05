import SwiftUI

struct HomeView: View {
    let onStart: () -> Void
    var onHistory: (() -> Void)? = nil
    var onSettings: (() -> Void)? = nil
    var isGuest: Bool = false
    @EnvironmentObject var auth: AuthManager
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            // ── Top bar: History (left) · Settings or Sign In (right) ─────────
            HStack {
                if !isGuest, let onHistory {
                    Button(action: onHistory) {
                        HStack(spacing: 5) {
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.system(size: 14))
                            Text("History")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                        }
                        .foregroundColor(.snMuted)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.snBgCard)
                        .clipShape(Capsule())
                        .overlay(Capsule().strokeBorder(Color.snBorder, lineWidth: 1))
                    }
                }
                Spacer()
                if isGuest {
                    Button(action: { auth.signOut() }) {
                        HStack(spacing: 4) {
                            Image(systemName: "person.crop.circle")
                                .font(.system(size: 14))
                            Text("Sign In")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                        }
                        .foregroundColor(.snAccent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.snAccent.opacity(0.1))
                        .clipShape(Capsule())
                        .overlay(Capsule().strokeBorder(Color.snAccent.opacity(0.3), lineWidth: 1))
                    }
                } else if let onSettings {
                    Button(action: onSettings) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 18))
                            .foregroundColor(.snMuted)
                            .padding(12)
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 12)

            // ── Logo ────────────────────────────────────────────────────────
            ZStack {
                // outer glow
                Circle()
                    .fill(Color.snAccent.opacity(0.12))
                    .frame(width: 130, height: 130)
                    .blur(radius: 28)

                // glass circle
                Circle()
                    .fill(LinearGradient.accentGradientDiag.opacity(0.25))
                    .frame(width: 90, height: 90)
                    .overlay(
                        Circle()
                            .strokeBorder(Color.snAccent.opacity(0.5), lineWidth: 1.2)
                    )

                Image(systemName: "eye.fill")
                    .font(.system(size: 38))
                    .foregroundStyle(LinearGradient.accentGradient)
            }
            .scaleEffect(appeared ? 1 : 0.4)
            .opacity(appeared ? 1 : 0)
            .padding(.bottom, 28)

            // ── Title ───────────────────────────────────────────────────────
            VStack(spacing: 6) {
                Text("REALEYES")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .tracking(7)

                Text("Vision Test")
                    .font(.system(size: 21, weight: .semibold, design: .rounded))
                    .foregroundStyle(LinearGradient.accentGradient)
            }
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 18)

            Text("Test your visual acuity from home.\nNo appointment needed.")
                .font(.system(size: 15, design: .rounded))
                .foregroundColor(.snMuted)
                .multilineTextAlignment(.center)
                .lineSpacing(5)
                .padding(.top, 14)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 10)

            Spacer()

            // ── Feature chips ───────────────────────────────────────────────
            HStack(spacing: 8) {
                FeatureChip(icon: "mic.fill",       label: "Voice Input")
                FeatureChip(icon: "camera.fill",    label: "Camera Ready")
                FeatureChip(icon: "chart.bar.fill", label: "Acuity Score")
            }
            .opacity(appeared ? 1 : 0)
            .padding(.bottom, 32)

            // ── CTA ─────────────────────────────────────────────────────────
            PrimaryButton(label: "Begin Test", icon: "arrow.right", action: onStart)
                .padding(.horizontal, 28)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 16)

            // disclaimer
            Text("Not a substitute for professional care")
                .font(.system(size: 11, design: .rounded))
                .foregroundColor(.snMuted.opacity(0.6))
                .padding(.top, 14)
                .opacity(appeared ? 1 : 0)

            Spacer().frame(height: 50)
        }
        .onAppear {
            withAnimation(.spring(response: 0.75, dampingFraction: 0.68).delay(0.05)) {
                appeared = true
            }
        }
    }
}

#Preview {
    ZStack {
        AmbientBackground()
        HomeView(onStart: {}).environmentObject(AuthManager())
    }
}
