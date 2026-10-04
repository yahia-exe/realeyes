import SwiftUI

// MARK: - Color Palette

extension Color {
    static let snBgBase   = Color(hex: "#03080F")
    static let snBgCard   = Color(hex: "#071828")
    static let snAccent   = Color(hex: "#00E5FF")
    static let snAccent2  = Color(hex: "#7B2FFF")
    static let snGlow     = Color(hex: "#00C8FF")
    static let snSuccess  = Color(hex: "#00FF9D")
    static let snDanger   = Color(hex: "#FF2D55")
    static let snMuted    = Color(hex: "#3D6B8A")
    static let snSubtext  = Color(hex: "#B8D8EE")
    static let snBorder   = Color(hex: "#0D3A56")

    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:  (a,r,g,b) = (255,(int>>8)*17,(int>>4 & 0xF)*17,(int & 0xF)*17)
        case 6:  (a,r,g,b) = (255, int>>16, int>>8 & 0xFF, int & 0xFF)
        case 8:  (a,r,g,b) = (int>>24, int>>16 & 0xFF, int>>8 & 0xFF, int & 0xFF)
        default: (a,r,g,b) = (255,255,255,255)
        }
        self.init(.sRGB,
                  red:     Double(r)/255,
                  green:   Double(g)/255,
                  blue:    Double(b)/255,
                  opacity: Double(a)/255)
    }
}

// MARK: - Gradient helpers

extension LinearGradient {
    @MainActor static let accentGradient = LinearGradient(
        colors: [.snAccent, .snGlow],
        startPoint: .leading, endPoint: .trailing
    )
    @MainActor static let accentGradientDiag = LinearGradient(
        colors: [.snAccent, .snAccent2],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
}

// MARK: - Background blobs (reusable ambient glow)

struct AmbientBackground: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.snBgBase
                Circle()
                    .fill(Color.snAccent.opacity(0.07))
                    .frame(width: 420, height: 420)
                    .blur(radius: 90)
                    .offset(x: geo.size.width * 0.55, y: -100)
                Circle()
                    .fill(Color.snAccent2.opacity(0.07))
                    .frame(width: 320, height: 320)
                    .blur(radius: 70)
                    .offset(x: -60, y: geo.size.height * 0.65)
            }
        }
        .ignoresSafeArea()
    }
}
