import XCTest

/// L'appli complète, utilisée comme avec le doigt.
final class AppUITests: XCTestCase {
    private var app: XCUIApplication!
    private var pause: XCUIElement { app.staticTexts["Respire un instant"] }
    private var reload: XCUIElement { app.buttons["Recharger"].firstMatch }

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// Repart d'une appli neuve avec ces réglages, ou garde les données du lancement précédent.
    private func launch(_ settings: [String: Any] = [:], keepingData: Bool = false) throws {
        app.launchEnvironment = [:]
        if !keepingData {
            let all = settings.merging(["reminder": false]) { value, _ in value }   // pas de demande d'iOS à l'écran
            let json = try JSONSerialization.data(withJSONObject: all)
            app.launchEnvironment["NOSCROLL_TEST_SETTINGS"] = String(decoding: json, as: UTF8.self)
        }
        app.launch()
    }

    private func openTab(_ name: String) {
        app.tabBars.buttons[name].tap()
    }

    private func waitUntil(_ timeout: TimeInterval, _ message: String, _ condition: @escaping () -> Bool) {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: timeout), .completed, message)
    }

    private func toggle(_ name: String) -> XCUIElement {
        let element = app.switches[name].firstMatch
        for _ in 0..<8 where !(element.exists && element.isHittable) { app.swipeUp() }
        XCTAssertTrue(element.exists, "interrupteur introuvable : \(name)")
        return element
    }

    private func flip(_ element: XCUIElement) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
    }

    private func isOn(_ element: XCUIElement) -> Bool { element.value as? String == "1" }

    // MARK: Pause

    func testPauseShowsOncePerPlatform() throws {
        try launch()
        XCTAssertTrue(pause.waitForExistence(timeout: 10), "pause à l'ouverture de l'appli")
        waitUntil(10, "la pause se termine seule") { !self.pause.exists }
        XCTAssertTrue(reload.isHittable, "Instagram est utilisable")

        openTab("YouTube")
        XCTAssertTrue(pause.waitForExistence(timeout: 3), "première ouverture de YouTube")
        waitUntil(10, "la pause se termine seule") { !self.pause.exists }

        openTab("Réglages")
        openTab("Instagram")
        XCTAssertFalse(pause.waitForExistence(timeout: 2), "Instagram a déjà eu sa pause")
    }

    /// Défaut n° 1 de l'audit : la pause n'apparaissait pas en rouvrant l'appli.
    func testPauseReturnsAfterReallyLeavingTheApp() throws {
        try launch()
        XCTAssertTrue(pause.waitForExistence(timeout: 10))
        waitUntil(10, "la pause se termine seule") { !self.pause.exists }

        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 5)
        app.activate()
        XCTAssertFalse(pause.waitForExistence(timeout: 3), "courte absence : pas de pause")

        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 65)
        app.activate()
        XCTAssertTrue(pause.waitForExistence(timeout: 5), "vraie absence : la pause revient")
    }

    // MARK: Onglets

    func testSnapTabIsHiddenUntilEnabled() throws {
        try launch(["pause": false])
        XCTAssertTrue(app.tabBars.buttons["Instagram"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.tabBars.buttons["YouTube"].exists)
        XCTAssertFalse(app.tabBars.buttons["Snap"].exists)

        openTab("Réglages")
        flip(toggle("Afficher l'onglet Snap"))
        XCTAssertTrue(app.tabBars.buttons["Snap"].waitForExistence(timeout: 3))
        openTab("Snap")
        XCTAssertTrue(reload.waitForExistence(timeout: 5))
    }

    func testDoubleTapOnTheTabReturnsHome() throws {
        try launch(["pause": false])
        XCTAssertTrue(reload.waitForExistence(timeout: 10))
        let spinner = app.activityIndicators.firstMatch
        let loaded = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in !spinner.exists }, object: nil)
        try XCTSkipUnless(XCTWaiter().wait(for: [loaded], timeout: 60) == .completed, "la page ne finit pas de charger")

        let tab = app.tabBars.buttons["Instagram"]
        tab.tap()
        XCTAssertFalse(spinner.waitForExistence(timeout: 2), "une seule touche ne fait rien")
        tab.doubleTap()
        XCTAssertTrue(spinner.waitForExistence(timeout: 5), "deux touches rechargent l'accueil")
    }

    // MARK: Protections

    func testTurningAFilterOffRequiresWaiting() throws {
        try launch(["pause": false])
        openTab("Réglages")
        let reels = toggle("Bloquer les Reels")
        XCTAssertTrue(isOn(reels), "activé par défaut")

        flip(reels)
        let confirm = app.buttons["Confirmer"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 3))
        XCTAssertFalse(confirm.isEnabled)
        app.buttons["Garder la protection"].tap()
        waitUntil(5, "l'écran d'attente se ferme") { !confirm.exists }
        XCTAssertTrue(isOn(reels), "renoncer laisse le filtre activé")

        flip(reels)
        XCTAssertTrue(confirm.waitForExistence(timeout: 3))
        Thread.sleep(forTimeInterval: 20)
        XCTAssertFalse(confirm.isEnabled, "toujours bloqué après 20 s")
        waitUntil(20, "débloqué après 30 s") { confirm.isEnabled }
        confirm.tap()
        waitUntil(5, "le filtre est coupé") { !self.isOn(reels) }

        // Réglage conservé après fermeture de l'appli.
        app.terminate()
        try launch(keepingData: true)
        openTab("Réglages")
        XCTAssertFalse(isOn(toggle("Bloquer les Reels")))

        flip(toggle("Bloquer les Reels"))
        waitUntil(3, "réactiver est immédiat") { self.isOn(self.toggle("Bloquer les Reels")) }
        XCTAssertFalse(confirm.exists)
    }

    func testLeavingTheAppCancelsTheWait() throws {
        try launch(["pause": false])
        openTab("Réglages")
        flip(toggle("Bloquer les Reels"))
        let confirm = app.buttons["Confirmer"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 3))
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 2)
        app.activate()
        waitUntil(5, "l'attente est annulée") { !confirm.exists }
        XCTAssertTrue(isOn(toggle("Bloquer les Reels")))
    }

    func testRaisingTheLimitRequiresWaiting() throws {
        try launch(["pause": false])
        openTab("Réglages")
        choose("20 min")
        let confirm = app.buttons["Confirmer"]
        XCTAssertFalse(confirm.waitForExistence(timeout: 2), "ajouter une limite est immédiat")
        choose("60 min")
        XCTAssertTrue(confirm.waitForExistence(timeout: 3), "l'augmenter demande d'attendre")
        XCTAssertFalse(confirm.isEnabled)
        app.buttons["Garder la protection"].tap()
        waitUntil(5, "l'écran d'attente se ferme") { !confirm.exists }
        choose("10 min")
        XCTAssertFalse(confirm.waitForExistence(timeout: 2), "la baisser est immédiat")
    }

    private func choose(_ limit: String) {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Limite par jour'")).firstMatch.tap()
        let option = app.buttons[limit].firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 3), "choix introuvable : \(limit)")
        option.tap()
    }

    // MARK: Limite de temps

    func testLimitReplacesThePageAndBonusWorksOnce() throws {
        try launch(["pause": false, "limit.instagram": 1])
        XCTAssertTrue(reload.waitForExistence(timeout: 10))
        let title = app.staticTexts["Limite atteinte"]
        XCTAssertTrue(title.waitForExistence(timeout: 100), "limite d'une minute")
        XCTAssertFalse(reload.exists, "la page n'est plus accessible")

        openTab("YouTube")
        XCTAssertTrue(reload.waitForExistence(timeout: 5), "YouTube n'est pas concerné")

        openTab("Instagram")
        app.buttons["Encore 5 min"].tap()
        XCTAssertTrue(reload.waitForExistence(timeout: 5), "le bonus rouvre la page")
        XCTAssertFalse(title.exists)
    }
}
