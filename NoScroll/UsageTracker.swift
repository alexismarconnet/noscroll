import Combine
import Foundation

/// Rend DailyUsage visible par les écrans, sans les redessiner à chaque seconde.
@MainActor
final class UsageTracker: ObservableObject {
    private var usage = DailyUsage()

    func secondPassed(on platform: Platform?) {
        if usage.secondPassed(on: platform) { objectWillChange.send() }
    }

    func useBonus(_ platform: Platform) {
        objectWillChange.send()
        usage.useBonus(platform)
    }

    func isLimitReached(_ platform: Platform) -> Bool { usage.isLimitReached(platform) }
    func isBonusUsed(_ platform: Platform) -> Bool { usage.isBonusUsed(platform) }
    func minutesToday(_ platform: Platform) -> Int { usage.minutesToday(platform) }
    func minutesLast7Days(_ platform: Platform) -> Int { usage.minutesLast7Days(platform) }
}
