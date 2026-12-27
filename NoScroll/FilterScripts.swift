import Foundation

/// Assemble ce qui est injecté dans les pages. L'équivalent pour les tests sur PC est
/// tools/filter-tester/lib.mjs.
struct FilterScripts {
    /// window.__NOSCROLL__ : interrupteurs, règles d'adresses, CSS et largeur de page.
    let config: String
    /// Pose le CSS, avant l'affichage de la page.
    let style: String
    /// Masquage dynamique et blocage des adresses, une fois la page lue.
    let logic: String

    init(platform: Platform, enabled: Set<String>) {
        config = "window.__NOSCROLL__ = \(Self.json(platform: platform, enabled: enabled));\n"
        style = Resources.text("style.js")
        logic = Resources.text("common.js") + "\n" + Resources.text(platform.rawValue + ".js")
    }

    private struct Config: Encodable {
        let home: String
        let width: Int?
        let hosts: [String]
        let rules: [Site.Rule]
        let filters: [String: Bool]
        let css: String
    }

    private static func json(platform: Platform, enabled: Set<String>) -> String {
        let site = platform.site
        let config = Config(
            home: site.home.absoluteString,
            width: site.width,
            hosts: site.hosts,
            rules: site.rules,
            filters: Dictionary(uniqueKeysWithValues: site.filters.map { ($0.id, enabled.contains($0.id)) }),
            css: Resources.text("app.css") + Resources.text(platform.rawValue + ".css"))
        guard let data = try? JSONEncoder().encode(config) else { fatalError("Config des filtres illisible") }
        return String(decoding: data, as: UTF8.self)
    }
}
