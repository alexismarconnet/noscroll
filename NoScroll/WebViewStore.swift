import Combine
import Foundation
import WebKit

/// Garde une page web en vie par onglet : changer d'onglet ne recharge rien.
@MainActor
final class WebViewStore: ObservableObject {
    private var controllers: [Platform: WebController] = [:]

    func controller(for platform: Platform) -> WebController {
        if let existing = controllers[platform] { return existing }
        let controller = WebController(platform: platform)
        controllers[platform] = controller
        return controller
    }

    /// Seule la plateforme affichée a le droit de jouer du son ou de la vidéo.
    func setActive(_ active: Platform?) {
        for (platform, controller) in controllers { controller.isActive = platform == active }
    }

    /// Après un changement de réglage. La page se recharge quand on revient sur son onglet.
    func settingsChanged(for platform: Platform) {
        controllers[platform]?.settingsChanged()
    }

    /// Efface cookies, connexions et caches de tous les sites.
    func logOutEverywhere() async {
        await WKWebsiteDataStore.default().removeData(
            ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
        controllers.values.forEach { $0.returnHomeIfLoaded() }
    }
}
