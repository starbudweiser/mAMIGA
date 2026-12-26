import Foundation
import SQLite3
import zlib

private let TEMPORAIRE = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// Catalogue local (SQLite + recherche plein texte). Une seule connexion, protégée par une file.
public final class Catalogue: @unchecked Sendable {
    private var db: OpaquePointer?
    private let file = DispatchQueue(label: "catalogue")
    public static let version = 5

    public init(_ u: URL) throws {
        if sqlite3_open_v2(u.path, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil) != SQLITE_OK || !saine() {
            sqlite3_close(db); db = nil                 // base abîmée : elle se reconstruit depuis les sources
            for s in ["", "-wal", "-shm"] { try? FileManager.default.removeItem(atPath: u.path + s) }
            guard sqlite3_open(u.path, &db) == SQLITE_OK else { throw ErreurAmiga("err.catalogue") }
        }
        try exec("PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL; PRAGMA temp_store=MEMORY; PRAGMA cache_size=-8000; PRAGMA trusted_schema=OFF")
        if entier("PRAGMA user_version") != Self.version {
            try exec("DROP TABLE IF EXISTS fiche; DROP TABLE IF EXISTS mots; DROP TABLE IF EXISTS source; PRAGMA user_version=\(Self.version)")
        }
        try exec("""
        CREATE TABLE IF NOT EXISTS fiche(n INTEGER PRIMARY KEY, id TEXT UNIQUE NOT NULL, titre TEXT NOT NULL, auteur TEXT NOT NULL, genre TEXT NOT NULL, rubrique TEXT NOT NULL,
          resume TEXT NOT NULL, source TEXT NOT NULL, octets INTEGER NOT NULL, droit TEXT NOT NULL, url TEXT NOT NULL, page TEXT NOT NULL, image TEXT NOT NULL, annee INTEGER NOT NULL, rang INTEGER NOT NULL, type TEXT NOT NULL DEFAULT '');
        CREATE INDEX IF NOT EXISTS i_genre ON fiche(genre, rang DESC, titre COLLATE NOCASE);
        CREATE INDEX IF NOT EXISTS i_rang ON fiche(rang DESC, titre COLLATE NOCASE);
        CREATE INDEX IF NOT EXISTS i_rubrique ON fiche(rubrique, rang DESC, titre COLLATE NOCASE);
        CREATE INDEX IF NOT EXISTS i_titre ON fiche(titre COLLATE NOCASE);
        CREATE INDEX IF NOT EXISTS i_source ON fiche(source);
        CREATE VIRTUAL TABLE IF NOT EXISTS mots USING fts5(titre, auteur, resume, content='', contentless_delete=1, tokenize='unicode61 remove_diacritics 2', prefix='2 3');
        CREATE TABLE IF NOT EXISTS source(nom TEXT PRIMARY KEY, date REAL NOT NULL, nombre INTEGER NOT NULL, etat TEXT NOT NULL);
        """)
    }
    deinit { sqlite3_close(db) }
    private func saine() -> Bool { texte("PRAGMA quick_check(1)") == "ok" }

