import Foundation

/// Décide quand montrer la pause de 5 secondes : à la première ouverture de chaque plateforme,
/// puis de nouveau quand on revient dans l'appli après l'avoir vraiment quittée.
struct PauseGate {
    static let pauseSeconds = 5
    /// Une courte sortie (copier un code reçu par SMS) ne redéclenche pas la pause.
    static let shortAbsence: TimeInterval = 60

    private(set) var pausing: Platform?
    private var alreadyOpened: Set<Platform> = []
    private var leftAt: Date?

    mutating func open(_ platform: Platform, enabled: Bool) {
        pausing = enabled && !alreadyOpened.contains(platform) ? platform : nil
    }

    /// Passage à un écran sans pause (Réglages).
    mutating func close() {
        pausing = nil
    }

    mutating func pauseEnded() {
        if let platform = pausing { alreadyOpened.insert(platform) }
        pausing = nil
    }

    mutating func appLeft(at date: Date) {
        leftAt = date
    }

    mutating func appReturned(at date: Date, showing platform: Platform?, enabled: Bool) {
        guard let left = leftAt else { return }
        leftAt = nil
        guard date.timeIntervalSince(left) >= Self.shortAbsence else { return }
        alreadyOpened = []
        if let platform { open(platform, enabled: enabled) }
    }
}
