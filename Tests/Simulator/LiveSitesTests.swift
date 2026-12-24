import WebKit
import XCTest
@testable import NoScroll

/// Les vrais sites dans la vraie WKWebView. Lancés à part (.github/workflows/sites.yml), car ils
/// dépendent d'Internet. Si un site ne montre rien à vérifier, le test est « ignoré », pas réussi.
@MainActor
final class LiveSitesTests: WebTestCase {
    private let shortLinks = "a[href*=\"/shorts/\"]"

    private func open(_ address: String, in controller: WebController) async throws {
        controller.webView.load(URLRequest(url: try XCTUnwrap(URL(string: address))))
        await wait(seconds: 1)
        _ = await eventually(timeout: 30) { !controller.webView.isLoading }
        await wait(seconds: 3)
    }

    private func openYouTubeSearch() async throws -> WebController {
        // Équivaut à toucher « Tout refuser » sur l'écran des cookies.
        if let cookie = HTTPCookie(properties: [.name: "SOCS", .value: "CAI", .domain: ".youtube.com", .path: "/"]) {
            await WKWebsiteDataStore.default().httpCookieStore.setCookie(cookie)
        }
        let controller = try makeController(.youtube)
        try await open("https://m.youtube.com/results?search_query=chat+drole+shorts", in: controller)
        let found = await eventually(timeout: 20) { await self.total(self.shortLinks, in: controller) > 0 }
        try XCTSkipUnless(found, "YouTube n'a pas donné de Shorts à cette machine")
        return controller
    }

    func testYouTubeShowsNoShorts() async throws {
        let controller = try await openYouTubeSearch()
        let shorts = await visible(shortLinks, in: controller)
        let tab = await visible(".pivot-shorts", in: controller)
        let videos = await visible("a[href*=\"/watch\"]", in: controller)
        XCTAssertEqual(shorts, 0)
        XCTAssertEqual(tab, 0)
        XCTAssertGreaterThan(videos, 0, "les vidéos normales restent visibles")
    }

    /// Google demande parfois un captcha aux machines de GitHub : on ne peut alors rien vérifier.
    private func skipIfCaptcha(_ controller: WebController) throws {
        try XCTSkipIf(controller.webView.url?.host == "www.google.com", "Google demande un captcha à cette machine")
    }

    func testYouTubeShortOpensAsAnOrdinaryVideo() async throws {
        let controller = try await openYouTubeSearch()
        let script = "document.querySelector('\(shortLinks)').getAttribute('href').match(/shorts\\/([\\w-]+)/)[1]"
        let found = await js(script, in: controller) as? String
        let id = try XCTUnwrap(found)
        await js("history.pushState({}, '', '/shorts/\(id)'); 1", in: controller)
        let settled = await eventually(timeout: 20) {
            controller.blockedTitle == RedirectCounter.refusedTitle   // YouTube refuse la vidéo normale à certains visiteurs
                || (controller.webView.url?.path == "/watch" && controller.webView.url?.query?.contains("v=\(id)") == true)
        }
        try skipIfCaptcha(controller)
        XCTAssertTrue(settled, "\(String(describing: controller.webView.url))")
    }

    private func expectForm(with field: String, in controller: WebController) async {
        let shown = await eventually(timeout: 45) { await self.visible(field, in: controller) > 0 }
        let text = await js("document.body.innerText.slice(0, 300)", in: controller) as? String ?? ""
        XCTAssertTrue(shown, "pas de formulaire sur \(String(describing: controller.webView.url)) : \(text)")
        XCTAssertNil(controller.blockedTitle)
        XCTAssertTrue(opened.isEmpty, "la connexion est partie dans Safari : \(opened)")
    }

    /// Par le même chemin que l'utilisateur : Instagram refuse l'adresse directe aux machines de GitHub.
    func testInstagramLoginFormOpensFromTheHomePage() async throws {
        let controller = try makeController(.instagram)
        controller.loadHomeIfNeeded()
        let tapLogin = """
            (() => {
              const link = [...document.querySelectorAll('a, button, span, [role=button]')].reverse()
                .find(e => ['Log in', 'Se connecter'].includes(e.textContent.trim()) && e.getClientRects().length > 0);
              if (link) link.click();
              return Boolean(link);
            })()
            """
        let tapped = await eventually(timeout: 60) { await self.js(tapLogin, in: controller) as? Bool == true }
        XCTAssertTrue(tapped, "« Se connecter » introuvable sur l'accueil")
        await expectForm(with: "input[type=password]", in: controller)
    }

    func testGoogleLoginFormOpens() async throws {
        let controller = try makeController(.youtube)
        try await open("https://accounts.google.com/ServiceLogin?service=youtube&continue=https%3A%2F%2Fm.youtube.com%2F", in: controller)
        await expectForm(with: "input[name=identifier]", in: controller)
    }

    /// Sur un écran étroit, Snapchat remplace ce formulaire par « Télécharger Snapchat ».
    func testSnapchatLoginFormOpens() async throws {
        let controller = try makeController(.snapchat)
        controller.loadHomeIfNeeded()
        await expectForm(with: "input[type=text]", in: controller)
    }
}