    private func exec(_ s: String) throws {
        var e: UnsafeMutablePointer<CChar>?
        guard sqlite3_exec(db, s, nil, nil, &e) == SQLITE_OK else { let m = e.map { String(cString: $0) } ?? ""; sqlite3_free(e); throw ErreurAmiga("err.catalogue", m) }
    }
    private func requete<T>(_ s: String, _ args: [Any] = [], _ f: (OpaquePointer) -> T) -> [T] {
        var st: OpaquePointer?; guard sqlite3_prepare_v2(db, s, -1, &st, nil) == SQLITE_OK, let st else { return [] }
        defer { sqlite3_finalize(st) }
        for (i, a) in args.enumerated() {
            if let n = a as? Int { sqlite3_bind_int64(st, Int32(i + 1), Int64(n)) } else { sqlite3_bind_text(st, Int32(i + 1), "\(a)", -1, TEMPORAIRE) }
        }
        var r: [T] = []; while sqlite3_step(st) == SQLITE_ROW { r.append(f(st)) }; return r
    }
    private static func t(_ s: OpaquePointer, _ i: Int32) -> String { sqlite3_column_text(s, i).map { String(cString: $0) } ?? "" }
    private func entier(_ s: String, _ a: [Any] = []) -> Int { requete(s, a) { Int(sqlite3_column_int64($0, 0)) }.first ?? 0 }
    private func texte(_ s: String) -> String { requete(s) { Self.t($0, 0) }.first ?? "" }
    private static let colonnes = "f.id,f.titre,f.auteur,f.genre,f.rubrique,f.resume,f.source,f.octets,f.droit,f.url,f.page,f.image,f.annee,f.type"
    private static func fiche(_ s: OpaquePointer) -> Fiche {
        var f = Fiche(id: t(s, 0), titre: t(s, 1), auteur: t(s, 2), genre: Genre(rawValue: t(s, 3)) ?? .programme, rubrique: t(s, 4), resume: t(s, 5), source: t(s, 6),
              octets: sqlite3_column_int64(s, 7), droit: Droit(rawValue: t(s, 8)) ?? .libre, url: t(s, 9), page: t(s, 10), image: t(s, 11), annee: Int(sqlite3_column_int(s, 12)))
        f.type = t(s, 13); return f
    }

    /// Remplace toutes les fiches d'une source, en une transaction : une mise à jour interrompue ne laisse rien à moitié.
    public func remplacer(source: String, par fiches: [Fiche]) throws {
        try file.sync {
            try exec("BEGIN IMMEDIATE")
            do {
                try exec("DELETE FROM mots WHERE rowid IN (SELECT n FROM fiche WHERE source='\(source.replacingOccurrences(of: "'", with: "''"))')")
                _ = requete("DELETE FROM fiche WHERE source=?", [source]) { _ in }
                var a: OpaquePointer?, b: OpaquePointer?
                guard sqlite3_prepare_v2(db, "INSERT OR IGNORE INTO fiche(id,titre,auteur,genre,rubrique,resume,source,octets,droit,url,page,image,annee,rang,type) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)", -1, &a, nil) == SQLITE_OK,
                      sqlite3_prepare_v2(db, "INSERT INTO mots(rowid,titre,auteur,resume) VALUES(?,?,?,?)", -1, &b, nil) == SQLITE_OK else { throw ErreurAmiga("err.catalogue") }
                defer { sqlite3_finalize(a); sqlite3_finalize(b) }
                for f in fiches {
                    let c = [f.id, f.titre, f.auteur, f.genre.rawValue, f.rubrique, f.resume, f.source]
                    for (i, x) in c.enumerated() { sqlite3_bind_text(a, Int32(i + 1), x, -1, TEMPORAIRE) }
                    sqlite3_bind_int64(a, 8, f.octets)
                    for (i, x) in [f.droit.rawValue, f.url, f.page, f.image].enumerated() { sqlite3_bind_text(a, Int32(i + 9), x, -1, TEMPORAIRE) }
                    sqlite3_bind_int(a, 13, Int32(f.annee))
                    let rang = (f.source == "mAMIGA" || f.id.hasPrefix("aros:") || f.id.hasPrefix("shop:") ? 100_000 : 0) + f.votes * 4 + (f.image.isEmpty ? 0 : 20) + (f.url.isEmpty ? 0 : 30) + (f.titre.first?.isLetter == true ? 5 : 0)
                    sqlite3_bind_int(a, 14, Int32(rang)); sqlite3_bind_text(a, 15, Classement.type(f, Bible.commune), -1, TEMPORAIRE)
                    guard sqlite3_step(a) == SQLITE_DONE else { throw ErreurAmiga("err.catalogue") }
                    if sqlite3_changes(db) == 1 {
                        sqlite3_bind_int64(b, 1, sqlite3_last_insert_rowid(db))
                        sqlite3_bind_text(b, 2, f.titre, -1, TEMPORAIRE); sqlite3_bind_text(b, 3, f.auteur, -1, TEMPORAIRE); sqlite3_bind_text(b, 4, f.resume, -1, TEMPORAIRE)
                        guard sqlite3_step(b) == SQLITE_DONE else { throw ErreurAmiga("err.catalogue") }
                        sqlite3_reset(b)
                    }
                    sqlite3_reset(a)
                }
                let n = entier("SELECT COUNT(*) FROM fiche WHERE source=?", [source])
                _ = requete("INSERT OR REPLACE INTO source VALUES(?,\(Date().timeIntervalSince1970),?,'')", [source, n]) { _ in }
                try exec("COMMIT")
            } catch { try? exec("ROLLBACK"); throw error }
        }
    }
    public func echec(source: String, _ motif: String) { file.sync { _ = requete("UPDATE source SET etat=? WHERE nom=?", [motif, source]) { _ in } } }

