import Foundation

/// Temps passé par plateforme et par jour, limites et bonus. Tout reste sur l'iPhone.
struct DailyUsage {
    static let bonusMinutes = 5
    private static let daysKey = "usage.days"
    private static let bonusKey = "usage.bonus"
    private static let keptDays = 7

    private let defaults: UserDefaults
    private let now: () -> Date
    private var calendar = Calendar(identifier: .gregorian)
    /// [jour: [plateforme: secondes]]
    private var days: [String: [String: Int]]
    private var lastDay: String

    init(defaults: UserDefaults = .standard, timeZone: TimeZone = .current, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.now = now
        calendar.timeZone = timeZone
        days = defaults.dictionary(forKey: Self.daysKey) as? [String: [String: Int]] ?? [:]
        lastDay = ""
        lastDay = dayKey()
    }

    /// Appelé chaque seconde. `platform` est la plateforme utilisée, ou nil si rien ne doit être compté.
    /// Renvoie vrai quand l'écran doit être mis à jour (minute pleine, ou nouveau jour).
    mutating func secondPassed(on platform: Platform?) -> Bool {
        let today = dayKey()
        let isNewDay = today != lastDay
        lastDay = today
        guard let platform else { return isNewDay }

        let seconds = secondsToday(platform) + 1
        days[today, default: [:]][platform.rawValue] = seconds
        let kept = recentDays()
        days = days.filter { kept.contains($0.key) }
        defaults.set(days, forKey: Self.daysKey)
        return isNewDay || seconds % 60 == 0
    }

    func minutesToday(_ platform: Platform) -> Int {
        secondsToday(platform) / 60
    }

    func minutesLast7Days(_ platform: Platform) -> Int {
        recentDays().reduce(0) { $0 + (days[$1]?[platform.rawValue] ?? 0) } / 60
    }

    func isLimitReached(_ platform: Platform) -> Bool {
        let limit = defaults.integer(forKey: SettingKey.limit(platform))
        guard limit > 0 else { return false }
        let allowed = limit + (isBonusUsed(platform) ? Self.bonusMinutes : 0)
        return secondsToday(platform) >= allowed * 60
    }

    /// Le bonus ne sert qu'une fois par jour et par plateforme.
    func isBonusUsed(_ platform: Platform) -> Bool {
        bonuses[platform.rawValue] == dayKey()
    }

    func useBonus(_ platform: Platform) {
        var updated = bonuses
        updated[platform.rawValue] = dayKey()
        defaults.set(updated, forKey: Self.bonusKey)
    }

    private var bonuses: [String: String] {
        defaults.dictionary(forKey: Self.bonusKey) as? [String: String] ?? [:]
    }

    private func secondsToday(_ platform: Platform) -> Int {
        days[dayKey()]?[platform.rawValue] ?? 0
    }

    private func recentDays() -> [String] {
        (0..<Self.keptDays).map { dayKey(daysAgo: $0) }
    }

    private func dayKey(daysAgo: Int = 0) -> String {
        let date = calendar.date(byAdding: .day, value: -daysAgo, to: now()) ?? now()
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
