import SwiftUI

@main
struct NoScrollApp: App {
    init() {
        #if DEBUG
        applyTestSettings()
        #endif
        InstallInfo.recordLaunch()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }

    #if DEBUG
    /// Les tests repartent de zéro avec leurs propres réglages. Absent de l'appli installée.
    private func applyTestSettings() {
        guard let json = ProcessInfo.processInfo.environment["NOSCROLL_TEST_SETTINGS"],
              let settings = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any],
              let domain = Bundle.main.bundleIdentifier else { return }
        UserDefaults.standard.removePersistentDomain(forName: domain)
        for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    }
    #endif
}
