import SwiftUI
#if os(iOS)
import MessageUI
#endif

// MARK: - Mail composer (iOS)

#if os(iOS)
struct MailComposer: UIViewControllerRepresentable {
    let recipient: String
    let subject: String
    let htmlBody: String
    @Binding var isPresented: Bool

    static var canSendMail: Bool { MFMailComposeViewController.canSendMail() }

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let vc = MFMailComposeViewController()
        vc.setToRecipients([recipient])
        vc.setSubject(subject)
        vc.setMessageBody(htmlBody, isHTML: true)
        vc.mailComposeDelegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(isPresented: $isPresented) }

    class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        @Binding var isPresented: Bool
        init(isPresented: Binding<Bool>) { _isPresented = isPresented }
        func mailComposeController(_ controller: MFMailComposeViewController,
                                   didFinishWith result: MFMailComposeResult, error: Error?) {
            isPresented = false
        }
    }
}
#endif

// MARK: - Shared eye icon (SVG, matches the app icon)

private let eyeIconSVG = """
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="72" height="72" style="display:block;margin:0 auto 18px;">
  <defs>
    <radialGradient id="re_bg" cx="44%" cy="36%" r="70%">
      <stop offset="0%" stop-color="#1C3060"/>
      <stop offset="55%" stop-color="#0D1830"/>
      <stop offset="100%" stop-color="#060B18"/>
    </radialGradient>
    <linearGradient id="re_ey" x1="0.5" y1="0" x2="0.5" y2="1">
      <stop offset="0%" stop-color="#82EEFF"/>
      <stop offset="100%" stop-color="#33B2E5"/>
    </linearGradient>
    <radialGradient id="re_ir" cx="50%" cy="43%" r="55%">
      <stop offset="0%" stop-color="#1A4A80"/>
      <stop offset="100%" stop-color="#0A1525"/>
    </radialGradient>
  </defs>
  <circle cx="50" cy="50" r="49.5" fill="url(#re_bg)"/>
  <circle cx="50" cy="50" r="48" fill="none" stroke="rgba(60,185,235,0.5)" stroke-width="1.5"/>
  <circle cx="50" cy="50" r="46" fill="none" stroke="rgba(60,185,235,0.08)" stroke-width="5"/>
  <path d="M14,50 Q50,20 86,50 Q50,80 14,50Z" fill="url(#re_ey)"/>
  <circle cx="50" cy="50" r="15" fill="url(#re_ir)"/>
  <circle cx="50" cy="50" r="9" fill="#060B18"/>
</svg>
"""

// MARK: - HTML verification email builder

func buildVerificationHTML(code: String) -> String {
    // Display as "123 456" for readability
    let formatted = String(code.prefix(3)) + " " + String(code.suffix(3))

    return """
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width,initial-scale=1">
      <title>Verify Your RealEyes Account</title>
    </head>
    <body style="margin:0;padding:0;background:#070B1A;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Helvetica,Arial,sans-serif;">
      <div style="max-width:520px;margin:0 auto;padding:40px 24px 48px;">

        <!-- Header -->
        <div style="text-align:center;padding:36px 0 28px;">
          \(eyeIconSVG)
          <h1 style="margin:0;font-size:24px;font-weight:900;color:#ffffff;letter-spacing:5px;">REALEYES</h1>
          <p style="margin:6px 0 0;color:#00E0FF;font-size:12px;font-weight:600;letter-spacing:2px;text-transform:uppercase;">Vision Test</p>
        </div>

        <!-- Card -->
        <div style="background:#141828;border:1px solid #1E2A4A;border-radius:20px;padding:36px 28px;text-align:center;margin-bottom:16px;">
          <div style="font-size:30px;margin-bottom:16px;">✉️</div>
          <h2 style="margin:0 0 10px;font-size:20px;font-weight:800;color:#ffffff;">Verify Your Account</h2>
          <p style="margin:0 0 28px;font-size:14px;color:#8899AA;line-height:1.7;">
            Enter this code in the RealEyes app to verify your email address. It expires in <strong style="color:#C8D8E8;">24 hours</strong>.
          </p>

          <!-- Code block -->
          <div style="display:inline-block;background:#0D1225;border:1px solid rgba(0,224,255,0.3);border-radius:16px;padding:20px 40px;margin-bottom:24px;">
            <div style="font-size:40px;font-weight:900;color:#00E0FF;letter-spacing:10px;font-family:monospace;">\(formatted)</div>
            <div style="font-size:11px;color:#3A4A6A;margin-top:8px;letter-spacing:1px;text-transform:uppercase;">Your verification code</div>
          </div>

          <p style="margin:0;font-size:12px;color:#3A4A6A;line-height:1.6;">
            Didn't create a RealEyes account? You can safely ignore this email.
          </p>
        </div>

        <!-- Footer -->
        <p style="text-align:center;color:#2A3A5A;font-size:11px;margin:0;letter-spacing:0.5px;">
          RealEyes Vision Test &nbsp;·&nbsp; For personal use only
        </p>

      </div>
    </body>
    </html>
    """
}

