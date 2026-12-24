import Foundation

/// Lit un fichier du dossier Filters embarqué dans l'appli.
enum Resources {
    static func data(_ name: String) -> Data {
        // Mieux vaut une appli qui refuse de s'ouvrir qu'une appli qui ne filtre plus rien sans le dire.
        guard let url = Bundle.main.url(forResource: name, withExtension: nil),
              let data = try? Data(contentsOf: url) else {
            fatalError("Fichier absent de l'appli : \(name)")
        }
        return data
    }

    static func text(_ name: String) -> String {
        String(decoding: data(name), as: UTF8.self)
    }
}
