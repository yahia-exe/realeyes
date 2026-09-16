import Foundation
import Network

enum EmailService {

    static let senderEmail = "realeyes.results@gmail.com"
    static let appPassword  = "gjxt cokz whlo gkmd"

    static func sendHTML(to: String, subject: String, html: String) async throws {
        let mime = buildMIME(from: senderEmail, to: to, subject: subject, html: html)
        let pass = appPassword.filter { !$0.isWhitespace }

        try await GmailSMTPSession.run(
            username: senderEmail, password: pass,
            from: senderEmail, to: to, mime: mime
        )
    }

    private static func buildMIME(from: String, to: String,
                                  subject: String, html: String) -> String {
        let b64 = Data(html.utf8).base64EncodedString(options: .lineLength76Characters)
        return """
        From: RealEyes Vision Test <\(from)>\r
        To: \(to)\r
        Subject: \(subject)\r
        MIME-Version: 1.0\r
        Content-Type: text/html; charset=UTF-8\r
        Content-Transfer-Encoding: base64\r
        \r
        \(b64)
        """
    }

    enum SMTPError: LocalizedError {
        case connectionFailed, authFailed, sendFailed(String)

        var errorDescription: String? {
            switch self {
            case .connectionFailed: return "Could not reach Gmail. Check your internet connection."
            case .authFailed:       return "Gmail login failed. Check the app password."
            case .sendFailed(let m): return "Send failed: \(m)"
            }
        }
    }
}

private final class GmailSMTPSession {

    static func run(username: String, password: String,
                    from: String, to: String, mime: String) async throws {
        try await withCheckedThrowingContinuation { cont in
            let s = GmailSMTPSession(username: username, password: password,
                                     from: from, to: to, mime: mime) {
                cont.resume(with: $0)
            }
            s.selfRetain = s
            s.connect()
        }
    }

    private enum State {
        case greeting, ehlo, authLogin, authUser, authPass
        case mailFrom, rcptTo, data, body, quit
    }

    private let username:   String
    private let password:   String
    private let from:       String
    private let to:         String
    private let mime:       String
    private let completion: (Result<Void, Error>) -> Void

    private let queue = DispatchQueue(label: "com.realeyes.smtp")
    private var connection: NWConnection?
    private var buffer = ""
    private var state  = State.greeting
    private var done   = false
    var selfRetain: GmailSMTPSession?

    private init(username: String, password: String, from: String, to: String,
                 mime: String, completion: @escaping (Result<Void, Error>) -> Void) {
        self.username   = username
        self.password   = password
        self.from       = from
        self.to         = to
        self.mime       = mime
        self.completion = completion
    }

    private func connect() {
        connection = NWConnection(host: "smtp.gmail.com", port: 465, using: .tls)

        connection?.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:          self?.receive()
            case .failed(let e):  self?.end(.failure(e))
            default:              break
            }
        }
        connection?.start(queue: queue)

        queue.asyncAfter(deadline: .now() + 30) { [weak self] in
            self?.end(.failure(EmailService.SMTPError.connectionFailed))
        }
    }

    private func receive() {
        connection?.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, isEOF, error in
            guard let self else { return }
            if let error { end(.failure(error)); return }
            if let data, let text = String(data: data, encoding: .utf8) {
                buffer += text
                processBuffer()
            }
            if !isEOF { receive() }
        }
    }

    private func processBuffer() {
        while let crlfRange = buffer.range(of: "\r\n") {
            let line = String(buffer[buffer.startIndex ..< crlfRange.lowerBound])
            buffer.removeSubrange(buffer.startIndex ..< crlfRange.upperBound)

            guard line.count >= 3, let code = Int(line.prefix(3)) else { continue }
            let isFinalLine = line.count == 3 || line.dropFirst(3).first == " "
            if isFinalLine { step(code: code, line: line) }
        }
    }

    private func step(code: Int, line: String) {
        switch (state, code) {
        case (.greeting, 220): state = .ehlo;      send("EHLO localhost")
        case (.ehlo,     250): state = .authLogin;  send("AUTH LOGIN")
        case (.authLogin, 334): state = .authUser;  send(b64(username))
        case (.authUser,  334): state = .authPass;  send(b64(password))
        case (.authPass,  235): state = .mailFrom;  send("MAIL FROM:<\(from)>")
        case (.mailFrom,  250): state = .rcptTo;    send("RCPT TO:<\(to)>")
        case (.rcptTo,    250): state = .data;      send("DATA")
        case (.data,      354): state = .body;      send(mime + "\r\n.")
        case (.body,      250): state = .quit;      send("QUIT")
        case (.quit,      221): end(.success(()))
        case (_, 535):          end(.failure(EmailService.SMTPError.authFailed))
        case (_, let c) where c >= 400:
            end(.failure(EmailService.SMTPError.sendFailed("SMTP \(c): \(line)")))
        default: break
        }
    }

    private func send(_ text: String) {
        let data = Data((text + "\r\n").utf8)
        connection?.send(content: data, completion: .contentProcessed { [weak self] error in
            if let error { self?.end(.failure(error)) }
        })
    }

    private func b64(_ string: String) -> String {
        Data(string.utf8).base64EncodedString()
    }

    private func end(_ result: Result<Void, Error>) {
        guard !done else { return }
        done = true
        connection?.cancel()
        let cb = completion
        selfRetain = nil
        cb(result)
    }
}
