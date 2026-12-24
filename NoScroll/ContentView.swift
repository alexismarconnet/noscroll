import Combine
import SwiftUI

enum AppTab: Hashable {
    case platform(Platform)
    case settings

    var platform: Platform? {
        if case .platform(let platform) = self { return platform }
        return nil
    }
}

struct ContentView: View {
    @StateObject private var store = WebViewStore()
    @StateObject private var usage = UsageTracker()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SettingKey.showSnap) private var showSnap = false
    @AppStorage(SettingKey.pause) private var pauseEnabled = true
    @AppStorage(SettingKey.reminder) private var reminderEnabled = true

    @State private var tab: AppTab
    @State private var gate: PauseGate
    @State private var lastRetap = Date.distantPast

    private let everySecond = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private static let doubleTapDelay: TimeInterval = 0.6

    init() {
        let first = Platform.instagram
        var gate = PauseGate()
        gate.open(first, enabled: UserDefaults.standard.bool(SettingKey.pause, default: true))
        _tab = State(initialValue: .platform(first))
        _gate = State(initialValue: gate)
    }

    private var platforms: [Platform] {
        Platform.allCases.filter { $0 != .snapchat || showSnap }
    }

    /// Plateforme réellement utilisable en ce moment (ni pause, ni limite atteinte).
    private var activePlatform: Platform? {
        guard let platform = tab.platform, gate.pausing == nil, !usage.isLimitReached(platform) else { return nil }
        return platform
    }

    var body: some View {
        TabView(selection: selection) {
            ForEach(platforms) { platform in
                PlatformView(
                    controller: store.controller(for: platform),
                    usage: usage,
                    isPausing: gate.pausing == platform,
                    onPauseEnd: { gate.pauseEnded() }
                )
                .tabItem { Label(platform.title, systemImage: platform.symbol) }
                .tag(AppTab.platform(platform))
            }
            SettingsView(store: store, usage: usage)
                .tabItem { Label("Réglages", systemImage: "gearshape") }
                .tag(AppTab.settings)
        }
        .onAppear { store.setActive(activePlatform) }
        .onChange(of: activePlatform) { store.setActive($0) }
        .onChange(of: scenePhase) { phase in
            switch phase {
            case .background: gate.appLeft(at: Date())
            case .active: gate.appReturned(at: Date(), showing: tab.platform, enabled: pauseEnabled)
            default: break
            }
        }
        .onReceive(everySecond) { _ in
            usage.secondPassed(on: scenePhase == .active ? activePlatform : nil)
        }
        .task { await ExpiryReminder.update(enabled: reminderEnabled) }
    }

    private var selection: Binding<AppTab> {
        Binding(get: { tab }, set: { newTab in
            guard newTab != tab else { return retapped() }
            tab = newTab
            lastRetap = .distantPast
            if let platform = newTab.platform {
                gate.open(platform, enabled: pauseEnabled)
            } else {
                gate.close()
            }
        })
    }

    /// Deux touches rapprochées sur l'onglet déjà ouvert : retour à l'accueil du site.
    private func retapped() {
        let now = Date()
        if now.timeIntervalSince(lastRetap) < Self.doubleTapDelay, let platform = activePlatform {
            store.controller(for: platform).goHome()
            lastRetap = .distantPast
        } else {
            lastRetap = now
        }
    }
}

/// Un onglet : barre de navigation, page web, et écrans qui la recouvrent.
struct PlatformView: View {
    @ObservedObject var controller: WebController
    @ObservedObject var usage: UsageTracker
    let isPausing: Bool
    let onPauseEnd: () -> Void

    private var platform: Platform { controller.platform }

    var body: some View {
        if usage.isLimitReached(platform) {
            limitScreen
        } else {
            VStack(spacing: 0) {
                toolbar
                Divider()
                ZStack {
                    WebView(controller: controller)
                        .onAppear { controller.loadHomeIfNeeded() }
                    if let title = controller.blockedTitle {
                        MessageScreen(symbol: "hand.raised", title: title,
                                      text: "NoScroll a bloqué cette page. Tu peux changer ça dans Réglages.",
                                      button: "Retour", action: controller.dismissBlock)
                    } else if let message = controller.errorMessage {
                        MessageScreen(symbol: "wifi.exclamationmark", title: "La page ne s'ouvre pas",
                                      text: message, button: "Réessayer", action: controller.reload)
                    }
                }
            }
            .overlay {
                if isPausing { PauseScreen(onEnd: onPauseEnd) }
            }
        }
    }

    private var toolbar: some View {
        HStack(spacing: 28) {
            Button(action: controller.goBack) { Image(systemName: "chevron.left") }
                .disabled(!controller.canGoBack && controller.blockedTitle == nil)
                .accessibilityLabel("Page précédente")
            Button(action: controller.goForward) { Image(systemName: "chevron.right") }
                .disabled(!controller.canGoForward)
                .accessibilityLabel("Page suivante")
            Spacer()
            if controller.isLoading { ProgressView() }
            Button(action: controller.reload) { Image(systemName: "arrow.clockwise") }
                .accessibilityLabel("Recharger")
        }
        .font(.body.weight(.medium))
        .padding(.horizontal, 20)
        .frame(height: 40)
    }

    private var limitScreen: some View {
        let canExtend = !usage.isBonusUsed(platform)
        return MessageScreen(
            symbol: "hourglass", title: "Limite atteinte",
            text: canExtend
                ? "Tu as utilisé ton temps \(platform.title) pour aujourd'hui."
                : "Tu as utilisé ton temps \(platform.title) et tes minutes en plus. À demain !",
            button: canExtend ? "Encore \(DailyUsage.bonusMinutes) min" : nil,
            action: { usage.useBonus(platform) })
    }
}
