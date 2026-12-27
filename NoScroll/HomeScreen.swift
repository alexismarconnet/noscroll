import SwiftUI

/// Accueil de NoScroll : le choix du site, avec le temps déjà passé aujourd'hui.
struct HomeScreen: View {
    let platforms: [Platform]
    @ObservedObject var usage: UsageTracker
    let onOpen: (Platform) -> Void
    let onSettings: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("NoScroll").font(.largeTitle.bold())
                    Spacer()
                    Button(action: onSettings) {
                        Image(systemName: "gearshape")
                            .font(.title2)
                            .foregroundColor(.secondary)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Réglages")
                }
                Text("Que veux-tu ouvrir ?")
                    .foregroundColor(.secondary)
                    .padding(.bottom, 8)
                ForEach(platforms) { platform in
                    PlatformCard(platform: platform, minutes: usage.minutesToday(platform),
                                 isLimitReached: usage.isLimitReached(platform)) { onOpen(platform) }
                }
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
    }
}

private struct PlatformCard: View {
    let platform: Platform
    let minutes: Int
    let isLimitReached: Bool
    let action: () -> Void
    /// Limite du jour en minutes, 0 = aucune.
    @AppStorage private var limit: Int

    init(platform: Platform, minutes: Int, isLimitReached: Bool, action: @escaping () -> Void) {
        self.platform = platform
        self.minutes = minutes
        self.isLimitReached = isLimitReached
        self.action = action
        _limit = AppStorage(wrappedValue: 0, SettingKey.limit(platform))
    }

    private var status: String {
        if isLimitReached { return "Limite atteinte pour aujourd'hui" }
        return limit > 0 ? "\(minutes) min sur \(limit)" : "\(minutes) min aujourd'hui"
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                PlatformIcon(platform: platform, size: 58)
                VStack(alignment: .leading, spacing: 6) {
                    Text(platform.title).font(.title3.weight(.semibold)).foregroundColor(.primary)
                    Text(status).font(.subheadline).foregroundColor(.secondary)
                    if limit > 0 {
                        ProgressView(value: min(Double(minutes) / Double(limit), 1))
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityIdentifier("carte-\(platform.rawValue)")
    }
}

/// La carte s'enfonce légèrement sous le doigt.
private struct CardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Icône générique d'un site, dans un carré arrondi.
struct PlatformIcon: View {
    let platform: Platform
    let size: CGFloat

    var body: some View {
        Image(systemName: platform.symbol)
            .font(.system(size: size * 0.42, weight: .medium))
            .foregroundColor(.accentColor)
            .frame(width: size, height: size)
            .background(Color.accentColor.opacity(0.14))
            .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
    }
}
