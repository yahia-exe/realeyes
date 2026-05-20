import SwiftUI

@main
struct Snellen_Vision_TestApp: App {
    @StateObject private var cam = CameraDistanceManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(cam)
        }
    }
}
