import Foundation

/// Titres du dossier Amiga, plus ce que l'utilisateur en a fait (favori, temps, machine choisie).
public final class Bibliotheque: @unchecked Sendable {
    private let fichier: URL
    private let verrou = NSLock()
    private var connus: [String: Titre] = [:]     // survit au débranchement du disque
    private var presents: Set<String> = []
    public init(_ d: Dossiers) {
        fichier = d.bibliotheque
        if let b = try? Data(contentsOf: fichier) {
            if let c = try? JSONDecoder().decode([String: Titre].self, from: b) { connus = c }
            else { try? FileManager.default.moveItem(at: fichier, to: fichier.appendingPathExtension("abime-\(Int(Date().timeIntervalSince1970))")) }
        }
        presents = Set(connus.keys)
    }
    public var titres: [Titre] { verrou.withLock { presents.compactMap { connus[$0] } }.sorted { ($0.lance ?? $0.ajoute) > ($1.lance ?? $1.ajoute) } }
    public func titre(_ id: String) -> Titre? { verrou.withLock { connus[id] } }

    /// Remplace la liste par le résultat d'une analyse, sans perdre ce que l'utilisateur a réglé.
    public func recevoir(_ l: [Titre]) {
        verrou.withLock {
            presents = Set(l.map(\.id))
            for t in l {
                guard var a = connus[t.id] else { connus[t.id] = t; continue }
                a.nature = t.nature; a.disques = t.disques; a.octets = t.octets
                if a.fiche == nil { a.genre = t.genre; a.nom = t.nom }
                connus[t.id] = a
            }
            if connus.count > presents.count + 5000 { connus = connus.filter { presents.contains($0.key) || $0.value.favori || $0.value.lance != nil } }
        }
        ecrire()
    }
    public func modifier(_ id: String, _ f: (inout Titre) -> Void) {
        verrou.withLock { if var t = connus[id] { f(&t); connus[id] = t } }
        ecrire()
    }
    /// Associe un fichier téléchargé à sa fiche.
    public func associer(_ id: String, _ f: Fiche, nature: Nature, octets: Int64) {
        verrou.withLock {
            var t = connus[id] ?? Titre(id: id, nom: f.titre, genre: f.genre, nature: nature, disques: [id], octets: octets)
            t.nom = f.titre; t.genre = f.genre; t.auteur = f.auteur; t.resume = f.resume; t.source = f.source; t.image = f.image; t.fiche = f.id
            connus[id] = t; presents.insert(id)
        }
        ecrire()
    }
    public func fichesPresentes() -> [String: String] { verrou.withLock { Dictionary(presents.compactMap { k in connus[k]?.fiche.map { ($0, k) } }, uniquingKeysWith: { a, _ in a }) } }
    private func ecrire() {
        let c = verrou.withLock { connus }
        let e = JSONEncoder(); e.outputFormatting = .sortedKeys
        if let d = try? e.encode(c) { try? d.write(to: fichier, options: .atomic) }
    }
}
