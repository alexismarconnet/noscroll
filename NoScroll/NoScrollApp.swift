import SwiftUI

@main
struct NoScrollApp: App {
    init() {
        #if DEBUG
        TestMode.applySettings()
        #endif
        InstallInfo.recordLaunch()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
