import SwiftUI
import FirebaseAuth

struct SettingsView: View {
    @EnvironmentObject var auth: AuthManager
    @Environment(\.dismiss) private var dismiss

    @State private var showDeleteConfirm = false
    @State private var showFinalConfirm  = false

    var body: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 0) {
                // ── Header ────────────────────────────────────────────────────
                HStack {
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.snMuted)
                            .padding(12)
                            .background(Color.snBgCard)
                            .clipShape(Circle())
                            .overlay(Circle().strokeBorder(Color.snBorder, lineWidth: 1))
                    }
                    Spacer()
                    Text("Settings")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                    // Balance the X button
                    Color.clear.frame(width: 44, height: 44)
                }
                .padding(.horizontal, 24)
                .padding(.top, 60)
                .padding(.bottom, 24)

                // ── Account card ──────────────────────────────────────────────
                VStack(spacing: 16) {
                    // Avatar + info
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(LinearGradient.accentGradientDiag.opacity(0.2))
                                .frame(width: 52, height: 52)
                                .overlay(Circle().strokeBorder(Color.snAccent.opacity(0.4), lineWidth: 1))
                            Image(systemName: "person.fill")
                                .font(.system(size: 22))
                                .foregroundStyle(LinearGradient.accentGradient)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Signed in as")
                                .font(.system(size: 11, design: .rounded))
                                .foregroundColor(.snMuted)
                            Text(auth.currentUser?.email ?? "")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundColor(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        Spacer()
                    }

                    Divider().background(Color.snBorder)

                    // Sign Out button
                    Button(action: { auth.signOut(); dismiss() }) {
                        HStack(spacing: 8) {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .font(.system(size: 14))
                            Text("Sign Out")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11))
                                .foregroundColor(.snMuted.opacity(0.4))
                        }
                        .foregroundColor(.snMuted)
                    }
                }
                .padding(20)
                .background(Color.snBgCard)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Color.snBorder, lineWidth: 1))
                .shadow(color: Color.snAccent.opacity(0.06), radius: 20, x: 0, y: 6)
                .padding(.horizontal, 20)

                Spacer()

                // ── Danger zone ───────────────────────────────────────────────
                VStack(spacing: 12) {
                    Text("DANGER ZONE")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(.snDanger.opacity(0.7))
                        .tracking(1.5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 4)

                    Button(action: { showDeleteConfirm = true }) {
                        HStack(spacing: 10) {
                            Image(systemName: "trash.fill")
                                .font(.system(size: 15))
                            Text("Delete Account")
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                        }
                        .foregroundColor(.snDanger)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Color.snDanger.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.snDanger.opacity(0.4), lineWidth: 1))
                    }

                    Text("This permanently deletes your account and all test history. This cannot be undone.")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.snMuted.opacity(0.6))
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 48)
            }

            // Loading overlay
            if auth.isLoading {
                Color.black.opacity(0.5).ignoresSafeArea()
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .snAccent))
                    .scaleEffect(1.4)
            }
        }
        .alert("Delete Account?", isPresented: $showDeleteConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) { showFinalConfirm = true }
        } message: {
            Text("All your test history will be permanently deleted. This cannot be undone.")
        }
        .alert("Are you sure?", isPresented: $showFinalConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Yes, Delete My Account", role: .destructive) {
                Task {
                    await auth.deleteAccount()
                    dismiss()
                }
            }
        } message: {
            Text("This is permanent. Your account and all data will be erased immediately.")
        }
    }

}

#Preview {
    SettingsView().environmentObject(AuthManager())
}
