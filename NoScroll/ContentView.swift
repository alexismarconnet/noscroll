import Combine
import SwiftUI

/// L'accueil de NoScroll, avec un site en plein écran par-dessus quand on en a choisi un.
/// Pour passer d'un site à l'autre, il faut revenir à l'accueil.
struct ContentView: View {
    @StateObject private var store = WebViewStore()
    @StateObject private var usage = UsageTracker()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SettingKey.showSnap) private var showSnap = false
    @AppStorage(SettingKey.pause) private var pauseEnabled = true
    @AppStorage(SettingKey.reminder) private var reminderEnabled = true

    /// Le site ouvert, ou nil sur l'accueil.
    @State private var opened: Platform?
    @State private var gate = PauseGate()
    @State private var showsSettings = false

    private let everySecond = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var platforms: [Platform] {
        Platform.allCases.filter { $0 != .snapchat || showSnap }
    }

    /// Site réellement utilisable en ce moment (ni pause, ni limite atteinte).
    private var activePlatform: Platform? {
        guard let opened, gate.pausing == nil, !usage.isLimitReached(opened) else { return nil }
        return opened
    }

    var body: some View {
        ZStack {
            HomeScreen(platforms: platforms, usage: usage, onOpen: openSite, onSettings: { showsSettings = true })
                .accessibilityHidden(opened != nil)
            if let platform = opened {
                PlatformScreen(
                    controller: store.controller(for: platform),
                    usage: usage,
                    isPausing: gate.pausing == platform,
                    onPauseEnd: { gate.pauseEnded() },
                    onExit: closeSite
                )
                .id(platform)
                .transition(reduceMotion ? .opacity : .scale(scale: 0.92).combined(with: .opacity))
                .zIndex(1)
            }
        }
        .sheet(isPresented: $showsSettings) { SettingsView(store: store, usage: usage) }
        .onChange(of: activePlatform) { store.setActive($0) }
        .onChange(of: scenePhase) { phase in
            switch phase {
            case .background: gate.appLeft(at: Date())
            case .active: gate.appReturned(at: Date(), showing: opened, enabled: pauseEnabled)
            default: break
            }
        }
        .onReceive(everySecond) { _ in
            usage.secondPassed(on: scenePhase == .active ? activePlatform : nil)
        }
        .task { await ExpiryReminder.update(enabled: reminderEnabled) }
    }

    private func openSite(_ platform: Platform) {
        gate.open(platform, enabled: pauseEnabled)
        moveTo(platform)
    }

    private func closeSite() {
        gate.close()
        moveTo(nil)
    }

    private func moveTo(_ platform: Platform?) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.spring(response: 0.36, dampingFraction: 0.88)) { opened = platform }
    }
}
