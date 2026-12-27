import XCTest

/// L'appli complète, utilisée comme avec le doigt.
final class AppUITests: XCTestCase {
    /// L'iPhone simulé de GitHub met parfois plus de 20 s à afficher sa première page.
    private static let pageDelay: TimeInterval = 60

    private var app: XCUIApplication!
    private var pause: XCUIElement { app.staticTexts["Respire un instant"] }
    private var confirm: XCUIElement { app.buttons["Confirmer"] }
    private var blocked: XCUIElement { app.staticTexts["Reels bloqués 🙂"].firstMatch }

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// Repart d'une appli neuve avec ces réglages, ou garde les données du lancement précédent.
    /// Les sites sont remplacés par une page factice (TestMode.swift).
    private func launch(_ settings: [String: Any] = [:], keepingData: Bool = false, pages: String = "1") throws {
        app.launchEnvironment = ["NOSCROLL_TEST_PAGES": pages]
        if !keepingData {
            let all = settings.merging(["reminder": false]) { value, _ in value }   // pas de demande d'iOS à l'écran
            let json = try JSONSerialization.data(withJSONObject: all)
            app.launchEnvironment["NOSCROLL_TEST_SETTINGS"] = String(decoding: json, as: UTF8.self)
        }
        app.launch()
        XCTAssertTrue(card("instagram").waitForExistence(timeout: 30), "l'accueil s'affiche au lancement")
    }

    // MARK: Raccourcis

    /// Carte d'un site sur l'accueil.
    private func card(_ id: String) -> XCUIElement { app.buttons["carte-\(id)"] }

    /// Bouton rond posé sur le site.
    private func exitButton(_ title: String) -> XCUIElement { app.buttons["Quitter \(title)"] }

    /// Titre de la page factice : « Accueil 1 » au premier chargement, « Accueil 2 » au suivant...
    private func page(_ number: Int) -> XCUIElement { app.webViews.staticTexts["Accueil \(number)"] }

    private func open(_ id: String) {
        XCTAssertTrue(card(id).waitForExistence(timeout: 10), "carte introuvable : \(id)")
        card(id).tap()
    }

    private func leave(_ title: String) {
        XCTAssertTrue(exitButton(title).waitForExistence(timeout: 10))
        exitButton(title).tap()
        XCTAssertTrue(card("instagram").waitForExistence(timeout: 10), "retour à l'accueil")
    }

    private func openSettings() {
        app.buttons["Réglages"].tap()
        XCTAssertTrue(app.buttons["Terminé"].waitForExistence(timeout: 10))
    }

    private func closeSettings() {
        app.buttons["Terminé"].tap()
        XCTAssertTrue(card("instagram").waitForExistence(timeout: 10))
    }

