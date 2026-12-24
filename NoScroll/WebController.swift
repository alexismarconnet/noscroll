import Combine
import UIKit
import WebKit

/// Pilote une WKWebView : filtres, navigation, blocages. Il joue le rôle du « Coordinator » de
/// SwiftUI, mais vit dans le WebViewStore pour survivre aux changements d'onglet.
@MainActor
final class WebController: NSObject, ObservableObject {
    let platform: Platform
    let webView: WKWebView

    @Published private(set) var canGoBack = false
    @Published private(set) var canGoForward = false
    @Published private(set) var isLoading = false
    /// Titre de l'écran de blocage, quand une page entière a été refusée.
    @Published private(set) var blockedTitle: String?
    @Published private(set) var errorMessage: String?

    /// Vrai quand la page est à l'écran. Sinon, ses vidéos et ses sons sont suspendus.
    var isActive = false {
        didSet {
            guard isActive != oldValue else { return }
            webView.setAllMediaPlaybackSuspended(!isActive, completionHandler: nil)
            if isActive && needsReload { reload() }
        }
    }

    /// Ouvre une adresse hors de l'appli. Remplacé dans les tests.
    var openOutside: (URL) -> Void = { UIApplication.shared.open($0) }

    private var hasLoaded = false
    private var needsReload = false
    private var redirects = RedirectCounter()
    private let defaults: UserDefaults
    private let refreshControl = UIRefreshControl()
    private var enabledFilters: Set<String> { defaults.enabledFilters(for: platform) }

    init(platform: Platform, defaults: UserDefaults = .standard) {
        self.platform = platform
        self.defaults = defaults

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()   // reste connecté entre les lancements
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.preferences.isElementFullscreenEnabled = true
        configuration.defaultWebpagePreferences.preferredContentMode = platform.wantsDesktopPage ? .desktop : .mobile
        configuration.ignoresViewportScaleLimits = true
        webView = WKWebView(frame: .zero, configuration: configuration)

        super.init()

        webView.customUserAgent = platform.userAgent
        webView.allowsBackForwardNavigationGestures = true
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.setAllMediaPlaybackSuspended(true, completionHandler: nil)
        refreshControl.addTarget(self, action: #selector(pulledToRefresh), for: .valueChanged)
        webView.scrollView.refreshControl = refreshControl

        webView.publisher(for: \.canGoBack).assign(to: &$canGoBack)
        webView.publisher(for: \.canGoForward).assign(to: &$canGoForward)
        webView.publisher(for: \.isLoading).assign(to: &$isLoading)

        installScripts()
    }

    // MARK: Actions

    func loadHomeIfNeeded() {
        if !hasLoaded { goHome() }
    }

    func returnHomeIfLoaded() {
        if hasLoaded { goHome() }
    }

    func goHome() {
        load(URLRequest(url: platform.site.home))
    }

    /// Une page bloquée n'a jamais été ouverte : la page d'avant est encore là, sous l'écran de blocage.
    func goBack() {
        if blockedTitle != nil {
            dismissBlock()
        } else {
            webView.goBack()
        }
    }

    func goForward() {
        blockedTitle = nil
        webView.goForward()
    }

    /// Sans page d'avant, ou si elle est elle-même interdite, on repart de l'accueil.
    func dismissBlock() {
        blockedTitle = nil
        guard let url = webView.url, platform.site.verdict(for: url, enabled: enabledFilters) == .allow else {
            return goHome()
        }
    }

    func reload() {
        needsReload = false
        blockedTitle = nil
        errorMessage = nil
        if webView.url == nil {
            goHome()
        } else {
            webView.reload()
        }
    }

    /// Les nouveaux filtres servent dès le prochain chargement, lancé au retour sur l'onglet.
    func settingsChanged() {
        installScripts()
        needsReload = hasLoaded
    }

    private func load(_ request: URLRequest) {
        hasLoaded = true
        needsReload = false
        blockedTitle = nil
        errorMessage = nil
        #if DEBUG
        if let page = TestMode.page() {
            webView.loadSimulatedRequest(request, responseHTML: page)
            return
        }
        #endif
        webView.load(request)
    }

    private func installScripts() {
        let scripts = FilterScripts(platform: platform, enabled: enabledFilters)
        let content = webView.configuration.userContentController
        content.removeAllUserScripts()
        // « Monde » isolé : le code du site ne peut ni voir ni modifier celui-ci.
        content.addUserScript(WKUserScript(
            source: scripts.config + scripts.style, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .defaultClient))
        // « Monde » de la page : nécessaire pour intercepter history.pushState.
        content.addUserScript(WKUserScript(
            source: scripts.config, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .page))
        content.addUserScript(WKUserScript(
            source: scripts.logic, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: .page))
    }

    @objc private func pulledToRefresh() {
        reload()
    }

    private func loadEnded(with error: Error? = nil) {
        refreshControl.endRefreshing()
        guard let error = error as NSError? else { return }
        // Annulations normales : nouvelle page demandée entre-temps, ou blocage par NoScroll.
        let cancelled = error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled
        let stoppedByWebKit = error.domain == "WebKitErrorDomain"
        guard !cancelled && !stoppedByWebKit else { return }
        redirects.reset()
        errorMessage = error.localizedDescription
    }
}

// MARK: - Navigation

extension WebController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        // Cadres internes (publicités, captcha...) et nouvelles fenêtres : gérés ailleurs.
        guard let frame = action.targetFrame, frame.isMainFrame, let url = action.request.url else { return .allow }

        let request = NavigationRequest(
            url: url,
            isLinkTap: action.navigationType == .linkActivated,
            method: action.request.httpMethod ?? "GET",
            currentHost: webView.url?.host)

        switch request.decision(on: platform.site, enabled: enabledFilters) {
        case .allow:
            return .allow
        case .cancel:
            break
        case .reloadHere:
            load(action.request)
        case .load(let target):
            if redirects.allowsAnother() {
                load(URLRequest(url: target))
            } else {
                blockedTitle = RedirectCounter.refusedTitle
            }
        case .openOutside(let target):
            openOutside(target)
        case .block(let title):
            blockedTitle = title
        }
        refreshControl.endRefreshing()
        return .cancel
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        blockedTitle = nil
        errorMessage = nil
        redirects.reset()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loadEnded()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        loadEnded(with: error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        loadEnded(with: error)
    }

    /// iOS a fermé la page pour libérer de la mémoire : on la recharge, mais seulement une fois visible.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if isActive {
            reload()
        } else {
            needsReload = true
        }
    }
}

// MARK: - Fenêtres et messages des sites

extension WebController: WKUIDelegate {
    /// target=_blank et window.open : on reste dans la même page.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url, url.scheme?.hasPrefix("http") == true {
            load(action.request)
        }
        return nil
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo) async {
        _ = await ask(message, withCancel: false)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo) async -> Bool {
        await ask(message, withCancel: true)
    }

    private func ask(_ message: String, withCancel: Bool) async -> Bool {
        guard var presenter = webView.window?.rootViewController else { return false }
        while let next = presenter.presentedViewController { presenter = next }
        guard !presenter.isBeingDismissed else { return false }

        return await withCheckedContinuation { continuation in
            let alert = UIAlertController(title: platform.title, message: message, preferredStyle: .alert)
            if withCancel {
                alert.addAction(UIAlertAction(title: "Annuler", style: .cancel) { _ in continuation.resume(returning: false) })
            }
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in continuation.resume(returning: true) })
            presenter.present(alert, animated: true)
        }
    }
}
