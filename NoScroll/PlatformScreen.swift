import SwiftUI

/// Un site en plein écran, sans barre de navigateur, et tout ce qui peut le recouvrir :
/// chargement, page bloquée, panne de réseau, pause, limite de temps.
struct PlatformScreen: View {
    @ObservedObject var controller: WebController
    @ObservedObject var usage: UsageTracker
    let isPausing: Bool
    let onPauseEnd: () -> Void
    let onExit: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    private var platform: Platform { controller.platform }

    /// Couleur derrière l'heure et sous la page : celle du site, tant que l'heure y reste lisible.
    private var edgeColor: Color {
        guard controller.isReady, let color = controller.pageColor, color.isDark == (colorScheme == .dark) else {
            return Color(.systemBackground)
        }
        return Color(uiColor: color)
    }

    var body: some View {
        ZStack {
            edgeColor.ignoresSafeArea()
            if usage.isLimitReached(platform) {
                limitScreen
            } else {
                WebView(controller: controller)
                    .onAppear { controller.loadHomeIfNeeded() }
                cover
                if isPausing { PauseScreen(onEnd: onPauseEnd) }
            }
            ExitButton(platform: platform, onExit: onExit, onReload: controller.reload, onSiteHome: controller.goHome)
        }
        .animation(.easeOut(duration: 0.25), value: controller.isReady)
    }

    @ViewBuilder private var cover: some View {
        if let title = controller.blockedTitle {
            MessageScreen(symbol: "hand.raised", title: title,
                          text: "NoScroll a bloqué cette page. Tu peux changer ça dans Réglages.",
                          button: "Retour", action: controller.dismissBlock)
        } else if let message = controller.errorMessage {
            MessageScreen(symbol: "wifi.exclamationmark", title: "La page ne s'ouvre pas",
                          text: message, button: "Réessayer", action: controller.reload)
        } else if !controller.isReady {
            LoadingScreen(platform: platform, onRetry: controller.reload)
        }
    }

    private var limitScreen: some View {
        let canExtend = !usage.isBonusUsed(platform)
        return MessageScreen(
            symbol: "hourglass", title: "Limite atteinte",
            text: canExtend
                ? "Tu as utilisé ton temps \(platform.title) pour aujourd'hui."
                : "Tu as utilisé ton temps \(platform.title) et tes minutes en plus. À demain !",
            button: "Revenir à l'accueil", action: onExit,
            secondButton: canExtend ? "Encore \(DailyUsage.bonusMinutes) min" : nil,
            secondAction: { usage.useBonus(platform) })
    }
}

private extension UIColor {
    var isDark: Bool {
        var red: CGFloat = 1, green: CGFloat = 1, blue: CGFloat = 1
        guard getRed(&red, green: &green, blue: &blue, alpha: nil) else { return false }
        return 0.3 * red + 0.59 * green + 0.11 * blue < 0.5
    }
}