// MARK: - HTML results builder

func buildResultsHTML(results: [LineResult], eye: String, correction: String) -> String {
    let best   = bestAcuity(from: results)
    let passed = results.filter(\.passed).count
    let interp = interpretAcuity(best)

    let acuityColor: String
    switch interp.color {
    case "success": acuityColor = "#00C48C"
    case "accent":  acuityColor = "#00E0FF"
    case "danger":  acuityColor = "#FF4D6A"
    default:        acuityColor = "#8899AA"
    }

    let rows = results.map { r -> String in
        let passed     = r.passed
        let rowBg      = passed ? "rgba(0,196,140,0.05)" : "rgba(255,77,106,0.05)"
        let dotColor   = passed ? "#00C48C" : "#FF4D6A"
        let badgeText  = r.errors == 0 ? "Perfect" : r.errors == 1 ? "1 error" : "\(r.errors) errors"
        let badgeColor = r.errors == 0 ? "#00C48C" : r.errors == 1 ? "#00E0FF" : "#FF4D6A"
        let badgeBg    = r.errors == 0 ? "rgba(0,196,140,0.15)" : r.errors == 1 ? "rgba(0,224,255,0.15)" : "rgba(255,77,106,0.15)"
        return """
        <tr style="background:\(rowBg);">
          <td style="padding:12px 14px;border-bottom:1px solid #1E2A4A;">
            <div style="display:flex;align-items:center;gap:8px;">
              <span style="display:inline-block;width:7px;height:7px;border-radius:50%;background:\(dotColor);flex-shrink:0;"></span>
              <span style="color:#fff;font-weight:700;font-size:14px;">\(r.acuity)</span>
            </div>
          </td>
          <td style="padding:12px 14px;border-bottom:1px solid #1E2A4A;color:#8899AA;font-family:monospace;font-size:13px;letter-spacing:2px;">\(r.letters.joined(separator:" "))</td>
          <td style="padding:12px 14px;border-bottom:1px solid #1E2A4A;color:#C8D8E8;font-family:monospace;font-size:13px;letter-spacing:2px;">\(r.userInput.isEmpty ? "—" : r.userInput)</td>
          <td style="padding:12px 14px;border-bottom:1px solid #1E2A4A;text-align:right;">
            <span style="display:inline-block;background:\(badgeBg);color:\(badgeColor);font-size:11px;font-weight:700;padding:3px 10px;border-radius:20px;">\(badgeText)</span>
          </td>
        </tr>
        """
    }.joined()

    let dateStr: String = {
        let f = DateFormatter()
        f.dateStyle = .long
        f.timeStyle = .short
        return f.string(from: Date())
    }()

    // Build a simple pass/fail bar (filled blocks)
    let barHTML = results.map { r in
        let c = r.passed ? "#00C48C" : "#FF4D6A"
        return "<span style='display:inline-block;width:18px;height:6px;border-radius:3px;background:\(c);margin:0 2px;'></span>"
    }.joined()

    return """
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width,initial-scale=1">
      <title>RealEyes Vision Test Results</title>
    </head>
    <body style="margin:0;padding:0;background:#070B1A;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Helvetica,Arial,sans-serif;-webkit-font-smoothing:antialiased;">
      <div style="max-width:580px;margin:0 auto;padding:32px 20px 48px;">

        <!-- ── Header ───────────────────────────────────────────────────── -->
        <div style="text-align:center;padding:40px 0 32px;">
          \(eyeIconSVG)
          <h1 style="margin:0;font-size:26px;font-weight:900;color:#ffffff;letter-spacing:5px;text-transform:uppercase;">RealEyes</h1>
          <p style="margin:6px 0 0;color:#00E0FF;font-size:13px;font-weight:600;letter-spacing:1px;text-transform:uppercase;">Vision Test Results</p>
          <p style="margin:10px 0 0;color:#3A4A6A;font-size:12px;">\(dateStr)</p>
        </div>

        <!-- ── Score card ────────────────────────────────────────────────── -->
        <div style="background:#141828;border:1px solid #1E2A4A;border-radius:20px;padding:32px 24px;margin-bottom:16px;text-align:center;">
          <!-- Acuity value -->
          <div style="font-size:52px;font-weight:900;color:#00E0FF;line-height:1;letter-spacing:-1px;">\(best)</div>
          <div style="color:#8899AA;font-size:12px;margin-top:6px;text-transform:uppercase;letter-spacing:1.5px;">Best Visual Acuity</div>

          <!-- Interpretation pill -->
          <div style="display:inline-block;margin-top:16px;background:\(acuityColor)22;border:1px solid \(acuityColor)55;border-radius:999px;padding:6px 20px;">
            <span style="font-size:14px;font-weight:700;color:\(acuityColor);">\(interp.label)</span>
          </div>

          <!-- Pass/fail bar -->
          <div style="margin-top:20px;">\(barHTML)</div>

          <!-- Tags -->
          <div style="margin-top:18px;display:flex;flex-wrap:wrap;justify-content:center;gap:8px;">
            <span style="background:#0D1225;border:1px solid #1E2A4A;border-radius:999px;padding:5px 14px;font-size:12px;color:#8899AA;">\(eye)</span>
            <span style="background:#0D1225;border:1px solid #1E2A4A;border-radius:999px;padding:5px 14px;font-size:12px;color:#8899AA;">\(correction)</span>
            <span style="background:#0D1225;border:1px solid #1E2A4A;border-radius:999px;padding:5px 14px;font-size:12px;color:#8899AA;">\(passed) / \(results.count) lines passed</span>
          </div>
        </div>

        <!-- ── Line breakdown ────────────────────────────────────────────── -->
        <div style="background:#141828;border:1px solid #1E2A4A;border-radius:20px;overflow:hidden;margin-bottom:16px;">
          <div style="padding:18px 20px 14px;border-bottom:1px solid #1E2A4A;">
            <span style="font-size:11px;font-weight:700;letter-spacing:2px;color:#8899AA;text-transform:uppercase;">Line Breakdown</span>
          </div>
          <table style="width:100%;border-collapse:collapse;font-size:13px;">
            <thead>
              <tr style="background:#0D1225;">
                <th style="text-align:left;color:#8899AA;font-weight:600;font-size:11px;padding:10px 14px;text-transform:uppercase;letter-spacing:1px;">Acuity</th>
                <th style="text-align:left;color:#8899AA;font-weight:600;font-size:11px;padding:10px 14px;text-transform:uppercase;letter-spacing:1px;">Expected</th>
                <th style="text-align:left;color:#8899AA;font-weight:600;font-size:11px;padding:10px 14px;text-transform:uppercase;letter-spacing:1px;">Your Answer</th>
                <th style="text-align:right;color:#8899AA;font-weight:600;font-size:11px;padding:10px 14px;text-transform:uppercase;letter-spacing:1px;">Result</th>
              </tr>
            </thead>
            <tbody>\(rows)</tbody>
          </table>
        </div>

        <!-- ── Disclaimer ────────────────────────────────────────────────── -->
        <div style="background:#141828;border:1px solid #1E2A4A;border-radius:14px;padding:16px 20px;margin-bottom:32px;">
          <p style="margin:0;font-size:12px;color:#556070;line-height:1.7;">
            ⚠️&nbsp; This is a <strong style="color:#8899AA;">screening tool only</strong> and does not replace a professional eye examination. Please consult a qualified optometrist or ophthalmologist for a comprehensive assessment.
          </p>
        </div>

        <!-- ── Footer ───────────────────────────────────────────────────── -->
        <p style="text-align:center;color:#2A3A5A;font-size:11px;margin:0;letter-spacing:0.5px;">Sent by RealEyes Vision Test &nbsp;·&nbsp; For personal use only</p>

      </div>
    </body>
    </html>
    """
}
