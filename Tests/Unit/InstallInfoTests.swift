import XCTest
@testable import NoScroll

final class InstallInfoTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "noscroll.tests.install"
    private let installed = Date(timeIntervalSince1970: 1_800_014_400)
    private let day: TimeInterval = 86_400

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    /// Imite une signature : du binaire, le texte XML, puis encore du binaire.
    private func profile(expiring date: String) -> Data {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict><key>AppIDName</key><string>NoScroll</string>
        <key>ExpirationDate</key><date>\(date)</date></dict></plist>
        """
        return Data([0x30, 0x82, 0xFF, 0x00, 0x80]) + Data(xml.utf8) + Data([0xA0, 0x82, 0x00, 0xFE])
    }

    func testDateComesFromTheSignature() {
        InstallInfo.recordLaunch(build: "1", at: installed, in: defaults)
        let date = InstallInfo.expirationDate(profile: profile(expiring: "2027-02-03T04:05:06Z"), in: defaults)
        XCTAssertEqual(date, ISO8601DateFormatter().date(from: "2027-02-03T04:05:06Z"))
    }

    func testWithoutReadableSignatureItIsSevenDaysAfterFirstLaunch() {
        InstallInfo.recordLaunch(build: "1", at: installed, in: defaults)
        XCTAssertEqual(InstallInfo.expirationDate(profile: nil, in: defaults), installed + 7 * day)
        XCTAssertEqual(InstallInfo.expirationDate(profile: Data("abîmé <?xml".utf8), in: defaults), installed + 7 * day)
    }

    func testOnlyANewBuildResetsTheInstallDate() {
        InstallInfo.recordLaunch(build: "1", at: installed, in: defaults)
        InstallInfo.recordLaunch(build: "1", at: installed + 3 * day, in: defaults)
        XCTAssertEqual(InstallInfo.expirationDate(profile: nil, in: defaults), installed + 7 * day)
        InstallInfo.recordLaunch(build: "2", at: installed + 5 * day, in: defaults)
        XCTAssertEqual(InstallInfo.expirationDate(profile: nil, in: defaults), installed + 12 * day)
    }

    func testReminderIsTheDayBeforeAtSixPM() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Paris"))
        func date(_ text: String) throws -> Date { try XCTUnwrap(ISO8601DateFormatter().date(from: text)) }

        let expiration = try date("2027-01-20T09:30:00+01:00")
        let expected = try date("2027-01-19T18:00:00+01:00")
        XCTAssertEqual(InstallInfo.reminderDate(expiration: expiration, now: installed, calendar: calendar), expected)
        XCTAssertNil(InstallInfo.reminderDate(expiration: expiration, now: expected, calendar: calendar), "trop tard")
        XCTAssertNil(InstallInfo.reminderDate(expiration: expiration, now: expiration + day, calendar: calendar), "déjà expirée")
    }
}
