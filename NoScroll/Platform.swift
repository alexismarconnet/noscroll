import Foundation

/// Une plateforme = une carte de l'accueil. Les adresses et les règles de blocage sont dans Filters/sites.json.
enum Platform: String, CaseIterable, Identifiable {
    case instagram, youtube, snapchat

    var id: String { rawValue }

    var title: String {
        switch self {
        case .instagram: return "Instagram"
        case .youtube: return "YouTube"
        case .snapchat: return "Snap"
        }
    }

    /// Icônes génériques d'Apple (SF Symbols), pas les logos officiels.
    var symbol: String {
        switch self {
        case .instagram: return "photo.on.rectangle"
        case .youtube: return "play.rectangle"
        case .snapchat: return "message"
        }
    }

    /// Snapchat refuse les navigateurs mobiles : on lui demande sa version « ordinateur ».
    var wantsDesktopPage: Bool { site.width != nil }

    /// Navigateur annoncé aux sites (User-Agent).
    var userAgent: String {
        wantsDesktopPage
            ? "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.1 Safari/605.1.15"
            : "Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.1 Mobile/15E148 Safari/604.1"
    }

    var site: Site {
        guard let site = Site.all[rawValue] else { fatalError("Site absent de sites.json : \(rawValue)") }
        return site
    }
}
