import SwiftUI

enum AppScreen { case home, setup, test, results }

struct ContentView: View {
    @EnvironmentObject var cam: CameraDistanceManager

    @State private var screen: AppScreen = .home
    @State private var selectedEye: String = "Both Eyes"
    @State private var visionCorrection: String = "Without Correction"
    @State private var testResults: [LineResult] = []
    @State private var fixedDistance: Double = 20.0
    @State private var useCameraDistance: Bool = false

    var body: some View {
        ZStack {
            AmbientBackground()

            Group {
                switch screen {
                case .home:
                    HomeView(onStart: { go(.setup) })

                case .setup:
                    SetupView(
                        selectedEye: $selectedEye,
                        visionCorrection: $visionCorrection,
                        onContinue: { distance, useCamera in
                            fixedDistance = distance
                            useCameraDistance = useCamera
                            go(.test)
                        }
                    )

                case .test:
                    TestView(
                        fixedDistance: fixedDistance,
                        useCameraDistance: useCameraDistance,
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
                        onHome: { go(.home) }
                    )
                }
            }
            .transition(.asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal:   .move(edge: .leading ).combined(with: .opacity)
            ))
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.88), value: screen)
        .preferredColorScheme(.dark)
        .onChange(of: screen) { _, newScreen in
            if newScreen == .test {
                cam.start()
            } else {
                cam.stop()
            }
        }
    }

    private func go(_ dest: AppScreen) {
        withAnimation { screen = dest }
    }
}

#Preview { ContentView().environmentObject(CameraDistanceManager()) }
