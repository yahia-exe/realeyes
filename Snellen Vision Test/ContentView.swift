import SwiftUI

enum AppScreen { case home, setup, instructions, test, results }

struct ContentView: View {
    @EnvironmentObject var cam: CameraDistanceManager
    @EnvironmentObject var auth: AuthManager

    @AppStorage("hasAcceptedPrivacy") private var hasAcceptedPrivacy = false

    @State private var screen: AppScreen = .home
    @State private var selectedEye: String = "Both Eyes"
    @State private var visionCorrection: String = "Without Correction"
    @State private var inputMode: InputMode = .typing
    @State private var testResults: [LineResult] = []
    @State private var fixedDistance: Double = 20.0
    @State private var useCameraDistance: Bool = false
    @State private var showHistory  = false
    @State private var showSettings = false

    var body: some View {
        ZStack {
            AmbientBackground()

            if !hasAcceptedPrivacy {
                // ── Privacy consent gate (first launch only) ─────────────
                PrivacyConsentView(hasAccepted: $hasAcceptedPrivacy)
                    .transition(.asymmetric(
                        insertion: .opacity,
                        removal:   .move(edge: .leading).combined(with: .opacity)
                    ))
            } else if auth.currentUser == nil && !auth.isGuest {
                // ── Auth gate ────────────────────────────────────────────────
                AuthView()
                    .transition(.asymmetric(
                        insertion: .move(edge: .leading).combined(with: .opacity),
                        removal:   .move(edge: .trailing).combined(with: .opacity)
                    ))
            } else if !auth.isGuest && !auth.isEmailVerified {
                // ── Verification gate ────────────────────────────────────────
                VerificationView()
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal:   .move(edge: .leading ).combined(with: .opacity)
                    ))
            } else {
                // ── Main app ─────────────────────────────────────────────────
                Group {
                    switch screen {
                    case .home:
                        HomeView(
                            onStart: { go(.setup) },
                            onHistory:  auth.isGuest ? nil : { showHistory  = true },
                            onSettings: auth.isGuest ? nil : { showSettings = true },
                            isGuest: auth.isGuest
                        )

                    case .setup:
                        SetupView(
                            selectedEye: $selectedEye,
                            visionCorrection: $visionCorrection,
                            inputMode: $inputMode,
                            onBack: { go(.home) },
                            onContinue: { distance, useCamera in
                                fixedDistance = distance
                                useCameraDistance = useCamera
                                go(.instructions)
                            }
                        )

                    case .instructions:
                        InstructionView(
                            selectedEye: selectedEye,
                            inputMode: inputMode,
                            onBack: { go(.setup) },
                            onBegin: { go(.test) }
                        )

                    case .test:
                        TestView(
                            fixedDistance: fixedDistance,
                            useCameraDistance: useCameraDistance,
                            inputMode: inputMode,
                            onBack: { go(.instructions) },
                            onFinish: { results in
                                testResults = results
                                go(.results)
                            }
                        )

                    case .results:
                        ResultsView(
                            results: testResults,
                            eye: selectedEye,
                            correction: visionCorrection,
                            onRetake: { go(.setup) },
                            onHome:   { go(.home) },
                            onHistory: { showHistory = true }
                        )
                    }
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal:   .move(edge: .leading ).combined(with: .opacity)
                ))
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.88), value: hasAcceptedPrivacy)
        .animation(.spring(response: 0.42, dampingFraction: 0.88), value: screen)
        .animation(.spring(response: 0.42, dampingFraction: 0.88), value: auth.currentUser == nil)
        .animation(.spring(response: 0.42, dampingFraction: 0.88), value: auth.isEmailVerified)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showHistory)  { HistoryView() }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .onChange(of: screen) { _, newScreen in
            if newScreen == .test { cam.start() }
            else                  { cam.stop()  }
        }
    }

    private func go(_ dest: AppScreen) {
        withAnimation { screen = dest }
    }
}

#Preview { ContentView().environmentObject(CameraDistanceManager()).environmentObject(AuthManager()) }
