import XCTest
@testable import NoScroll

final class SettingsTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "noscroll.tests.settings"

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    /// Sans rien régler, les vidéos courtes sont bloquées partout.
    func testShortVideosAreBlockedByDefault() {
        XCTAssertEqual(defaults.enabledFilters(for: .instagram), ["igReels", "igAppButton"])
        XCTAssertEqual(defaults.enabledFilters(for: .youtube), ["ytShorts", "ytAppButton"])
        XCTAssertEqual(defaults.enabledFilters(for: .snapchat), ["snapSpotlight", "snapStories"])
    }

    func testSwitchesAreTakenIntoAccount() {
        defaults.set(false, forKey: SettingKey.filter("igReels"))
        defaults.set(true, forKey: SettingKey.filter("igExplore"))
        XCTAssertEqual(defaults.enabledFilters(for: .instagram), ["igAppButton", "igExplore"])
        XCTAssertEqual(defaults.enabledFilters(for: .youtube), ["ytShorts", "ytAppButton"])
    }

    func testBoolWithDefault() {
        XCTAssertTrue(defaults.bool("absent", default: true))
        XCTAssertFalse(defaults.bool("absent", default: false))
        defaults.set(false, forKey: "present")
        XCTAssertFalse(defaults.bool("present", default: true))
    }

    func testOnlyWeakeningAProtectionRequiresWaiting() {
        XCTAssertTrue(Protection.isWeakened(from: true, to: false))
        XCTAssertFalse(Protection.isWeakened(from: false, to: true))

        XCTAssertTrue(Protection.isWeakened(from: 20, to: 0), "retirer la limite")
        XCTAssertTrue(Protection.isWeakened(from: 20, to: 30), "augmenter la limite")
        XCTAssertFalse(Protection.isWeakened(from: 20, to: 10), "baisser la limite")
        XCTAssertFalse(Protection.isWeakened(from: 0, to: 120), "ajouter une limite")
        XCTAssertFalse(Protection.isWeakened(from: 20, to: 20), "ne rien changer")
        XCTAssertFalse(Protection.isWeakened(from: 0, to: 0), "ne rien changer")
    }
}
