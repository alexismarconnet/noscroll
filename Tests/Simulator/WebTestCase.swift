import WebKit
import XCTest
@testable import NoScroll

/// Outils pour tester le vrai WebController, dans la vraie WKWebView d'iOS.
@MainActor
class WebTestCase: XCTestCase {
    private(set) var defaults: UserDefaults!
    private(set) var opened: [URL] = []
    private var controllers: [WebController] = []
    private var pageNumber = 0
    private let suite = "noscroll.tests.web"

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
        opened = []
    }

    override func tearDown() async throws {
        controllers.forEach { $0.webView.removeFromSuperview() }
        controllers = []
        defaults.removePersistentDomain(forName: suite)
    }

    func makeController(_ platform: Platform) throws -> WebController {
        let controller = WebController(platform: platform, defaults: defaults)
        controller.openOutside = { [weak self] in self?.opened.append($0) }
        controller.webView.frame = CGRect(x: 0, y: 0, width: 390, height: 800)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        try XCTUnwrap(scene.windows.first).addSubview(controller.webView)
        controller.isActive = true
        controllers.append(controller)
        return controller
    }

    /// Affiche une page factice comme si elle venait de cette adresse, sans réseau.
    func show(_ body: String, at address: String, csp: String? = nil, in controller: WebController) async throws {
        let url = try XCTUnwrap(URL(string: address))
        var headers = ["Content-Type": "text/html; charset=utf-8"]
        headers["Content-Security-Policy"] = csp
        let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers))
        // Un numéro par page : sinon l'ancienne page, à la même adresse, passerait pour la nouvelle.
        pageNumber += 1
        let number = pageNumber
        let html = "<!doctype html><html data-page=\"\(number)\"><head><meta name=\"viewport\" content=\"width=device-width\"></head><body>\(body)</body></html>"
        controller.webView.loadSimulatedRequest(URLRequest(url: url), response: response, responseData: Data(html.utf8))
        let ready = await eventually {
            await self.js("document.documentElement.dataset.page === '\(number)' && location.href === '\(address)' && document.readyState === 'complete' && Boolean(window.NoScroll)", in: controller) as? Bool == true
        }
        XCTAssertTrue(ready, "la page factice \(address) ne s'est pas chargée avec les filtres")
    }

    @discardableResult
    func js(_ code: String, in controller: WebController) async -> Any? {
        await withCheckedContinuation { continuation in
            controller.webView.evaluateJavaScript(code) { value, _ in continuation.resume(returning: value) }
        }
    }

    /// Un élément de hauteur nulle ou caché ne compte pas : c'est ainsi que les Reels du fil disparaissent.
    func visible(_ selector: String, in controller: WebController) async -> Int {
        let isVisible = "e.getBoundingClientRect().height > 0 && getComputedStyle(e).visibility === 'visible'"
        return await js("[...document.querySelectorAll('\(selector)')].filter(e => \(isVisible)).length", in: controller) as? Int ?? -1
    }

    func total(_ selector: String, in controller: WebController) async -> Int {
        await js("document.querySelectorAll('\(selector)').length", in: controller) as? Int ?? -1
    }

    func eventually(timeout: TimeInterval = 10, _ condition: () async -> Bool) async -> Bool {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            if await condition() { return true }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        return await condition()
    }

    func wait(seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }
}
