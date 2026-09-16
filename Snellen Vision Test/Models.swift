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

// MARK: - Physical font size calculation (exact 20-ft Snellen simulation)
//
// Accuracy chain:
//   1. Physical PPI   — model-identifier table (exact per-device spec), with native-bounds fallback
//   2. Logical PPI    — physicalPPI / screen.nativeScale
//                       (nativeScale ≠ scale on iPhone 6/7/8 Plus due to downsampling)
//   3. 20/20 height   — tan(5 arcmin) × 240 in  ≈ 0.3491 in  →  × logicalPPI → SwiftUI points
//   4. Line scale     — the acuity denominator ratio (20/200 = 10×, 20/20 = 1×, etc.)
//   5. Distance       — multiply by (actualInches / 240) so visual angle stays constant
//   6. Font size      — targetCapHeight / runtime cap-height ratio from UIFont metrics

func snellenFontSize(acuity: String, distanceInches: Double) -> CGFloat {

    // ── Step 1 & 2: logical PPI (SwiftUI points per physical inch) ────────────
    #if os(iOS)
    let screen     = _currentUIScreen()
    let physPPI    = _iOSPhysicalPPI(screen: screen)
    // nativeScale is the true physical-pixel-per-point ratio.
    // For most iPhones it equals `scale` (2× or 3×), but on the
    // iPhone 6/7/8 Plus it is ≈2.609 — NOT 3.0 — because the GPU renders
    // at 3× and the display hardware downsamples to 1080 p.
    // Using nativeScale instead of scale eliminates that ~15% size error.
    // Default 3.0: correct for all modern iPhones; reached only in the rare
    // pre-scene-connection instant (model table match means PPI is already exact).
    let logicalPPI = physPPI / (screen?.nativeScale ?? 3.0)
    #else
    // macOS: read physical mm and native pixel count from CoreGraphics at runtime.
    let displayID   = CGMainDisplayID()
    let physWidthMM = CGDisplayScreenSize(displayID).width
    let physWidthIn = physWidthMM / 25.4
    let nativePx: CGFloat = {
        if let mode = CGDisplayCopyDisplayMode(displayID) { return CGFloat(mode.pixelWidth) }
        return CGFloat(CGDisplayPixelsWide(displayID))
    }()
    let physPPI    = nativePx / max(physWidthIn, 1)
    let logicalPPI = physPPI / (NSScreen.main?.backingScaleFactor ?? 2.0)
    #endif

    // ── Step 3: runtime cap-height ratio ─────────────────────────────────────
    // UIFont.capHeight is the baseline-to-cap-top distance in the actual font
    // being used — far more accurate than hardcoding 0.71.
    #if os(iOS)
    let refFont = UIFont.monospacedSystemFont(ofSize: 100, weight: .bold)
    #else
    let refFont = NSFont.monospacedSystemFont(ofSize: 100, weight: .bold)
    #endif
    let capHeightRatio = refFont.capHeight / 100   // typically ≈ 0.698–0.712

    // ── Step 4: physical cap-height of a 20/20 letter at standard 20 ft ──────
    // Snellen standard: one optotype subtends exactly 5 arcminutes at its
    // design distance. Each of the 5 strokes subtends 1 arcminute.
    // 1 arcminute = π / (60 × 180) radians
    let oneArcMin  = Double.pi / (60.0 * 180.0)           // ≈ 2.909 × 10⁻⁴ rad
    let h20_20_in  = CGFloat(tan(oneArcMin) * 5.0 * 240.0) // ≈ 0.34906 in at 20 ft
    let h20_20_pts = h20_20_in * logicalPPI                // in SwiftUI points

    // ── Step 5: acuity row multiplier + viewing-distance factor ──────────────
    // Distance factor: at 20 in the letter must be 20/240 = 1/12 its 20-ft
    // physical size so the visual angle remains identical.
    let mult    = _snellenMultiplier(for: acuity)
    let dFactor = CGFloat(distanceInches) / 240.0
    let targetCap = h20_20_pts * mult * dFactor

    // ── Step 6: convert cap-height → font size ────────────────────────────────
    return max(8, targetCap / capHeightRatio)
}

