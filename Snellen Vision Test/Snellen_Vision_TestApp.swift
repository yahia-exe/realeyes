import SwiftUI
import FirebaseCore

@main
struct Snellen_Vision_TestApp: App {
    @StateObject private var cam  = CameraDistanceManager()
    @StateObject private var auth = AuthManager()

    init() {
        FirebaseApp.configure()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(cam)
                .environmentObject(auth)
        }
    }
}
