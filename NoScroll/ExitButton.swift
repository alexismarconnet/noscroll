import SwiftUI

/// Petit bouton rond posé sur le site, presque transparent au repos.
/// Un appui ramène à l'accueil de NoScroll. On peut le glisser ailleurs, et un appui long propose
/// de recharger la page.
struct ExitButton: View {
    let platform: Platform
    let onExit: () -> Void
    let onReload: () -> Void
    let onSiteHome: () -> Void

    @AppStorage(SettingKey.exitButtonOnRight) private var isOnTheRight = true
    /// Hauteur à l'écran : 0 = en haut, 1 = en bas.
    @AppStorage(SettingKey.exitButtonHeight) private var height = 0.7
    @State private var drag = CGSize.zero
    @State private var isFaded = false
    @State private var touches = 0

    private static let diameter: CGFloat = 46
    private static let margin: CGFloat = 8
    private static let fadeDelay: UInt64 = 2_500_000_000

    var body: some View {
        GeometryReader { area in
            Button(action: onExit) {
                Image(systemName: "square.grid.2x2")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.primary)
                    .frame(width: Self.diameter, height: Self.diameter)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(Color.primary.opacity(0.15)))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .contentShape(.contextMenuPreview, Circle())
            .contextMenu {
                Button(action: onReload) { Label("Recharger la page", systemImage: "arrow.clockwise") }
                Button(action: onSiteHome) { Label("Début de \(platform.title)", systemImage: "house") }
            }
            .accessibilityLabel("Quitter \(platform.title)")
            .opacity(isFaded ? 0.4 : 1)
            .highPriorityGesture(move(in: area.size))
            .position(position(in: area.size, moved: drag))
        }
        .task(id: touches) {
            isFaded = false
            try? await Task.sleep(nanoseconds: Self.fadeDelay)
            if !Task.isCancelled { withAnimation(.easeInOut(duration: 0.6)) { isFaded = true } }
        }
    }

    private func move(in area: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .onChanged { value in
                drag = value.translation
                isFaded = false
            }
            .onEnded { value in
                let end = position(in: area, moved: value.translation)
                let edge = Self.margin + Self.diameter / 2
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    isOnTheRight = end.x > area.width / 2
                    height = Double((end.y - edge) / max(1, area.height - 2 * edge))
                    drag = .zero
                }
                touches += 1
            }
    }

    /// Toujours entier dans l'écran, contre un bord quand on le lâche.
    private func position(in area: CGSize, moved: CGSize) -> CGPoint {
        let edge = Self.margin + Self.diameter / 2
        let right = max(edge, area.width - edge)
        let bottom = max(edge, area.height - edge)
        let x = (isOnTheRight ? right : edge) + moved.width
        let y = edge + (bottom - edge) * CGFloat(height) + moved.height
        return CGPoint(x: min(max(x, edge), right), y: min(max(y, edge), bottom))
    }
}