// MARK: - Snellen acuity → size multiplier

private func _snellenMultiplier(for acuity: String) -> CGFloat {
    switch acuity {
    case "20/200": return 10.0
    case "20/100": return  5.0
    case "20/70":  return  3.5
    case "20/50":  return  2.5
    case "20/40":  return  2.0
    case "20/30":  return  1.5
    case "20/25":  return  1.25
    case "20/20":  return  1.0
    case "20/15":  return  0.75
    default:       return  1.0
    }
}

// MARK: - iOS physical-PPI helpers

#if os(iOS)

/// Returns the active UIScreen via the window-scene API.
/// Returns nil only during the very brief pre-scene-connection window at cold launch;
/// in that edge case the callers fall back to safe defaults so UIScreen.main is never needed.
private func _currentUIScreen() -> UIScreen? {
    UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }
        .first?.screen
}

/// Exact physical PPI for the current device.
/// Primary source: model-identifier table (covers every device back to iPhone 6).
/// Fallback: native-bounds height (handles unlisted future devices).
private func _iOSPhysicalPPI(screen: UIScreen?) -> CGFloat {
    let id = _hardwareIdentifier()
    if let ppi = _kDevicePPI[id] { return ppi }

    // Model not in table — use native-bounds height as fallback.
    // If there's no screen yet (extreme cold-launch edge case), return a
    // safe modern-iPhone default; the model table should have matched first anyway.
    guard let screen else { return 460 }

    // ── Fallback ─────────────────────────────────────────────────────────────
    let h     = screen.nativeBounds.height
    let idiom = UIDevice.current.userInterfaceIdiom

    if idiom == .pad {
        switch h {
        case 2732: return 264  // iPad Pro 12.9" (all gens), Air 13"
        case 2420: return 264  // iPad Pro 11" M4
        case 2360: return 264  // iPad Air 11" M2
        case 2266: return 326  // iPad mini 6 / 7
        case 2160: return 264  // iPad 10th gen
        case 2048: return 264  // iPad Pro 9.7", iPad Air 2
        default:   return 264
        }
    } else {
        switch h {
        case 2868: return 460  // iPhone 16 Pro Max
        case 2796: return 460  // iPhone 14/15 Pro Max, 15/16 Plus
        case 2778: return 458  // iPhone 12/13 Pro Max, 14 Plus
        case 2688: return 458  // iPhone XS Max, 11 Pro Max
        case 2622: return 460  // iPhone 16 Pro
        case 2556: return 460  // iPhone 14/15/16 Pro, 15/16
        case 2532: return 460  // iPhone 12/13/14
        case 2436: return 458  // iPhone X, XS, 11 Pro
        case 2340: return 476  // iPhone 12/13 mini
        case 1920: return 401  // iPhone 6/7/8 Plus (physical pixels)
        case 1792: return 326  // iPhone XR, 11
        case 1334: return 326  // iPhone 8, SE 2nd/3rd gen
        case 1136: return 326  // iPhone SE 1st gen
        default:   return 460  // safe default for future iPhones
        }
    }
}

/// Hardware model identifier string, e.g. "iPhone17,3".
/// In the Simulator reads SIMULATOR_MODEL_IDENTIFIER so the PPI table still works.
private func _hardwareIdentifier() -> String {
    #if targetEnvironment(simulator)
    return ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? ""
    #else
    var info = utsname()
    uname(&info)
    // Capture the size BEFORE taking an exclusive pointer to info.machine.
    // Accessing info.machine inside the withUnsafePointer closure would create
    // overlapping exclusive accesses, which Swift's memory model forbids.
    let machineSize = MemoryLayout.size(ofValue: info.machine)
    return withUnsafePointer(to: &info.machine) {
        $0.withMemoryRebound(to: CChar.self, capacity: machineSize) {
            String(cString: $0)
        }
    }
    #endif
}

