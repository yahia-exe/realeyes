import Foundation
import Combine
import FirebaseAuth
import FirebaseFirestore

// MARK: - Saved result models (Firestore-serialisable)

struct SavedLine: Codable {
    let acuity: String
    let letters: [String]
    let userInput: String
    let errors: Int
    let passed: Bool
}

struct SavedResult: Identifiable, Codable {
    let id: String
    let date: Date
    let eye: String
    let correction: String
    let bestAcuity: String
    let passedLines: Int
    let totalLines: Int
    let lines: [SavedLine]
}

// MARK: - Auth + Firestore manager

@MainActor
final class AuthManager: ObservableObject {
    @Published var currentUser: FirebaseAuth.User? = nil
    @Published var isLoading = false
    @Published var errorMessage: String? = nil
    @Published var history: [SavedResult] = []
    @Published var isGuest: Bool = false
    @Published private var isEmailVerifiedLocally: Bool = false
    @Published private var needsLoginVerification: Bool = false

    // False while a freshly-signed-in user still needs to enter their login code.
    var isEmailVerified: Bool { isEmailVerifiedLocally && !needsLoginVerification }

    private var handle: AuthStateDidChangeListenerHandle?
    private let db = Firestore.firestore()

    init() {
        handle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor [weak self] in
                self?.currentUser = user
                if user != nil {
                    await self?.loadUserProfile()
                } else {
                    self?.history = []
                    self?.isEmailVerifiedLocally = false
                }
            }
        }
    }

    deinit {
        if let handle { Auth.auth().removeStateDidChangeListener(handle) }
    }

    // MARK: - Auth

    func signIn(email: String, password: String) async {
        isLoading = true; errorMessage = nil
        // Demo account bypass for App Store review
        if email == "realeyes.tester@gmail.com" {
            do {
                try await Auth.auth().signIn(withEmail: email, password: password)
                needsLoginVerification = false
            } catch {
                errorMessage = friendlyError(error)
            }
            isLoading = false
            return
        }
        // Flag before sign-in so the verification gate shows immediately after
        // the auth state listener fires — prevents a flash of the main app.
        needsLoginVerification = true
        do {
            let result = try await Auth.auth().signIn(withEmail: email, password: password)
            do {
                try await sendVerificationCode(uid: result.user.uid, email: email)
            } catch {
                errorMessage = "Signed in but couldn't send code — tap Resend."
            }
        } catch {
            needsLoginVerification = false
            errorMessage = friendlyError(error)
        }
        isLoading = false
    }

    func continueAsGuest() {
        isGuest = true
    }

    func signUp(email: String, password: String) async {
        isLoading = true; errorMessage = nil
        do {
            let result = try await Auth.auth().createUser(withEmail: email, password: password)
            try await sendVerificationCode(uid: result.user.uid, email: email)
        } catch {
            errorMessage = friendlyError(error)
        }
        isLoading = false
    }

    func verifyCode(_ code: String) async {
        guard let uid = currentUser?.uid else { return }
        isLoading = true; errorMessage = nil

        do {
            let doc  = try await db.collection("users").document(uid).getDocument()
            let data = doc.data() ?? [:]

            guard let stored = data["verificationCode"] as? String else {
                errorMessage = "No code found — tap Resend to get a new one."
                isLoading = false; return
            }
            guard let expiry = (data["verificationExpiry"] as? Timestamp)?.dateValue(),
                  Date() < expiry else {
                errorMessage = "Code expired — tap Resend for a fresh one."
                isLoading = false; return
            }
            guard code.trimmingCharacters(in: .whitespaces) == stored else {
                errorMessage = "Incorrect code. Please try again."
                isLoading = false; return
            }

            try await db.collection("users").document(uid)
                        .setData(["emailVerified": true], merge: true)
            isEmailVerifiedLocally = true
            needsLoginVerification = false

        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    func resendVerification() async {
        guard let uid = currentUser?.uid,
              let email = currentUser?.email else { return }
        isLoading = true; errorMessage = nil
        do {
            try await sendVerificationCode(uid: uid, email: email)
            errorMessage = "New code sent — check your inbox"
        } catch {
            errorMessage = friendlyError(error)
        }
        isLoading = false
    }

    func signOut() {
        if isGuest {
            isGuest = false
            return
        }
        try? Auth.auth().signOut()
        needsLoginVerification = false
        isEmailVerifiedLocally = false
    }

    func deleteAccount() async {
        guard let uid = currentUser?.uid, let user = currentUser else { return }
        isLoading = true; errorMessage = nil
        do {
            // Delete all results subcollection documents
            let snap = try await db.collection("users").document(uid)
                                   .collection("results").getDocuments()
            for doc in snap.documents {
                try await doc.reference.delete()
            }
            // Delete user document
            try await db.collection("users").document(uid).delete()
            // Delete Firebase Auth account
            try await user.delete()
            needsLoginVerification = false
            isEmailVerifiedLocally = false
        } catch {
            errorMessage = friendlyError(error)
        }
        isLoading = false
    }

    func resetPassword(email: String) async {
        isLoading = true; errorMessage = nil
        do {
            try await Auth.auth().sendPasswordReset(withEmail: email)
            errorMessage = "Reset email sent — check your inbox"
        } catch {
            errorMessage = friendlyError(error)
        }
        isLoading = false
    }

    // MARK: - Firestore

    func saveResult(eye: String, correction: String, results: [LineResult]) async {
        guard let uid = currentUser?.uid else { return }
        let lines = results.map {
            SavedLine(acuity: $0.acuity, letters: $0.letters,
                      userInput: $0.userInput, errors: $0.errors, passed: $0.passed)
        }
        let data: [String: Any] = [
            "date":        Timestamp(date: Date()),
            "eye":         eye,
            "correction":  correction,
            "bestAcuity":  bestAcuity(from: results),
            "passedLines": results.filter(\.passed).count,
            "totalLines":  results.count,
            "lines":       lines.map {
                ["acuity": $0.acuity, "letters": $0.letters,
                 "userInput": $0.userInput, "errors": $0.errors, "passed": $0.passed]
            }
        ]
        _ = try? await db.collection("users").document(uid)
                         .collection("results").addDocument(data: data)
        await loadHistory()
    }

    func loadHistory() async {
        guard let uid = currentUser?.uid else { return }
        guard let snap = try? await db.collection("users").document(uid)
                                       .collection("results")
                                       .order(by: "date", descending: true)
                                       .limit(to: 50)
                                       .getDocuments() else { return }
        history = snap.documents.compactMap { doc -> SavedResult? in
            let d = doc.data()
            guard
                let ts       = d["date"]        as? Timestamp,
                let eye      = d["eye"]         as? String,
                let corr     = d["correction"]  as? String,
                let best     = d["bestAcuity"]  as? String,
                let passed   = d["passedLines"] as? Int,
                let total    = d["totalLines"]  as? Int,
                let rawLines = d["lines"]       as? [[String: Any]]
            else { return nil }

            let lines: [SavedLine] = rawLines.compactMap { l in
                guard
                    let acuity     = l["acuity"]    as? String,
                    let letters    = l["letters"]   as? [String],
                    let input      = l["userInput"] as? String,
                    let errors     = l["errors"]    as? Int,
                    let linePassed = l["passed"]    as? Bool
                else { return nil }
                return SavedLine(acuity: acuity, letters: letters,
                                 userInput: input, errors: errors, passed: linePassed)
            }
            return SavedResult(id: doc.documentID, date: ts.dateValue(),
                               eye: eye, correction: corr, bestAcuity: best,
                               passedLines: passed, totalLines: total, lines: lines)
        }
    }

    // MARK: - Private helpers

    /// Generates a 6-digit code, stores it in Firestore (24-hour expiry), and emails it.
    private func sendVerificationCode(uid: String, email: String) async throws {
        let code   = String(format: "%06d", Int.random(in: 0...999999))
        let expiry = Date().addingTimeInterval(24 * 3600)

        try await db.collection("users").document(uid).setData([
            "emailVerified":      false,
            "verificationCode":   code,
            "verificationExpiry": Timestamp(date: expiry)
        ], merge: true)

        try await EmailService.sendHTML(
            to:      email,
            subject: "Verify Your RealEyes Account",
            html:    buildVerificationHTML(code: code)
        )
    }

    /// Loads the verified flag from Firestore (falls back to Firebase Auth's flag for legacy users).
    func loadUserProfile() async {
        guard let uid = currentUser?.uid else { return }
        // Demo account bypass for App Store review
        if currentUser?.email == "realeyes.tester@gmail.com" {
            isEmailVerifiedLocally = true
            await loadHistory()
            return
        }
        if let doc  = try? await db.collection("users").document(uid).getDocument(),
           let data = doc.data(),
           let v    = data["emailVerified"] as? Bool {
            isEmailVerifiedLocally = v
        } else {
            // Fallback: honour Firebase's built-in flag (e.g. accounts created before this system)
            isEmailVerifiedLocally = currentUser?.isEmailVerified ?? false
        }
        await loadHistory()
    }

    private func friendlyError(_ error: Error) -> String {
        let code = AuthErrorCode(rawValue: (error as NSError).code)
        switch code {
        case .emailAlreadyInUse:  return "That email is already registered."
        case .invalidEmail:       return "Please enter a valid email address."
        case .weakPassword:       return "Password must be at least 6 characters."
        case .wrongPassword,
             .invalidCredential: return "Incorrect email or password."
        case .userNotFound:       return "No account found with that email."
        case .networkError:       return "Network error — check your connection."
        default:                  return error.localizedDescription
        }
    }
}
