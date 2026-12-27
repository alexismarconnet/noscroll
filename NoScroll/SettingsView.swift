import SwiftUI

struct SettingsView: View {
    let store: WebViewStore
    @ObservedObject var usage: UsageTracker

    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingKey.showSnap) private var showSnap = false
    @AppStorage(SettingKey.reminder) private var reminder = true
    @State private var pendingChange: PendingChange?
    @State private var reminderRefused = false
    @State private var confirmLogout = false
    @State private var loggedOut = false

    var body: some View {
        NavigationStack {
            Form {
                ForEach(Platform.allCases.filter { $0 != .snapchat || showSnap }) { platform in
                    section(for: platform)
                }

                Section("Général") {
                    Toggle("Afficher Snapchat à l'accueil", isOn: $showSnap)
                    ProtectedToggle(title: "Pause de \(PauseGate.pauseSeconds) secondes à l'ouverture",
                                    key: SettingKey.pause, defaultValue: true, pendingChange: $pendingChange)
                }

                Section {
                    LabeledContent("Version", value: "\(InstallInfo.version) (\(InstallInfo.build))")
                    Text("Réinstaller via Sideloadly avant le \(Self.shortDate(InstallInfo.expirationDate))")
                    Toggle("Me prévenir la veille", isOn: $reminder)
                        .onChange(of: reminder) { enabled in
                            Task { reminderRefused = await !ExpiryReminder.update(enabled: enabled) }
                        }
                } header: {
                    Text("Expiration")
                } footer: {
                    if reminderRefused {
                        Text("iOS bloque les notifications de NoScroll. Autorise-les dans les Réglages de l'iPhone, rubrique Notifications.")
                    }
                }

                Section {
                    Button("Se déconnecter de tout", role: .destructive) { confirmLogout = true }
                } footer: {
                    Text("Efface les connexions et les cookies de tous les sites dans NoScroll.")
                }
            }
            .navigationTitle("Réglages")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Terminé") { dismiss() } }
            }
            .sheet(item: $pendingChange) { WaitScreen(change: $0) }
            .confirmationDialog("Se déconnecter de tous les sites ?", isPresented: $confirmLogout, titleVisibility: .visible) {
                Button("Se déconnecter", role: .destructive) {
                    Task {
                        await store.logOutEverywhere()
                        loggedOut = true
                    }
                }
                Button("Annuler", role: .cancel) {}
            }
            .alert("Déconnexion terminée", isPresented: $loggedOut) {
                Button("OK", role: .cancel) {}
            }
        }
    }

    private func section(for platform: Platform) -> some View {
        Section {
            ForEach(platform.site.filters) { filter in
                ProtectedToggle(title: filter.title, key: SettingKey.filter(filter.id), defaultValue: filter.on,
                                pendingChange: $pendingChange) { store.settingsChanged(for: platform) }
            }
            LimitPicker(platform: platform, pendingChange: $pendingChange)
            LabeledContent("Aujourd'hui", value: "\(usage.minutesToday(platform)) min")
            LabeledContent("7 derniers jours", value: "\(usage.minutesLast7Days(platform)) min")
        } header: {
            Text(platform.title)
        } footer: {
            Text(platform.site.filters.compactMap(\.note).joined(separator: "\n"))
        }
    }

    private static func shortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateFormat = "dd/MM"
        return formatter.string(from: date)
    }
}

/// Interrupteur qui s'active tout de suite, mais demande d'attendre pour se couper.
private struct ProtectedToggle: View {
    let title: String
    @AppStorage private var isOn: Bool
    @Binding private var pendingChange: PendingChange?
    private let onChange: () -> Void

    init(title: String, key: String, defaultValue: Bool, pendingChange: Binding<PendingChange?>,
         onChange: @escaping () -> Void = {}) {
        self.title = title
        self.onChange = onChange
        _isOn = AppStorage(wrappedValue: defaultValue, key)
        _pendingChange = pendingChange
    }

    var body: some View {
        Toggle(title, isOn: Binding(get: { isOn }, set: { newValue in
            if Protection.isWeakened(from: isOn, to: newValue) {
                pendingChange = PendingChange(question: "Couper « \(title) » ?") { set(newValue) }
            } else {
                set(newValue)
            }
        }))
    }

    private func set(_ value: Bool) {
        isOn = value
        onChange()
    }
}

private struct LimitPicker: View {
    @AppStorage private var minutes: Int
    @Binding private var pendingChange: PendingChange?
    private let platform: Platform

    init(platform: Platform, pendingChange: Binding<PendingChange?>) {
        self.platform = platform
        _minutes = AppStorage(wrappedValue: 0, SettingKey.limit(platform))
        _pendingChange = pendingChange
    }

    var body: some View {
        Picker("Limite par jour", selection: Binding(get: { minutes }, set: { newValue in
            if Protection.isWeakened(from: minutes, to: newValue) {
                let question = newValue == 0
                    ? "Retirer la limite \(platform.title) ?" : "Passer la limite \(platform.title) à \(newValue) min ?"
                pendingChange = PendingChange(question: question) { minutes = newValue }
            } else {
                minutes = newValue
            }
        })) {
            Text("Aucune").tag(0)
            ForEach([10, 15, 20, 30, 45, 60, 90, 120], id: \.self) { Text("\($0) min").tag($0) }
        }
    }
}