    /// `condition` doit rester simple : une recherche qui attend elle-même échouerait à la fin du délai.
    private func waitUntil(_ timeout: TimeInterval, _ message: String, _ condition: @escaping () -> Bool) {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: timeout), .completed, message)
    }

    private func toggle(_ name: String) -> XCUIElement {
        let element = app.switches[name].firstMatch
        var swipes = 0
        while !(element.exists && element.isHittable), swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(element.exists, "interrupteur introuvable : \(name)")
        return element
    }

    private func flip(_ element: XCUIElement) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
    }

    private func isOn(_ element: XCUIElement) -> Bool { element.value as? String == "1" }

    // MARK: Accueil et plein écran

    func testSitesFillTheScreenAndCannotBeSwitchedDirectly() throws {
        try launch(["pause": false])
        XCTAssertTrue(card("youtube").exists)
        open("instagram")
        XCTAssertTrue(page(1).waitForExistence(timeout: Self.pageDelay))

        XCTAssertEqual(app.tabBars.count, 0, "plus d'onglets")
        XCTAssertFalse(app.buttons["Recharger"].exists, "plus de barre de navigateur")
        let web = app.webViews.firstMatch.frame
        let window = app.windows.firstMatch.frame
        XCTAssertEqual(web.width, window.width, accuracy: 1)
        XCTAssertGreaterThan(web.height, window.height * 0.85, "le site occupe tout l'écran")

        XCTAssertFalse(card("youtube").exists, "pas de passage direct vers YouTube")
        leave("Instagram")
        XCTAssertFalse(exitButton("Instagram").exists)
        open("youtube")
        XCTAssertTrue(page(2).waitForExistence(timeout: Self.pageDelay))
    }

    func testSitesAreFoundAsTheyWereLeft() throws {
        try launch(["pause": false])
        open("instagram")
        XCTAssertTrue(page(1).waitForExistence(timeout: Self.pageDelay))
        leave("Instagram")
        open("youtube")
        XCTAssertTrue(page(2).waitForExistence(timeout: Self.pageDelay), "YouTube se charge à sa première ouverture")
        leave("YouTube")
        open("instagram")
        XCTAssertTrue(page(1).waitForExistence(timeout: 10), "la page d'Instagram est restée")
        XCTAssertFalse(page(3).waitForExistence(timeout: 2), "rien ne s'est rechargé")
    }

    func testSlowLoadingOffersToRetry() throws {
        try launch(["pause": false], pages: "lent")
        open("instagram")
        let retry = app.buttons["Réessayer"]
        XCTAssertFalse(retry.waitForExistence(timeout: 3), "pas tout de suite")
        XCTAssertTrue(retry.waitForExistence(timeout: 30), "au bout de 10 s sans réponse")
        retry.tap()
        XCTAssertTrue(page(2).waitForExistence(timeout: Self.pageDelay))
        waitUntil(15, "l'écran de chargement s'efface") { !retry.exists }
        XCTAssertTrue(app.webViews.buttons["Ouvrir la page des Reels"].isHittable, "la page est utilisable")
    }

    func testExitButtonCanBeMovedAndStaysThere() throws {
        try launch(["pause": false])
        open("instagram")
        let button = exitButton("Instagram")
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        let middle = app.windows.firstMatch.frame.midX
        XCTAssertGreaterThan(button.frame.midX, middle, "à droite au départ")

        button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.3)))
        waitUntil(5, "le bouton passe à gauche") { button.frame.midX < middle }
        XCTAssertTrue(button.exists, "le déplacer ne quitte pas le site")
        let height = button.frame.midY

        app.terminate()
        try launch(keepingData: true)
        open("instagram")
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        XCTAssertLessThan(button.frame.midX, middle, "sa place est gardée")
        XCTAssertEqual(button.frame.midY, height, accuracy: 12)
        leave("Instagram")
    }

    func testSnapchatIsHiddenUntilEnabled() throws {
        try launch(["pause": false])
        XCTAssertFalse(card("snapchat").exists)
        openSettings()
        flip(toggle("Afficher Snapchat à l'accueil"))
        closeSettings()
        open("snapchat")
        XCTAssertTrue(page(1).waitForExistence(timeout: Self.pageDelay))
        leave("Snap")
    }

    // MARK: Pause

    func testPauseShowsOncePerSite() throws {
        try launch()
        XCTAssertFalse(pause.exists, "pas de pause sur l'accueil")
        open("instagram")
        XCTAssertTrue(pause.waitForExistence(timeout: 5), "première ouverture d'Instagram")
        waitUntil(12, "la pause se termine seule") { !self.pause.exists }
        XCTAssertTrue(page(1).waitForExistence(timeout: 10), "Instagram est utilisable")
        leave("Instagram")

        open("youtube")
        XCTAssertTrue(pause.waitForExistence(timeout: 5), "première ouverture de YouTube")
        leave("YouTube")
        open("youtube")
        XCTAssertTrue(pause.waitForExistence(timeout: 5), "partir pendant la pause ne permet pas de l'éviter")
        waitUntil(12, "la pause se termine seule") { !self.pause.exists }
        leave("YouTube")

        open("instagram")
        XCTAssertFalse(pause.waitForExistence(timeout: 2), "Instagram a déjà eu sa pause")
    }

    func testPauseReturnsAfterReallyLeavingTheApp() throws {
        try launch()
        open("instagram")
        XCTAssertTrue(pause.waitForExistence(timeout: 5))
        waitUntil(12, "la pause se termine seule") { !self.pause.exists }

        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 5)
        app.activate()
        XCTAssertFalse(pause.waitForExistence(timeout: 3), "courte absence : pas de pause")

        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 65)
        app.activate()
        XCTAssertTrue(pause.waitForExistence(timeout: 5), "vraie absence : la pause revient")
    }

    // MARK: Blocage

    func testReelsAreHiddenAndBlocked() throws {
        try launch(["pause": false])
        open("instagram")
        XCTAssertTrue(page(1).waitForExistence(timeout: Self.pageDelay))
        XCTAssertFalse(app.webViews.links["Lien Reels"].exists, "les liens vers les Reels sont masqués")

        // Une page entière (bloquée par le Swift), puis un Reel ouvert par le site lui-même (bloqué par le JS).
        for name in ["Ouvrir la page des Reels", "Ouvrir un Reel sans changer de page"] {
            app.webViews.buttons[name].tap()
            XCTAssertTrue(blocked.waitForExistence(timeout: 10), name)
            app.buttons["Retour"].firstMatch.tap()
            waitUntil(10, "« Retour » ferme l'écran de blocage : \(name)") { !self.blocked.exists }
            XCTAssertTrue(page(1).exists, "la page d'avant est toujours là : \(name)")
        }
    }

    func testTurningTheFilterOffShowsReelsAgain() throws {
        try launch(["pause": false, "filter.igReels": false])
        open("instagram")
        XCTAssertTrue(page(1).waitForExistence(timeout: Self.pageDelay))
        XCTAssertTrue(app.webViews.links["Lien Reels"].waitForExistence(timeout: 5))
        app.webViews.buttons["Ouvrir un Reel sans changer de page"].tap()
        XCTAssertFalse(blocked.waitForExistence(timeout: 3))
    }

    // MARK: Protections

    func testTurningAFilterOffRequiresWaiting() throws {
        try launch(["pause": false])
        openSettings()
        let reels = toggle("Bloquer les Reels")
        XCTAssertTrue(isOn(reels), "activé par défaut")

        flip(reels)
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCTAssertFalse(confirm.isEnabled)
        app.buttons["Garder la protection"].tap()
        waitUntil(5, "l'écran d'attente se ferme") { !self.confirm.exists }
        XCTAssertTrue(isOn(reels), "renoncer laisse le filtre activé")

        flip(reels)
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 20)
        XCTAssertFalse(confirm.isEnabled, "toujours bloqué après 20 s")
        waitUntil(20, "débloqué après 30 s") { self.confirm.isEnabled }
        confirm.tap()
        waitUntil(5, "le filtre est coupé") { !self.isOn(reels) }

        // Réglage conservé après fermeture de l'appli.
        app.terminate()
        try launch(keepingData: true)
        openSettings()
        let reelsAgain = toggle("Bloquer les Reels")
        XCTAssertFalse(isOn(reelsAgain))
        flip(reelsAgain)
        waitUntil(5, "réactiver est immédiat") { self.isOn(reelsAgain) }
        XCTAssertFalse(confirm.exists)
    }

    func testLeavingTheAppCancelsTheWait() throws {
        try launch(["pause": false])
        openSettings()
        flip(toggle("Bloquer les Reels"))
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 2)
        app.activate()
        waitUntil(5, "l'attente est annulée") { !self.confirm.exists }
        XCTAssertTrue(isOn(toggle("Bloquer les Reels")))
    }

    func testRaisingTheLimitRequiresWaiting() throws {
        try launch(["pause": false])
        openSettings()
        choose("20 min")
        XCTAssertFalse(confirm.waitForExistence(timeout: 2), "ajouter une limite est immédiat")
        choose("60 min")
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "l'augmenter demande d'attendre")
        XCTAssertFalse(confirm.isEnabled)
        app.buttons["Garder la protection"].tap()
        waitUntil(5, "l'écran d'attente se ferme") { !self.confirm.exists }
        choose("10 min")
        XCTAssertFalse(confirm.waitForExistence(timeout: 2), "la baisser est immédiat")
        closeSettings()
        XCTAssertTrue(card("instagram").label.contains("0 min sur 10"), "la limite est rappelée à l'accueil : \(card("instagram").label)")
    }

    private func choose(_ limit: String) {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Limite par jour'")).firstMatch.tap()
        let option = app.buttons[limit].firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 5), "choix introuvable : \(limit)")
        option.tap()
    }

    // MARK: Limite de temps

    func testLimitReplacesThePageAndBonusWorksOnce() throws {
        try launch(["pause": false, "limit.instagram": 1])
        open("instagram")
        XCTAssertTrue(page(1).waitForExistence(timeout: Self.pageDelay))
        let title = app.staticTexts["Limite atteinte"]
        XCTAssertTrue(title.waitForExistence(timeout: 100), "limite d'une minute")
        XCTAssertFalse(page(1).exists, "la page n'est plus accessible")

        Thread.sleep(forTimeInterval: 1)   // un humain ne touche pas l'écran à l'instant où il change
        app.buttons["Revenir à l'accueil"].tap()
        open("youtube")
        XCTAssertTrue(page(2).waitForExistence(timeout: Self.pageDelay), "YouTube n'est pas concerné")
        leave("YouTube")

        open("instagram")
        XCTAssertTrue(app.buttons["Encore 5 min"].waitForExistence(timeout: 10))
        app.buttons["Encore 5 min"].tap()
        XCTAssertTrue(page(1).waitForExistence(timeout: 10), "le bonus rouvre la page, où on l'avait laissée")
        XCTAssertFalse(title.exists)
    }
}
