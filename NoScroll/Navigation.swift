import Foundation

/// Ce qu'on fait quand la page principale veut changer d'adresse.
enum NavigationDecision: Equatable {
    case allow
    case cancel
    /// Annuler et recharger la même adresse nous-mêmes.
    case reloadHere
    case load(URL)
    case openOutside(URL)
    case block(String)
}

struct NavigationRequest {
    let url: URL
    var isLinkTap = false
    var method = "GET"
    /// Domaine de la page affichée en ce moment.
    var currentHost: String?

    func decision(on site: Site, enabled: Set<String>) -> NavigationDecision {
        switch url.scheme?.lowercased() {
        case "http", "https":
            break
        case "about", "blob", "data":
            return .allow
        case "mailto", "tel", "sms":
            return .openOutside(url)
        default:
            // instagram://, vnd.youtube://, itms-apps:// : tentatives d'ouvrir l'appli officielle.
            return .cancel
        }

        guard site.staysInApp(url) else { return .openOutside(url) }

        switch site.verdict(for: url, enabled: enabled) {
        case .block(let title): return .block(title)
        case .redirect(let target): return .load(target)
        case .allow: break
        }

        // iOS refuse les pages non chiffrées : on demande la version https.
        if url.scheme?.lowercased() == "http", method == "GET", let secure = Self.https(url) { return .load(secure) }

        // Un lien touché vers un autre sous-domaine peut ouvrir l'appli officielle (« lien universel »).
        // Le charger nous-mêmes le garde dans NoScroll.
        if isLinkTap, method == "GET", url.host != currentHost { return .reloadHere }
        return .allow
    }

    private static func https(_ url: URL) -> URL? {
        var parts = URLComponents(url: url, resolvingAgainstBaseURL: true)
        parts?.scheme = "https"
        return parts?.url
    }
}

/// À certains visiteurs, YouTube renvoie /watch?v=ID vers /shorts/ID : sans limite, on tournerait en rond.
/// Même chose que allowsAnotherRedirect() dans common.js.
struct RedirectCounter {
    static let maxInARow = 2
    static let refusedTitle = "Vidéo courte bloquée 🙂"
    private var count = 0

    /// Faux quand le site a déjà refusé plusieurs redirections de suite. Il faut alors bloquer la page.
    mutating func allowsAnother() -> Bool {
        guard count < Self.maxInARow else {
            count = 0
            return false
        }
        count += 1
        return true
    }

    /// Une page s'est ouverte, ou le réseau a lâché : on repart de zéro.
    mutating func reset() {
        count = 0
    }
}
