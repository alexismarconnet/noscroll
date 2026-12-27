import SwiftUI

/// Écran plein : une icône, un titre, une phrase, un bouton, et un second plus discret.
struct MessageScreen: View {
    let symbol: String
    let title: String
    let text: String
    let button: String
    let action: () -> Void
    var secondButton: String?
    var secondAction: () -> Void = {}

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: 44)).foregroundColor(.accentColor)
            Text(title).font(.title2.bold())
            Text(text).foregroundColor(.secondary)
            Button(button, action: action)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.top, 6)
            if let secondButton {
                Button(secondButton, action: secondAction)
            }
        }
        .multilineTextAlignment(.center)
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}

/// Pendant que le site s'ouvre : son icône, plutôt qu'une page blanche.
struct LoadingScreen: View {
    let platform: Platform
    let onRetry: () -> Void
    @State private var isLong = false
    @State private var tries = 0

    var body: some View {
        VStack(spacing: 22) {
            PlatformIcon(platform: platform, size: 76).accessibilityHidden(true)
            ProgressView().accessibilityLabel("Ouverture de \(platform.title)")
            if isLong {
                Text("C'est plus long que d'habitude.").foregroundColor(.secondary)
                Button("Réessayer") {
                    tries += 1
                    onRetry()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
        .task(id: tries) {
            isLong = false
            try? await Task.sleep(nanoseconds: 10_000_000_000)
            if !Task.isCancelled { isLong = true }
        }
    }
}

/// Pause avant d'ouvrir une plateforme.
struct PauseScreen: View {
    let onEnd: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false

    var body: some View {
        VStack(spacing: 40) {
            Circle()
                .fill(Color.accentColor.opacity(0.35))
                .frame(width: 180, height: 180)
                .scaleEffect(expanded || reduceMotion ? 1 : 0.45)
            Text("Respire un instant").font(.title2.bold())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
        .task {
            withAnimation(.easeInOut(duration: Double(PauseGate.pauseSeconds))) { expanded = true }
            try? await Task.sleep(nanoseconds: UInt64(PauseGate.pauseSeconds) * 1_000_000_000)
            if !Task.isCancelled { onEnd() }
        }
    }
}

/// Une protection que l'utilisateur veut affaiblir.
struct PendingChange: Identifiable {
    let id = UUID()
    let question: String
    let apply: () -> Void
}

/// Attente avant d'affaiblir une protection. Quitter l'appli annule.
struct WaitScreen: View {
    let change: PendingChange
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var remaining = Protection.waitSeconds

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "hourglass").font(.system(size: 44)).foregroundColor(.accentColor)
            Text(change.question).font(.title2.bold())
            Text(remaining > 0 ? "Prends \(remaining) s pour y réfléchir." : "C'est toi qui décides.")
                .foregroundColor(.secondary)
                .monospacedDigit()
            Button("Garder la protection") { dismiss() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            Button("Confirmer", role: .destructive) {
                change.apply()
                dismiss()
            }
            .disabled(remaining > 0)
        }
        .multilineTextAlignment(.center)
        .padding(32)
        .presentationDetents([.medium, .large])
        .task {
            while remaining > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                remaining -= 1
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .background { dismiss() }
        }
    }
}