    public struct Filtre: Sendable, Equatable { public var genre: Genre?, rubriques: [String], droit: Droit?, texte: String, masquees: [String], type = ""
        public init(genre: Genre? = nil, rubriques: [String] = [], droit: Droit? = nil, texte: String = "", masquees: [String] = [], type: String = "") { self.genre = genre; self.rubriques = rubriques; self.droit = droit; self.texte = texte; self.masquees = masquees; self.type = type } }

    /// Mots tapés → expression FTS5 sûre : chaque mot devient un préfixe entre guillemets.
    static func expression(_ s: String) -> String {
        s.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.prefix(8).map { "\"\($0)\"*" }.joined(separator: " ")
    }
    public func chercher(_ f: Filtre, depuis: Int = 0, nombre: Int = 200) -> [Fiche] {
        var ou: [String] = [], a: [Any] = []; let m = Self.expression(f.texte)
        if !f.texte.trimmingCharacters(in: .whitespaces).isEmpty, m.isEmpty { return [] }
        if !m.isEmpty { a.append(m) }
        if let g = f.genre { ou.append("f.genre=?"); a.append(g.rawValue) }
        if !f.rubriques.isEmpty { ou.append("f.rubrique IN (" + f.rubriques.map { _ in "?" }.joined(separator: ",") + ")"); a += f.rubriques }
        if !f.type.isEmpty { ou.append("f.type=?"); a.append(f.type == "?" ? "" : f.type) }
        if let d = f.droit { ou.append("f.droit=?"); a.append(d.rawValue); if d == .libre { ou.append("f.url<>''") } }
        if !f.masquees.isEmpty { ou.append("f.source NOT IN (" + f.masquees.map { _ in "?" }.joined(separator: ",") + ")"); a += f.masquees }
        // Un ou deux caractères : début du titre, la recherche plein texte trierait des dizaines de milliers de lignes.
        let court = !m.isEmpty && f.texte.trimmingCharacters(in: .whitespaces).count <= 2
        if court { a[0] = f.texte.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "[%_]", with: "", options: .regularExpression) + "%"; ou.insert("f.titre LIKE ?", at: 0) }
        let filtre = ou.isEmpty ? "" : ou.joined(separator: " AND ")
        let sql = m.isEmpty || court
            ? "SELECT \(Self.colonnes) FROM fiche f \(filtre.isEmpty ? "" : "WHERE " + filtre) ORDER BY f.rang DESC, f.titre COLLATE NOCASE LIMIT \(nombre) OFFSET \(depuis)"
            : "SELECT \(Self.colonnes) FROM (SELECT rowid AS r, bm25(mots,10,4,1) AS s FROM mots WHERE mots MATCH ? ORDER BY s LIMIT 5000) JOIN fiche f ON f.n=r \(filtre.isEmpty ? "" : "WHERE " + filtre) ORDER BY s - min(f.rang,2000)*0.004 LIMIT \(nombre) OFFSET \(depuis)"
        return file.sync { requete(sql, a, Self.fiche) }
    }
    public func fiche(_ id: String) -> Fiche? { file.sync { requete("SELECT \(Self.colonnes) FROM fiche f WHERE f.id=?", [id], Self.fiche).first } }
    /// Fiches d'une source, par nom simplifié, pour reconnaître un titre.
    public func noms(source: String) -> [String: Fiche] {
        let l = file.sync { requete("SELECT \(Self.colonnes) FROM fiche f WHERE f.source=? ORDER BY f.rang DESC", [source], Self.fiche) }
        return Dictionary(l.map { (Noms.cle($0.titre), $0) }, uniquingKeysWith: { a, _ in a })
    }
    /// Paquet d'Aminet portant ce nom de fichier, s'il n'y en a qu'un.
    public func aminet(_ fichier: String) -> Fiche? {
        let t = (fichier as NSString).deletingPathExtension.replacingOccurrences(of: "_", with: " ")
        let l = file.sync { requete("SELECT \(Self.colonnes) FROM fiche f WHERE f.titre=? COLLATE NOCASE AND f.source='Aminet' LIMIT 20", [t], Self.fiche) }.filter { ($0.id as NSString).lastPathComponent.caseInsensitiveCompare(fichier) == .orderedSame }
        return l.count == 1 ? l[0] : nil
    }
    /// Nombre de fiches par type.
    public func types(_ g: Genre) -> [String: Int] { file.sync { Dictionary(requete("SELECT CASE type WHEN '' THEN '?' ELSE type END,COUNT(*) FROM fiche WHERE genre=? GROUP BY type", [g.rawValue]) { (Self.t($0, 0), Int(sqlite3_column_int64($0, 1))) }, uniquingKeysWith: { a, _ in a }) } }
    public func comptes() -> [Genre: Int] {
        file.sync { Dictionary(requete("SELECT genre,COUNT(*) FROM fiche GROUP BY genre") { (Genre(rawValue: Self.t($0, 0)), Int(sqlite3_column_int64($0, 1))) }.compactMap { g, n in g.map { ($0, n) } }, uniquingKeysWith: +) }
    }
    public func compte(rubriques r: [String]) -> Int { file.sync { entier("SELECT COUNT(*) FROM fiche WHERE rubrique IN (" + r.map { _ in "?" }.joined(separator: ",") + ")", r) } }
    public struct EtatSource: Sendable, Identifiable, Equatable { public var id: String { nom }; public let nom: String, date: Date, nombre: Int, etat: String }
    public func sources() -> [EtatSource] { file.sync { requete("SELECT nom,date,nombre,etat FROM source") { EtatSource(nom: Self.t($0, 0), date: Date(timeIntervalSince1970: sqlite3_column_double($0, 1)), nombre: Int(sqlite3_column_int64($0, 2)), etat: Self.t($0, 3)) } } }
}

