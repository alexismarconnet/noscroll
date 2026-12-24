import Foundation

/// Version de l'appli et date limite de réinstallation.
enum InstallInfo {
    private static let buildKey = "install.build"
    private static let dateKey = "install.date"
    private static let freeAccountDays = 7
    private static let reminderHour = 18

    static var version: String { info("CFBundleShortVersionString") }
    static var build: String { info("CFBundleVersion") }

    private static func info(_ key: String) -> String {
        Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "?"
    }

    /// Mémorise la date du premier lancement de chaque build.
    static func recordLaunch(build: String = build, at date: Date = Date(), in defaults: UserDefaults = .standard) {
        guard defaults.string(forKey: buildKey) != build || defaults.object(forKey: dateKey) == nil else { return }
        defaults.set(build, forKey: buildKey)
        defaults.set(date, forKey: dateKey)
    }

    /// Date d'expiration de l'appli installée.
    static var expirationDate: Date {
        let profile = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision")
            .flatMap { try? Data(contentsOf: $0) }
        return expirationDate(profile: profile, in: .standard)
    }

    /// La signature posée par Sideloadly contient la date exacte, y compris quand on réinstalle
    /// le même .ipa. À défaut : premier lancement de ce build + 7 jours.
    static func expirationDate(profile: Data?, in defaults: UserDefaults) -> Date {
        if let profile, let date = expirationDate(inProfile: profile) { return date }
        let installed = defaults.object(forKey: dateKey) as? Date ?? Date()
        return installed.addingTimeInterval(TimeInterval(freeAccountDays * 24 * 3600))
    }

    /// Le fichier de signature est binaire, mais contient un texte XML avec la date.
    private static func expirationDate(inProfile data: Data) -> Date? {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(
                from: data.subdata(in: start.lowerBound..<end.upperBound), format: nil) as? [String: Any]
        else { return nil }
        return plist["ExpirationDate"] as? Date
    }

    /// La veille de l'expiration à 18 h, ou nil s'il est trop tard pour prévenir.
    static func reminderDate(expiration: Date, now: Date, calendar: Calendar = .current) -> Date? {
        guard let dayBefore = calendar.date(byAdding: .day, value: -1, to: expiration),
              let reminder = calendar.date(bySettingHour: reminderHour, minute: 0, second: 0, of: dayBefore),
              reminder > now else { return nil }
        return reminder
    }
}
