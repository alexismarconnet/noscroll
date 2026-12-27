import Foundation

/// Noms des réglages enregistrés sur l'iPhone.
enum SettingKey {
    static let showSnap = "showSnap"
    static let pause = "pause"
    static let reminder = "reminder"
    static let exitButtonOnRight = "exitButton.right"
    static let exitButtonHeight = "exitButton.height"
    static func filter(_ id: String) -> String { "filter." + id }
    /// Limite quotidienne en minutes, 0 = aucune.
    static func limit(_ platform: Platform) -> String { "limit." + platform.rawValue }
}

extension UserDefaults {
    func bool(_ key: String, default value: Bool) -> Bool {
        object(forKey: key) == nil ? value : bool(forKey: key)
    }

    /// Noms des filtres activés pour une plateforme.
    func enabledFilters(for platform: Platform) -> Set<String> {
        Set(platform.site.filters.filter { bool(SettingKey.filter($0.id), default: $0.on) }.map(\.id))
    }
}

/// Affaiblir une protection demande d'attendre. La renforcer est toujours immédiat.
enum Protection {
    static let waitSeconds = 30

    static func isWeakened(from old: Bool, to new: Bool) -> Bool {
        old && !new
    }

    /// Limites en minutes, 0 = aucune limite.
    static func isWeakened(from old: Int, to new: Int) -> Bool {
        old != 0 && (new == 0 || new > old)
    }
}
