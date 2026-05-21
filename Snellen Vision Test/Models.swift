import Foundation
#if os(iOS)
import UIKit
#else
import AppKit
import CoreGraphics
#endif

// MARK: - Snellen chart data

let LETTER_POOL = ["E", "F", "P", "T", "O", "Z"]

struct SnellenLevel {
    let acuity: String
    let letterCount: Int
}

let SNELLEN_LEVELS: [SnellenLevel] = [
    SnellenLevel(acuity: "20/200", letterCount: 1),
    SnellenLevel(acuity: "20/100", letterCount: 2),
    SnellenLevel(acuity: "20/70",  letterCount: 3),
    SnellenLevel(acuity: "20/50",  letterCount: 4),
    SnellenLevel(acuity: "20/40",  letterCount: 5),
    SnellenLevel(acuity: "20/30",  letterCount: 5),
    SnellenLevel(acuity: "20/25",  letterCount: 5),
    SnellenLevel(acuity: "20/20",  letterCount: 5),
    SnellenLevel(acuity: "20/15",  letterCount: 5),
]

// MARK: - Font size per level (approximate at 20 inches)
// Larger = earlier (worse) lines

let LEVEL_FONT_SIZES: [CGFloat] = [120, 96, 78, 62, 50, 40, 33, 26, 20]

// MARK: - Test state models

struct TestLine: Identifiable {
    let id = UUID()
    let acuity: String
    let letters: [String]
    let fontSize: CGFloat
}

struct LineResult: Identifiable {
    let id = UUID()
    let acuity: String
    let letters: [String]
    let userInput: String
    let errors: Int
    let passed: Bool
}

// MARK: - Build the test

func buildTestLines() -> [TestLine] {
    zip(SNELLEN_LEVELS, LEVEL_FONT_SIZES).map { level, size in
        let count = level.letterCount
        let letters = (0..<count).map { _ in LETTER_POOL.randomElement()! }
        return TestLine(acuity: level.acuity, letters: letters, fontSize: size)
    }
}

// MARK: - Score a line

func scoreLine(expected: [String], input: String, strict: Bool = false) -> (errors: Int, passed: Bool) {
    let inputLetters = input.uppercased().filter { $0.isLetter }.map { String($0) }
    let matched = zip(expected, inputLetters).filter { $0 == $1 }.count
    let errors = expected.count - matched
    let passed = strict ? errors == 0 : errors <= 1
    return (errors, passed)
}

// MARK: - Determine best acuity from results

func bestAcuity(from results: [LineResult]) -> String {
    results.last(where: { $0.passed })?.acuity ?? "Unable to determine"
}

// MARK: - Physical font size calculation

// Returns the font size (in SwiftUI points) that a Snellen letter should be
// displayed at for a given ACTUAL viewing distance, such that the visual angle
// matches the standard 20-foot Snellen chart.
//
// Formula:  size = (lineMultiplier × base20_20) × (distanceInches / 240)
// where base20_20 = physical size of a 20/20 letter at 20 ft on this screen.
func snellenFontSize(acuity: String, distanceInches: Double) -> CGFloat {
    // 20/20 letter physical height at 20 feet = 8.73 mm
    // Derive screen logical PPI from the device's native resolution
    #if os(iOS)
    let screen  = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.screen
    let nativeH = screen?.nativeBounds.height ?? 2532
    let scale   = screen?.nativeScale ?? 3.0
    let physicalPPI: CGFloat
    switch nativeH {
    case 2796, 2868: physicalPPI = 460
    case 2556, 2622: physicalPPI = 460
    case 2532:       physicalPPI = 460
    case 2436:       physicalPPI = 458
    case 2340:       physicalPPI = 476
    case 1792:       physicalPPI = 326
    case 1334:       physicalPPI = 326
    default:         physicalPPI = 326
    }
    #else
    // Measure the actual physical PPI of whatever screen is attached.
    // CGDisplayScreenSize → physical mm; mode.pixelWidth → native pixel count.
    let displayID        = CGMainDisplayID()
    let physWidthMM      = CGDisplayScreenSize(displayID).width          // mm
    let physWidthIn      = physWidthMM / 25.4                            // inches
    let nativePixelWidth: CGFloat
    if let mode = CGDisplayCopyDisplayMode(displayID) {
        nativePixelWidth = CGFloat(mode.pixelWidth)
    } else {
        nativePixelWidth = CGFloat(CGDisplayPixelsWide(displayID))
    }
    let physicalPPI      = nativePixelWidth / max(physWidthIn, 1)
    let scale            = NSScreen.main?.backingScaleFactor ?? 2.0
    #endif
    let logicalPPI = physicalPPI / scale        // points per physical inch

    // Physical cap height of a 20/20 letter at 20 feet = 8.73 mm = 0.3437 in
    // SF font cap height ≈ 71% of the typographic em (point size).
    // To get a rendered capital of height H we need point size = H / 0.71.
    let capHeightRatio: CGFloat = 0.71
    let targetCapHeight20_20 = 0.3437 * logicalPPI   // desired cap height in pts

    let lineMultiplier: CGFloat
    switch acuity {
    case "20/200": lineMultiplier = 10
    case "20/100": lineMultiplier = 5
    case "20/70":  lineMultiplier = 3.5
    case "20/50":  lineMultiplier = 2.5
    case "20/40":  lineMultiplier = 2
    case "20/30":  lineMultiplier = 1.5
    case "20/25":  lineMultiplier = 1.25
    case "20/20":  lineMultiplier = 1
    case "20/15":  lineMultiplier = 0.75
    default:       lineMultiplier = 1
    }

    let distanceFactor = CGFloat(distanceInches) / 240.0   // 20 ft = 240 in
    let targetCapHeight = targetCapHeight20_20 * lineMultiplier * distanceFactor
    let pointSize = targetCapHeight / capHeightRatio       // correct em size
    return max(8, pointSize)
}

// MARK: - Acuity interpretation

func interpretAcuity(_ acuity: String) -> (label: String, color: String) {
    switch acuity {
    case "20/15":        return ("Exceptional — better than normal", "success")
    case "20/20":        return ("Normal vision", "success")
    case "20/25", "20/30": return ("Near-normal — likely fine", "accent")
    case "20/40", "20/50": return ("Mild impairment — consider an exam", "muted")
    case "20/70", "20/100": return ("Moderate impairment — see an optometrist", "danger")
    default:             return ("Significant impairment — see a professional", "danger")
    }
}
