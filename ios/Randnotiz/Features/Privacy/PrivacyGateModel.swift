import Foundation
import Observation

/// Decides whether the signed-in user must see the privacy notice (A3) first.
/// Plan section 4.4: no entry can be saved before the notice is accepted, so the
/// whole app waits behind this gate.
@MainActor
@Observable
final class PrivacyGateModel {
    enum State: Equatable {
        case checking
        /// The profile could not be read. Nothing is shown until it can be.
        case checkFailed
        case needsAcceptance
        case accepted
    }

    private(set) var state: State = .checking
    private(set) var isAccepting = false
    /// Set when saving the acceptance fails. The notice stays on screen.
    private(set) var acceptFailed = false

    private let profiles: any ProfileRepository

    init(profiles: any ProfileRepository) {
        self.profiles = profiles
    }

    func check() async {
        state = .checking
        do {
            state = try await profiles.privacyAcceptedAt() == nil ? .needsAcceptance : .accepted
        } catch is CancellationError {
            return
        } catch {
            state = .checkFailed
        }
    }

    func accept() async {
        guard !isAccepting else { return }
        isAccepting = true
        acceptFailed = false
        defer { isAccepting = false }
        do {
            try await profiles.acceptPrivacyNotice()
            state = .accepted
        } catch {
            acceptFailed = true
        }
    }
}
