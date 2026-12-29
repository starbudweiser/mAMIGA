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

    /// Fichiers rangés ailleurs : favoris, temps de jeu et réglages les suivent. Rend les titres qui ont changé d'identifiant.
    public func deplacer(_ m: [String: String]) -> [(String, String)] {
        guard !m.isEmpty else { return [] }
        return verrou.withLock {
            var r: [(String, String)] = [], c: [String: Titre] = [:]
            for (id, var t) in connus {
                let n = Deplacement.suivre(id, m); t.id = n; t.disques = t.disques.map { Deplacement.suivre($0, m) }; t.copies = t.copies?.map { $0.map { Deplacement.suivre($0, m) } }
                let q = t.config?.disques?.map { Deplacement.suivre($0, m) }; t.config?.disques = q
                if n != id { r.append((id, n)) }; if n != id || c[n] == nil { c[n] = t }
            }
            connus = c; presents = Set(presents.map { Deplacement.suivre($0, m) }); return r
        }
    }

    /// Remplace la liste par le résultat d'une analyse, sans perdre ce que l'utilisateur a réglé.
    public func recevoir(_ l: [Titre]) {
        verrou.withLock {
            presents = Set(l.map(\.id))
            for t in l {
                guard var a = connus[t.id] else { connus[t.id] = t; continue }
                a.nature = t.nature; a.disques = t.disques; a.copies = t.copies; a.octets = t.octets
                a.annee = t.annee ?? a.annee; a.type = t.type?.nonVide ?? a.type; a.reference = t.reference
                if a.fiche == nil { a.genre = t.genre; a.nom = a.nomTrouve ?? t.nom; a.auteur = t.auteur; a.resume = t.resume; a.source = t.source; if !t.image.isEmpty { a.image = t.image } }
                connus[t.id] = a
            }
            if connus.count > presents.count + 5000 { connus = connus.filter { presents.contains($0.key) || $0.value.favori || $0.value.lance != nil } }
        }
        ecrire()
    }
    public func modifier(_ id: String, _ f: (inout Titre) -> Void) {
        noter(id, f); ecrire()
    }
    /// Comme `modifier`, sans écrire : pour de nombreux changements d'affilée, suivis d'un `enregistrer`.
    public func noter(_ id: String, _ f: (inout Titre) -> Void) { verrou.withLock { if var t = connus[id] { f(&t); connus[id] = t } } }
    public func enregistrer() { ecrire() }
    /// Associe un fichier téléchargé à sa fiche.
    public func associer(_ id: String, _ f: Fiche, nature: Nature, octets: Int64) {
        verrou.withLock {
            var t = connus[id] ?? Titre(id: id, nom: f.titre, genre: f.genre, nature: nature, disques: [id], octets: octets)
            t.nom = f.source == "Aminet" ? Noms.propre(f.titre) : f.titre; t.genre = f.genre; t.auteur = f.auteur; t.resume = f.resume; t.source = f.source; t.image = f.image; t.fiche = f.id; t.type = f.type; if f.annee > 0 { t.annee = f.annee }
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
