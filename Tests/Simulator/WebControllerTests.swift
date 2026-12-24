import Combine
import WebKit
import XCTest
@testable import NoScroll

/// Le vrai code de l'appli dans la vraie WKWebView, avec des pages factices.
@MainActor
final class WebControllerTests: WebTestCase {
    private let home = "https://www.instagram.com/"
    private let feed = """
        <a id="reels" href="/reels/">Reels</a><a id="profile" href="/marie/">marie</a>
        <article id="photo"><a href="/p/A/">photo</a></article>
        <article id="reel"><a href="/paul/reel/B/">vidéo</a></article>
        <a id="outside" href="https://exemple.fr/article">article</a>
        """

    func testFiltersAreInjected() async throws {
        let controller = try makeController(.instagram)
        try await show(feed, at: home, in: controller)
        let hidden = await visible("#reels, #reel", in: controller)
        let shown = await visible("#profile, #photo", in: controller)
        XCTAssertEqual(hidden, 0)
        XCTAssertEqual(shown, 2)
    }

    /// Instagram et YouTube interdisent les styles ajoutés : les nôtres doivent passer quand même.
    func testStylesWorkOnLockedDownSites() async throws {
        let controller = try makeController(.instagram)
        try await show(feed, at: home, csp: "style-src 'none'; require-trusted-types-for 'script'", in: controller)
        let hidden = await visible("#reels, #reel", in: controller)
        XCTAssertEqual(hidden, 0)
        await js("history.pushState({}, '', '/reels/'); 1", in: controller)
        let blocked = await eventually { await self.visible("#noscroll-screen", in: controller) == 1 }
        XCTAssertTrue(blocked)
    }

    func testReelOpenedByTheSiteItselfIsBlocked() async throws {
        let controller = try makeController(.instagram)
        try await show(feed, at: home, in: controller)
        await js("history.pushState({}, '', '/reel/B/'); 1", in: controller)
        let blocked = await eventually { await self.visible("#noscroll-screen", in: controller) == 1 }
        XCTAssertTrue(blocked)
        controller.goBack()
        let back = await eventually { await self.visible("#noscroll-screen", in: controller) == 0 }
        XCTAssertTrue(back)
        XCTAssertEqual(controller.webView.url?.absoluteString, home)
    }

    /// Défaut n° 3 de l'audit : l'écran de blocage restait affiché après la flèche « précédent ».
    func testBackArrowClosesTheBlockScreen() async throws {
        let controller = try makeController(.instagram)
        try await show(feed, at: home, in: controller)
        await js("location.href = '/reels/'; 1", in: controller)
        let blocked = await eventually { controller.blockedTitle != nil }
        XCTAssertTrue(blocked)
        XCTAssertEqual(controller.blockedTitle, "Reels bloqués 🙂")

        controller.goBack()
        XCTAssertNil(controller.blockedTitle)
        XCTAssertEqual(controller.webView.url?.absoluteString, home)
        let shown = await visible("#photo", in: controller)
        XCTAssertEqual(shown, 1, "la page d'avant est toujours là")
    }

    func testOpeningAnotherPageClosesTheBlockScreen() async throws {
        let controller = try makeController(.instagram)
        try await show(feed, at: home, in: controller)
        await js("location.href = '/reels/'; 1", in: controller)
        let blocked = await eventually { controller.blockedTitle != nil }
        XCTAssertTrue(blocked)
        try await show(feed, at: home + "marie/", in: controller)
        XCTAssertNil(controller.blockedTitle)
    }

    func testBackArrowGoesToThePreviousPage() async throws {
        let controller = try makeController(.instagram)
        try await show(feed, at: home, in: controller)
        await js("history.pushState({}, '', '/marie/'); 1", in: controller)
        let ready = await eventually { controller.canGoBack }
        XCTAssertTrue(ready)
        controller.goBack()
        let back = await eventually { controller.webView.url?.absoluteString == self.home }
        XCTAssertTrue(back)
        let forward = await eventually { controller.canGoForward }
        XCTAssertTrue(forward)
    }

    /// Le site a changé d'adresse sans prévenir les filtres, puis une page entière a été bloquée :
    /// fermer l'écran ne doit pas révéler la page interdite restée dessous.
    func testClosingTheBlockScreenNeverRevealsAForbiddenPage() async throws {
        let controller = try makeController(.instagram)
        let hidden = "<script>window.savedPush = history.pushState.bind(history);</script>"
        try await show(hidden + feed, at: home, in: controller)
        await js("savedPush({}, '', '/reels/'); location.href = '/reel/B/'; 1", in: controller)
        let blocked = await eventually { controller.blockedTitle != nil }
        XCTAssertTrue(blocked)
        XCTAssertEqual(controller.webView.url?.path, "/reels")
        controller.goBack()
        XCTAssertNil(controller.blockedTitle)
        XCTAssertEqual(controller.webView.url?.absoluteString, home)
    }

    func testBlockedVeryFirstPageLeadsHome() async throws {
        let controller = try makeController(.instagram)
        controller.webView.load(URLRequest(url: try XCTUnwrap(URL(string: home + "reels/"))))
        let blocked = await eventually { controller.blockedTitle != nil }
        XCTAssertTrue(blocked)
        controller.dismissBlock()
        XCTAssertNil(controller.blockedTitle)
        let atHome = await eventually { controller.webView.url?.host == "www.instagram.com" && controller.webView.url?.path != "/reels" }
        XCTAssertTrue(atHome)
    }

