import XCTest
@testable import NoScroll

final class DailyUsageTests: XCTestCase {
    private final class Clock {
        // 15 janvier 2027 à 12:00 UTC
        var date = Date(timeIntervalSince1970: 1_800_014_400)
    }

    private var defaults: UserDefaults!
    private let suite = "noscroll.tests.usage"
    private let clock = Clock()

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    private func makeUsage() -> DailyUsage {
        DailyUsage(defaults: defaults, timeZone: TimeZone(secondsFromGMT: 0)!, now: { [clock] in clock.date })
    }

    private func spend(_ seconds: Int, on platform: Platform, _ usage: inout DailyUsage) {
        for _ in 0..<seconds { _ = usage.secondPassed(on: platform) }
    }

    private func advance(days: Int = 0, hours: Int = 0) {
        clock.date += TimeInterval(days * 86_400 + hours * 3_600)
    }

    func testCountsEachPlatformSeparately() {
        var usage = makeUsage()
        spend(125, on: .instagram, &usage)
        spend(60, on: .youtube, &usage)
        XCTAssertEqual(usage.minutesToday(.instagram), 2)
        XCTAssertEqual(usage.minutesToday(.youtube), 1)
        XCTAssertEqual(usage.minutesToday(.snapchat), 0)
    }

    func testNothingIsCountedWithoutAPlatform() {
        var usage = makeUsage()
        for _ in 0..<120 { XCTAssertFalse(usage.secondPassed(on: nil)) }
        XCTAssertTrue(Platform.allCases.allSatisfy { usage.minutesToday($0) == 0 })
    }

    func testScreenIsRefreshedOnlyOnFullMinutes() {
        var usage = makeUsage()
        let refreshes = (1...120).filter { _ in usage.secondPassed(on: .instagram) }
        XCTAssertEqual(refreshes, [60, 120])
    }

    func testNoLimitByDefault() {
        var usage = makeUsage()
        spend(7_200, on: .instagram, &usage)
        XCTAssertFalse(usage.isLimitReached(.instagram))
    }

    /// La limite tombe à la seconde près, sur une minute pleine : l'écran est donc bien rafraîchi.
    func testLimitIsReachedExactlyOnTimeAndRefreshesTheScreen() {
        defaults.set(10, forKey: SettingKey.limit(.instagram))
        var usage = makeUsage()
        spend(599, on: .instagram, &usage)
        XCTAssertFalse(usage.isLimitReached(.instagram))
        XCTAssertTrue(usage.secondPassed(on: .instagram))
        XCTAssertTrue(usage.isLimitReached(.instagram))
        XCTAssertFalse(usage.isLimitReached(.youtube))
    }

    func testBonusGivesFiveMinutesOnce() {
        defaults.set(10, forKey: SettingKey.limit(.instagram))
        var usage = makeUsage()
        spend(600, on: .instagram, &usage)
        XCTAssertFalse(usage.isBonusUsed(.instagram))
        usage.useBonus(.instagram)
        XCTAssertTrue(usage.isBonusUsed(.instagram))
        XCTAssertFalse(usage.isBonusUsed(.youtube))
        XCTAssertFalse(usage.isLimitReached(.instagram))
        spend(299, on: .instagram, &usage)
        XCTAssertFalse(usage.isLimitReached(.instagram))
        spend(1, on: .instagram, &usage)
        XCTAssertTrue(usage.isLimitReached(.instagram))
        usage.useBonus(.instagram)
        XCTAssertTrue(usage.isLimitReached(.instagram), "le bonus ne se cumule pas")
    }

    /// Écran « Limite atteinte » laissé ouvert à minuit : il doit disparaître tout seul.
    func testMidnightResetsLimitAndBonusAndRefreshesTheScreen() {
        defaults.set(10, forKey: SettingKey.limit(.instagram))
        var usage = makeUsage()
        spend(600, on: .instagram, &usage)
        usage.useBonus(.instagram)
        spend(300, on: .instagram, &usage)
        XCTAssertTrue(usage.isLimitReached(.instagram))

        advance(hours: 11)
        XCTAssertFalse(usage.secondPassed(on: nil))
        XCTAssertTrue(usage.isLimitReached(.instagram), "23 h : toujours bloqué")
        advance(hours: 1)
        XCTAssertTrue(usage.secondPassed(on: nil))
        XCTAssertFalse(usage.isLimitReached(.instagram))
        XCTAssertFalse(usage.isBonusUsed(.instagram))
        XCTAssertEqual(usage.minutesToday(.instagram), 0)
    }

    func testSurvivesRestart() {
        defaults.set(10, forKey: SettingKey.limit(.instagram))
        var usage = makeUsage()
        spend(600, on: .instagram, &usage)
        XCTAssertTrue(makeUsage().isLimitReached(.instagram), "relancer l'appli ne remet pas le compteur à zéro")
        usage.useBonus(.instagram)
        XCTAssertTrue(makeUsage().isBonusUsed(.instagram))
    }

    func testWeekTotalCoversExactlySevenDays() {
        var usage = makeUsage()
        for _ in 0..<10 {
            spend(60, on: .youtube, &usage)
            advance(days: 1)
        }
        advance(days: -1)
        XCTAssertEqual(usage.minutesLast7Days(.youtube), 7)
        advance(days: 3)
        XCTAssertEqual(usage.minutesLast7Days(.youtube), 4, "les jours sans utilisation comptent dans les 7 jours")
        XCTAssertEqual((defaults.dictionary(forKey: "usage.days") ?? [:]).count, 7, "les vieux jours sont effacés")
    }
}