/// Lecture des sources publiques. Chaque fonction est pure : octets en entrée, fiches en sortie.
public enum Sources {
    static func genreAminet(_ d: String) -> Genre {
        switch d.split(separator: "/").first ?? "" {
        case "game": return .jeu
        case "demo": return .demo
        case "mods": return .musique
        case "pix": return .image
        default: return .programme
        }
    }
    static func taille(_ s: Substring) -> Int64 {
        guard let u = s.last, let n = Double(s.dropLast()) else { return Int64(s) ?? 0 }
        return Int64(n * (u == "G" ? 1_073_741_824 : u == "M" ? 1_048_576 : u == "K" ? 1024 : 1))
    }
    /// INDEX d'Aminet : « fichier  dossier  taille  âge  description », en Latin-1.
    public static func aminet(_ d: Data) -> [Fiche] {
        guard let t = String(data: d, encoding: .isoLatin1) else { return [] }
        var r: [Fiche] = []; r.reserveCapacity(90_000)
        t.enumerateLines { l, _ in
            guard !l.isEmpty, !l.hasPrefix("|") else { return }
            let c = l.split(separator: " ", maxSplits: 4, omittingEmptySubsequences: true)
            guard c.count >= 4, c[1].contains("/"), !c[0].contains("/"), !c[0].hasPrefix("."), !c[1].contains("..") else { return }
            let nom = String(c[0]), dossier = String(c[1]), chemin = dossier + "/" + nom
            let base = (nom as NSString).deletingPathExtension, resume = c.count > 4 ? String(c[4]).trimmingCharacters(in: .whitespaces) : ""
            guard let p = chemin.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else { return }
            let ext = (nom as NSString).pathExtension.lowercased()
            r.append(Fiche(id: "aminet:" + chemin, titre: base.replacingOccurrences(of: "_", with: " "), genre: genreAminet(dossier), rubrique: dossier, resume: resume, source: "Aminet",
                           octets: taille(c[2]), url: "https://aminet.net/" + p, page: "https://aminet.net/package/" + (p as NSString).deletingPathExtension, image: ["gif", "jpg", "png"].contains(ext) ? "https://aminet.net/" + p : ""))
        }
        return r
    }
    /// Fiche « .readme » d'Aminet : champs d'en-tête puis texte.
    public static func readme(_ d: Data) -> (champs: [String: String], texte: String) {
        let t = String(data: d.prefix(200_000), encoding: .utf8) ?? String(data: d.prefix(200_000), encoding: .isoLatin1) ?? ""
        var c: [String: String] = [:], corps: [Substring] = [], entete = true
        for l in t.replacingOccurrences(of: "\r", with: "").split(separator: "\n", omittingEmptySubsequences: false) {
            if entete, let i = l.firstIndex(of: ":"), l.distance(from: l.startIndex, to: i) < 16, !l.hasPrefix(" ") { c[l[..<i].lowercased()] = l[l.index(after: i)...].trimmingCharacters(in: .whitespaces) }
            else { if !l.trimmingCharacters(in: .whitespaces).isEmpty || !corps.isEmpty { entete = false; corps.append(l) } }
        }
        return (c, corps.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines))
    }
    /// Pages « all.html » de WHDLoad. `jeux` : sinon, démos.
    public static func whdload(_ d: Data, jeux: Bool) -> [Fiche] {
        guard let t = String(data: d, encoding: .isoLatin1) else { return [] }
        let dossier = jeux ? "games" : "demos"; var r: [Fiche] = []
        let motif = try! NSRegularExpression(pattern: #"<A HREF="([^"/]+)\.lha">([^<]*)</A></TD><TD><A HREF="[^"]*">Info</A></TD><TD[^>]*>(\d+)</TD><TD[^>]*>(\d{4})?[^<]*</TD>.*?name=[^>]*>([^<]*)</A>"#, options: [.caseInsensitive])
        for l in t.components(separatedBy: "<TR>") {
            let n = l as NSString; guard let m = motif.firstMatch(in: l, range: NSRange(location: 0, length: n.length)) else { continue }
            func g(_ i: Int) -> String { m.range(at: i).location == NSNotFound ? "" : n.substring(with: m.range(at: i)) }
            r.append(Fiche(id: "whdload:\(dossier)/\(g(1)):\(g(2))", titre: html(g(2)), genre: jeux ? .jeu : .demo, rubrique: "whdload/" + dossier, resume: "whdload.desc", source: "WHDLoad", octets: Int64(g(3)) ?? 0,
                           droit: .original, url: "https://www.whdload.de/\(dossier)/\(g(1)).lha", page: "https://www.whdload.de/\(dossier)/\(g(1)).html"))
        }
        return r
    }
    static func html(_ s: String) -> String {
        var t = s; for (a, b) in [("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#039;", "'"), ("&#39;", "'"), ("&nbsp;", " ")] { t = t.replacingOccurrences(of: a, with: b) }
        return t
    }
    /// Base Demozoo réduite, livrée avec l'appli puis mise à jour.
    public static func demozoo(_ d: Data) -> [Fiche] {
        guard let l = (try? JSONSerialization.jsonObject(with: d)) as? [[Any]] else { return [] }
        let sys = ["Amiga OCS/ECS", "Amiga AGA", "Amiga PPC/RTG"]
        return l.compactMap { x in
            guard x.count >= 9, let n = x[0] as? Int, let t = x[1] as? String, let a = x[2] as? String, let g = Genre(rawValue: x[3] as? String ?? ""), let ty = x[4] as? String, let u = x[7] as? String else { return nil }
            let p = x[6] as? Int ?? 0, url = u.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "%#?&=").union(.urlPathAllowed)) ?? ""
            var f = Fiche(id: "demozoo:\(n)", titre: t.trimmingCharacters(in: .whitespaces), auteur: a, genre: g, rubrique: "demozoo/" + (["ocs", "aga", "ppc"][min(2, max(0, p))]), resume: ty + ", " + sys[min(2, max(0, p))], source: "Demozoo",
                         droit: u.isEmpty ? .page : .libre, url: url, page: "https://demozoo.org/productions/\(n)/", image: x[8] as? String ?? "", annee: x[5] as? Int ?? 0)
            f.votes = x.count > 9 ? x[9] as? Int ?? 0 : 0; return f
        }
    }
    /// Flux itch.io : jeux gratuits étiquetés Amiga. Le téléchargement se fait sur la page de l'auteur, dans l'appli.
    public static func itch(_ d: Data) -> [Fiche] {
        final class Lecteur: NSObject, XMLParserDelegate {
            var r: [Fiche] = [], c: [String: String] = [:], nom = "", dedans = false
            func parser(_ p: XMLParser, didStartElement e: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String]) { nom = e; if e == "item" { dedans = true; c = [:] } }
            func parser(_ p: XMLParser, foundCharacters s: String) { if dedans { c[nom, default: ""] += s } }
            func parser(_ p: XMLParser, foundCDATA b: Data) { if dedans { c[nom, default: ""] += String(decoding: b, as: UTF8.self) } }
            func parser(_ p: XMLParser, didEndElement e: String, namespaceURI: String?, qualifiedName: String?) {
                nom = ""; guard e == "item" else { return }; dedans = false
                guard let l = c["link"], let u = URL(string: l), u.scheme == "https", let h = u.host, h.hasSuffix(".itch.io"), let t = c["plainTitle"] else { return }
                let desc = (c["description"] ?? "").replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
                let im = c["imageurl"] ?? ""
                r.append(Fiche(id: "itch:" + l, titre: Sources.html(t).trimmingCharacters(in: .whitespaces), auteur: h.replacingOccurrences(of: ".itch.io", with: ""), genre: .jeu, rubrique: "itch", resume: Sources.html(desc), source: "itch.io", droit: .page, page: l, image: im.hasPrefix("https://img.itch.zone/") ? im : ""))
            }
        }
        let l = Lecteur(), p = XMLParser(data: d); p.shouldResolveExternalEntities = false; p.delegate = l; p.parse(); return l.r
    }
    public static func gunzip(_ d: Data, max: Int = 256 << 20) -> Data? {
        guard d.starts(with: [0x1f, 0x8b]) else { return d }
        var z = z_stream(); guard inflateInit2_(&z, 47, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK else { return nil }
        defer { inflateEnd(&z) }
        var o = Data(), b = [UInt8](repeating: 0, count: 1 << 18)
        return d.withUnsafeBytes { (p: UnsafeRawBufferPointer) -> Data? in
            z.next_in = UnsafeMutablePointer(mutating: p.bindMemory(to: UInt8.self).baseAddress!); z.avail_in = uInt(d.count)
            while true {
                let s = b.withUnsafeMutableBufferPointer { q -> Int32 in z.next_out = q.baseAddress; z.avail_out = uInt(q.count); return inflate(&z, Z_NO_FLUSH) }
                o.append(contentsOf: b[0..<(b.count - Int(z.avail_out))])
                if o.count > max { return nil }
                if s == Z_STREAM_END { return o }
                if s != Z_OK { return nil }
            }
        }
    }
}