    func testShortOpensAsAnOrdinaryVideo() async throws {
        let controller = try makeController(.youtube)
        try await show("<p>accueil</p>", at: "https://m.youtube.com/", in: controller)
        // Seule la demande compte ici : la réponse de YouTube est vérifiée dans LiveSitesTests.
        var asked: [String] = []
        let watcher = controller.webView.publisher(for: \.url).sink { asked.append($0?.absoluteString ?? "") }
        defer { watcher.cancel() }
        await js("location.href = '/shorts/dQw4w9WgXcQ'; 1", in: controller)
        let redirected = await eventually { asked.contains("https://m.youtube.com/watch?v=dQw4w9WgXcQ") }
        XCTAssertTrue(redirected, "adresses demandées : \(asked)")
        XCTAssertFalse(asked.contains { $0.contains("/shorts/") }, "le Short n'est jamais ouvert")
    }

    func testOtherSitesOpenOutside() async throws {
        let controller = try makeController(.instagram)
        try await show(feed, at: home, in: controller)
        await js("document.getElementById('outside').click(); 1", in: controller)
        let left = await eventually { !self.opened.isEmpty }
        XCTAssertTrue(left)
        XCTAssertEqual(opened.map(\.absoluteString), ["https://exemple.fr/article"])
        XCTAssertEqual(controller.webView.url?.absoluteString, home)
    }

    func testOfficialAppIsNeverOpened() async throws {
        let controller = try makeController(.instagram)
        try await show(feed, at: home, in: controller)
        await js("location.href = 'instagram://user?username=marie'; 1", in: controller)
        await wait(seconds: 1)
        XCTAssertTrue(opened.isEmpty)
        XCTAssertNil(controller.errorMessage)
        XCTAssertEqual(controller.webView.url?.absoluteString, home)
    }

    func testNewWindowsStayInTheSamePageAndAreFilteredToo() async throws {
        let controller = try makeController(.instagram)
        try await show(feed, at: home, in: controller)
        await js("window.open('/reels/'); 1", in: controller)
        let blocked = await eventually { controller.blockedTitle != nil }
        XCTAssertTrue(blocked)
        XCTAssertEqual(controller.webView.url?.absoluteString, home)
    }

    /// Défaut n° 7 de l'audit : chaque interrupteur rechargeait la page aussitôt.
    func testSettingsApplyOnReturnToTheTab() async throws {
        let controller = try makeController(.instagram)
        controller.loadHomeIfNeeded()   // comme dans l'appli
        try await show(feed, at: home, in: controller)
        var loads = 0
        let watcher = controller.webView.publisher(for: \.isLoading).dropFirst().filter { $0 }.sink { _ in loads += 1 }
        defer { watcher.cancel() }

        controller.isActive = false   // onglet Réglages ouvert
        defaults.set(true, forKey: SettingKey.filter("igExplore"))
        controller.settingsChanged()
        defaults.set(false, forKey: SettingKey.filter("igReels"))
        controller.settingsChanged()
        await wait(seconds: 0.5)
        XCTAssertEqual(loads, 0, "rien ne se recharge pendant les réglages")

        controller.isActive = true
        let reloaded = await eventually(timeout: 3) { loads > 0 }
        XCTAssertTrue(reloaded, "un rechargement, au retour")
        controller.webView.stopLoading()

        try await show(feed, at: home, in: controller)
        let shown = await visible("#reels, #reel", in: controller)
        XCTAssertEqual(shown, 2, "le filtre Reels est bien coupé")
    }

    func testUnchangedSettingsDoNotReload() async throws {
        let controller = try makeController(.instagram)
        controller.loadHomeIfNeeded()
        try await show(feed, at: home, in: controller)
        controller.isActive = false
        controller.isActive = true
        await wait(seconds: 0.5)
        XCTAssertFalse(controller.webView.isLoading)
        let samePage = await js("Boolean(document.getElementById('photo'))", in: controller) as? Bool
        XCTAssertEqual(samePage, true, "la même page est toujours là")
    }

    func testEachTabKeepsItsOwnPage() {
        let store = WebViewStore()
        let instagram = store.controller(for: .instagram)
        let youtube = store.controller(for: .youtube)
        XCTAssertTrue(store.controller(for: .instagram) === instagram)
        XCTAssertFalse(instagram === youtube)

        store.setActive(.instagram)
        XCTAssertTrue(instagram.isActive && !youtube.isActive)
        store.setActive(.youtube)
        XCTAssertTrue(!instagram.isActive && youtube.isActive)
        store.setActive(nil)
        XCTAssertTrue(!instagram.isActive && !youtube.isActive)
    }

    /// Sous 768 points de large, Snapchat cache sa connexion et propose de télécharger son appli.
    func testOnlySnapchatSeesAWideScreen() async throws {
        for platform in Platform.allCases {
            let controller = try makeController(platform)
            try await show("<p>x</p>", at: platform.site.home.absoluteString, in: controller)
            let expected = platform == .snapchat ? 768...1100 : 300...500
            var width = 0
            let ok = await eventually {
                width = await self.js("innerWidth", in: controller) as? Int ?? 0
                return expected.contains(width)
            }
            XCTAssertTrue(ok, "\(platform.title) : \(width) points de large")
        }
    }

    func testSitesSeeTheRightBrowser() async throws {
        for platform in Platform.allCases {
            let controller = try makeController(platform)
            try await show("<p>x</p>", at: platform.site.home.absoluteString, in: controller)
            let agent = await js("navigator.userAgent", in: controller) as? String
            XCTAssertEqual(agent, platform.userAgent)
        }
    }

    /// Les cookies doivent être gardés sur l'iPhone, sinon il faudrait se reconnecter à chaque ouverture.
    func testLoginsAreKept() throws {
        let controller = try makeController(.instagram)
        XCTAssertTrue(controller.webView.configuration.websiteDataStore.isPersistent)
    }
}
