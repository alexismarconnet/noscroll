import XCTest
@testable import NoScroll

final class PauseGateTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// Instagram déjà ouvert, pause terminée.
    private func openedGate() -> PauseGate {
        var gate = PauseGate()
        gate.open(.instagram, enabled: true)
        gate.pauseEnded()
        return gate
    }

    func testFirstOpeningPauses() {
        var gate = PauseGate()
        gate.open(.instagram, enabled: true)
        XCTAssertEqual(gate.pausing, .instagram)
        gate.pauseEnded()
        XCTAssertNil(gate.pausing)
    }

    func testComingBackToASiteDoesNotPauseAgain() {
        var gate = openedGate()
        gate.close()
        gate.open(.instagram, enabled: true)
        XCTAssertNil(gate.pausing)
    }

    func testEachPlatformHasItsOwnPause() {
        var gate = openedGate()
        gate.open(.youtube, enabled: true)
        XCTAssertEqual(gate.pausing, .youtube)
    }

    /// Revenir à l'accueil pendant la pause ne permet pas de l'éviter.
    func testLeavingDuringThePauseDoesNotSkipIt() {
        var gate = PauseGate()
        gate.open(.instagram, enabled: true)
        gate.close()
        XCTAssertNil(gate.pausing)
        gate.open(.instagram, enabled: true)
        XCTAssertEqual(gate.pausing, .instagram)
    }

    func testPausesAgainAfterReallyLeavingTheApp() {
        var gate = openedGate()
        gate.appLeft(at: start)
        gate.appReturned(at: start.addingTimeInterval(60), showing: .instagram, enabled: true)
        XCTAssertEqual(gate.pausing, .instagram)
    }

    /// Le temps de copier un code reçu par SMS.
    func testShortAbsenceDoesNotPause() {
        var gate = openedGate()
        gate.appLeft(at: start)
        gate.appReturned(at: start.addingTimeInterval(59), showing: .instagram, enabled: true)
        XCTAssertNil(gate.pausing)
    }

    func testReturningOnSettingsPausesOnlyWhenOpeningAPlatform() {
        var gate = openedGate()
        gate.close()
        gate.appLeft(at: start)
        gate.appReturned(at: start.addingTimeInterval(3600), showing: nil, enabled: true)
        XCTAssertNil(gate.pausing)
        gate.open(.instagram, enabled: true)
        XCTAssertEqual(gate.pausing, .instagram)
    }

    /// iOS signale « actif » sans que l'appli ait été quittée (centre de contrôle, notification).
    func testBecomingActiveWithoutHavingLeftDoesNothing() {
        var gate = openedGate()
        gate.appReturned(at: start, showing: .instagram, enabled: true)
        XCTAssertNil(gate.pausing)
    }

    func testDisabledPauseNeverShows() {
        var gate = PauseGate()
        gate.open(.instagram, enabled: false)
        XCTAssertNil(gate.pausing)
        gate.appLeft(at: start)
        gate.appReturned(at: start.addingTimeInterval(3600), showing: .instagram, enabled: false)
        XCTAssertNil(gate.pausing)
    }
}
