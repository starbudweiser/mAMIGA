import Foundation

/// Textes de l'interface : un fichier JSON par langue dans Resources/Langues.
public enum Langue {
    public static let codes = ["fr", "en", "es", "it"]
    private static let verrou = NSLock()
    private static var table: [String: String] = [:]
    private static var secours: [String: String] = [:]
    public private(set) static var code = "en"
    public static var dossier: URL? = Bundle.main.resourceURL?.appendingPathComponent("Langues")

    public static func choisir(_ demande: String) {
        let systeme = String((Locale.preferredLanguages.first ?? "en").prefix(2))
        let c = codes.contains(demande) ? demande : codes.contains(systeme) ? systeme : "en"
        let t = lire(c), s = lire("en")
        verrou.withLock { code = c; table = t; secours = s }
    }
    public static func lire(_ c: String) -> [String: String] {
        guard let u = dossier?.appendingPathComponent(c + ".json"), let d = try? Data(contentsOf: u) else { return [:] }
        return (try? JSONDecoder().decode([String: String].self, from: d)) ?? [:]
    }
    static func texte(_ cle: String) -> String { verrou.withLock { table[cle] ?? secours[cle] ?? cle } }
}

/// Texte traduit ; %1, %2… sont remplacés par les valeurs.
public func L(_ cle: String, _ valeurs: CustomStringConvertible...) -> String {
    var t = Langue.texte(cle)
    for (i, v) in valeurs.enumerated() { t = t.replacingOccurrences(of: "%\(i + 1)", with: v.description) }
    return t
}