/// Authoritative physical PPI keyed by Apple hardware model identifier.
/// Sources: Apple Tech Specs, DisplayMate measurements, iFixit teardowns.
///
/// Note on Plus iPhones (6/7/8 Plus): physical PPI is 401 here, but the
/// GPU renders at 3× (1242×2208) and the panel is 1080×1920 — so
/// screen.nativeScale ≈ 2.609, not 3.0. _iOSPhysicalPPI returns the true
/// physical PPI; dividing by nativeScale (not scale) gives the correct
/// logical PPI and eliminates the ~15% sizing error.
private let _kDevicePPI: [String: CGFloat] = [

    // ── iPhone SE (all generations) ──────────────────────────────────────────
    "iPhone8,4":  326,   // SE 1st gen
    "iPhone12,8": 326,   // SE 2nd gen  (2020)
    "iPhone14,6": 326,   // SE 3rd gen  (2022)

    // ── iPhone 6 / 6s ────────────────────────────────────────────────────────
    "iPhone7,2":  326,   // 6
    "iPhone7,1":  401,   // 6 Plus
    "iPhone8,1":  326,   // 6s
    "iPhone8,2":  401,   // 6s Plus

    // ── iPhone 7 ─────────────────────────────────────────────────────────────
    "iPhone9,1":  326,   // 7 (GSM)
    "iPhone9,2":  401,   // 7 Plus (GSM)
    "iPhone9,3":  326,   // 7 (CDMA)
    "iPhone9,4":  401,   // 7 Plus (CDMA)

    // ── iPhone 8 ─────────────────────────────────────────────────────────────
    "iPhone10,1": 326,   // 8 (GSM)
    "iPhone10,2": 401,   // 8 Plus (GSM)
    "iPhone10,4": 326,   // 8 (CDMA)
    "iPhone10,5": 401,   // 8 Plus (CDMA)

    // ── iPhone X / XS / XR ───────────────────────────────────────────────────
    "iPhone10,3": 458,   // X (GSM)
    "iPhone10,6": 458,   // X (CDMA)
    "iPhone11,2": 458,   // XS
    "iPhone11,4": 458,   // XS Max (China)
    "iPhone11,6": 458,   // XS Max
    "iPhone11,8": 326,   // XR

    // ── iPhone 11 ────────────────────────────────────────────────────────────
    "iPhone12,1": 326,   // 11
    "iPhone12,3": 458,   // 11 Pro
    "iPhone12,5": 458,   // 11 Pro Max

    // ── iPhone 12 ────────────────────────────────────────────────────────────
    "iPhone13,1": 476,   // 12 mini
    "iPhone13,2": 460,   // 12
    "iPhone13,3": 460,   // 12 Pro
    "iPhone13,4": 458,   // 12 Pro Max

    // ── iPhone 13 ────────────────────────────────────────────────────────────
    "iPhone14,4": 476,   // 13 mini
    "iPhone14,5": 460,   // 13
    "iPhone14,2": 460,   // 13 Pro
    "iPhone14,3": 458,   // 13 Pro Max

    // ── iPhone 14 ────────────────────────────────────────────────────────────
    "iPhone14,7": 460,   // 14
    "iPhone14,8": 458,   // 14 Plus   (2778×1284 @ 458 ppi — same panel as 13 Pro Max)
    "iPhone15,2": 460,   // 14 Pro
    "iPhone15,3": 460,   // 14 Pro Max

    // ── iPhone 15 ────────────────────────────────────────────────────────────
    "iPhone15,4": 460,   // 15
    "iPhone15,5": 460,   // 15 Plus
    "iPhone16,1": 460,   // 15 Pro
    "iPhone16,2": 460,   // 15 Pro Max

    // ── iPhone 16 ────────────────────────────────────────────────────────────
    "iPhone17,1": 460,   // 16 Pro
    "iPhone17,2": 460,   // 16 Pro Max
    "iPhone17,3": 460,   // 16
    "iPhone17,4": 460,   // 16 Plus

    // ── iPod touch ───────────────────────────────────────────────────────────
    "iPod9,1":    326,   // iPod touch 7th gen

    // ── iPad mini ────────────────────────────────────────────────────────────
    "iPad5,1":    326,  "iPad5,2":    326,   // mini 4
    "iPad11,1":   326,  "iPad11,2":   326,   // mini 5
    "iPad14,1":   326,  "iPad14,2":   326,   // mini 6
    "iPad16,1":   326,  "iPad16,2":   326,   // mini 7

    // ── iPad (standard) ──────────────────────────────────────────────────────
    "iPad6,11":   264,  "iPad6,12":   264,   // 5th gen
    "iPad7,5":    264,  "iPad7,6":    264,   // 6th gen
    "iPad7,11":   264,  "iPad7,12":   264,   // 7th gen
    "iPad11,6":   264,  "iPad11,7":   264,   // 8th gen
    "iPad12,1":   264,  "iPad12,2":   264,   // 9th gen
    "iPad13,18":  264,  "iPad13,19":  264,   // 10th gen

    // ── iPad Air ─────────────────────────────────────────────────────────────
    "iPad11,3":   264,  "iPad11,4":   264,   // Air 3
    "iPad13,1":   264,  "iPad13,2":   264,   // Air 4
    "iPad13,16":  264,  "iPad13,17":  264,   // Air 5
    "iPad14,8":   264,  "iPad14,9":   264,   // Air 11" M2 (6th gen)
    "iPad14,10":  264,  "iPad14,11":  264,   // Air 13" M2

    // ── iPad Pro ─────────────────────────────────────────────────────────────
    "iPad7,1":    264,  "iPad7,2":    264,   // Pro 12.9" 2nd gen
    "iPad7,3":    264,  "iPad7,4":    264,   // Pro 10.5"
    "iPad8,1":    264,  "iPad8,2":    264,   // Pro 11" 1st gen (WiFi)
    "iPad8,3":    264,  "iPad8,4":    264,   // Pro 11" 1st gen (WiFi+Cell)
    "iPad8,5":    264,  "iPad8,6":    264,   // Pro 12.9" 3rd gen (WiFi)
    "iPad8,7":    264,  "iPad8,8":    264,   // Pro 12.9" 3rd gen (WiFi+Cell)
    "iPad8,9":    264,  "iPad8,10":   264,   // Pro 11" 2nd gen
    "iPad8,11":   264,  "iPad8,12":   264,   // Pro 12.9" 4th gen
    "iPad13,4":   264,  "iPad13,5":   264,   // Pro 11" 3rd gen (WiFi)
    "iPad13,6":   264,  "iPad13,7":   264,   // Pro 11" 3rd gen (WiFi+Cell)
    "iPad13,8":   264,  "iPad13,9":   264,   // Pro 12.9" 5th gen (WiFi)
    "iPad13,10":  264,  "iPad13,11":  264,   // Pro 12.9" 5th gen (WiFi+Cell)
    "iPad14,3":   264,  "iPad14,4":   264,   // Pro 11" M2
    "iPad14,5":   264,  "iPad14,6":   264,   // Pro 12.9" M2
    "iPad16,3":   264,  "iPad16,4":   264,   // Pro 11" M4
    "iPad16,5":   264,  "iPad16,6":   264,   // Pro 13" M4
]

#endif

// MARK: - Acuity interpretation

func interpretAcuity(_ acuity: String) -> (label: String, color: String) {
    switch acuity {
    case "20/15":
        return ("Better than 20/20 — sharper than average vision. No correction needed.", "success")
    case "20/20":
        return ("20/20 — clinically normal vision. No correction indicated.", "success")
    case "20/25":
        return ("Slightly below 20/20 but within the acceptable range for most daily tasks.", "accent")
    case "20/30":
        return ("Mildly reduced. An eye exam is recommended to see if glasses or contacts would help.", "accent")
    case "20/40":
        return ("Below the legal driving standard in most states. An eye exam and corrective lenses are advised.", "muted")
    case "20/50":
        return ("Moderately reduced. Fine print and detailed tasks will be difficult. See an optometrist.", "muted")
    case "20/70":
        return ("Significantly reduced acuity. Classified as low vision. An ophthalmologist evaluation is recommended.", "danger")
    case "20/100":
        return ("Substantially reduced acuity. Daily activities may be affected. Please see an ophthalmologist.", "danger")
    default:
        return ("Severely reduced acuity. Please seek an urgent evaluation with an ophthalmologist.", "danger")
    }
}
