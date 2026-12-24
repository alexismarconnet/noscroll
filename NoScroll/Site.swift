import Foundation

/// Un site décrit dans Filters/sites.json, le même fichier que celui utilisé par les filtres JS.
struct Site: Decodable {
    struct Filter: Decodable, Identifiable {
        let id: String
        let title: String
        let on: Bool
        let note: String?
    }

    struct Login: Decodable {
        let host: String
        /// Si présent, seules les adresses dont le chemin contient ce motif restent dans l'appli.
        let path: String?
    }

    struct Rule: Codable {
        let filter: String
        let pattern: String
        let except: String?
        let block: String?
        let redirect: String?
    }

    enum Verdict: Equatable {
        case allow
        case block(String)
        case redirect(URL)
    }

    let home: URL
    /// Largeur de page annoncée au site, s'il lui faut sa version « ordinateur ».
    let width: Int?
    let hosts: [String]
    let login: [Login]
    let filters: [Filter]
    let rules: [Rule]

    static let all: [String: Site] = {
        do {
            return try JSONDecoder().decode([String: Site].self, from: Resources.data("sites.json"))
        } catch {
            fatalError("sites.json est mal écrit : \(error)")
        }
    }()

    /// Ces adresses restent dans l'appli. Les autres s'ouvrent dans Safari.
    func staysInApp(_ url: URL) -> Bool {
        if isOnSite(url) { return true }
        return login.contains { page in
            Self.host(of: url, matches: page.host)
                && (page.path.map { Self.firstMatch($0, in: Self.path(of: url)) != nil } ?? true)
        }
    }

    /// Même logique que verdict() dans common.js ; Tests/cases.json vérifie les deux.
    func verdict(for url: URL, enabled: Set<String>) -> Verdict {
        guard isOnSite(url) else { return .allow }
        let path = Self.path(of: url)
        for rule in rules where enabled.contains(rule.filter) {
            guard let match = Self.firstMatch(rule.pattern, in: path) else { continue }
            if let except = rule.except, Self.firstMatch(except, in: path) != nil { continue }
            if let title = rule.block { return .block(title) }
            if let template = rule.redirect, let regex = match.regularExpression {
                let destination = regex.replacementString(for: match, in: path, offset: 0, template: template)
                if let target = URL(string: destination, relativeTo: home) { return .redirect(target.absoluteURL) }
            }
        }
        return .allow
    }

    private func isOnSite(_ url: URL) -> Bool {
        hosts.contains { Self.host(of: url, matches: $0) }
    }

    private static func host(of url: URL, matches domain: String) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return host == domain || host.hasSuffix("." + domain)
    }

    /// Le chemin tel que le voit JavaScript (location.pathname).
    private static func path(of url: URL) -> String {
        let path = URLComponents(url: url, resolvingAgainstBaseURL: true)?.percentEncodedPath ?? ""
        return path.isEmpty ? "/" : path
    }

    private static func firstMatch(_ pattern: String, in text: String) -> NSTextCheckingResult? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        return regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))
    }
}
