#if DEBUG
import Foundation

/// Réservé aux tests, et absent de l'appli installée (la CI le vérifie).
enum TestMode {
    private static let environment = ProcessInfo.processInfo.environment
    private static var pagesLoaded = 0

    /// Repart d'une appli neuve, avec les réglages du test.
    static func applySettings() {
        guard let json = environment["NOSCROLL_TEST_SETTINGS"],
              let settings = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any],
              let domain = Bundle.main.bundleIdentifier else { return }
        UserDefaults.standard.removePersistentDomain(forName: domain)
        for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    }

    /// Page factice à la place de l'accueil du site : ces tests ne dépendent pas d'Internet.
    static func page() -> String? {
        guard environment["NOSCROLL_TEST_PAGES"] != nil else { return nil }
        pagesLoaded += 1
        return """
            <!doctype html><html lang="fr"><head><meta name="viewport" content="width=device-width"></head>
            <body style="font: 20px -apple-system">
            <h1>Accueil \(pagesLoaded)</h1>
            <p><button onclick="location.href = '/reels/'">Ouvrir la page des Reels</button></p>
            <p><button onclick="history.pushState({}, '', '/reel/B/')">Ouvrir un Reel sans changer de page</button></p>
            <p><a href="/reels/">Lien Reels</a></p>
            </body></html>
            """
    }
}
#endif
