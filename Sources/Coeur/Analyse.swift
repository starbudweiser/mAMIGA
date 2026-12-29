import Foundation

public struct RomConnue: Codable, Sendable, Hashable {
    public let crc: UInt32, nom: String, version: String, modeles: [String], octets: Int, type: String
}
/// Une ROM trouvée dans le dossier (chemin relatif, éventuellement dans une archive).
public struct RomTrouvee: Codable, Sendable, Hashable, Identifiable {
    public var id: String { chemin }
    public let chemin: String, crc: UInt32, nom: String, version: String, modeles: [String], type: String
}
public struct Ecarte: Codable, Sendable, Hashable { public let chemin: String, motif: String }

/// Suit un fichier rangé ailleurs dans le dossier Amiga.
public enum Deplacement {
    /// Le même identifiant, au nouvel emplacement de son fichier ; inchangé si le fichier n'a pas bougé.
    public static func suivre(_ id: String, _ m: [String: String]) -> String {
        let f = String(id.prefix { $0 != "!" }); return m[f].map { $0 + id.dropFirst(f.count) } ?? id
    }
}

/// Identifiant d'un fichier : son chemin relatif, puis « ! » et le chemin dans l'archive. Un vrai « ! » dans un nom est codé.
public enum Chemin {
    static let code = "\u{F021}"
    public static func coder(_ s: String) -> String { s.replacingOccurrences(of: "!", with: code) }
    public static func clair(_ s: String) -> String { s.replacingOccurrences(of: code, with: "!") }
    /// Fichier du dossier, sans la partie dans l'archive.
    public static func fichier(_ id: String) -> String { clair(id.components(separatedBy: "!").first!) }
    public static func membre(_ id: String) -> String { clair(id.components(separatedBy: "!").last!) }
}
public enum Reconnaissance {
    static let tete = 32_780
    /// Le contenu décide ; l'extension ne tranche que ce que le contenu ne dit pas.
    public static func nature(_ d: Data, octets n: Int64, nom: String) -> Nature? {
        let e = (nom as NSString).pathExtension.lowercased()
        func a(_ s: String, _ o: Int = 0) -> Bool { d.count >= o + s.utf8.count && d[d.startIndex + o..<d.startIndex + o + s.utf8.count].elementsEqual(s.utf8) }
        func o(_ x: [UInt8]) -> Bool { d.starts(with: x) }
        if o([0x50, 0x4b, 3, 4]) { return .zip }
        if o([0x1f, 0x8b]) { return .gzip }
        if d.count > 7, a("-", 2), a("-", 6), a("lh", 3) || a("lz", 3) { return .lha }
        if o([0x37, 0x7a, 0xbc, 0xaf, 0x27, 0x1c]) { return .sept }
        if a("Rar!") { return .rar }
        if a("DMS!") || a("CAPS") || a("UAE--ADF") || a("UAE-1ADF") || a("SCP") && e == "scp" { return .disquette }
        if a("MComprHD") || a("CD001", 32_769) || ["cue", "nrg", "ccd", "mds"].contains(e) { return .cd }
        if a("RDSK") { return .disqueDur }
        if (n == 901_120 || n == 1_802_240 || (n > 901_120 && n < 1_100_000 && n % 11_264 == 0)), a("DOS") || e == "adf" { return .disquette }
        if a("DOS"), n > 1_802_240 { return .disqueDur }
        if e == "hdf" && n > 512 { return .disqueDur }
        if a("%PDF-") { return .document }
        if ["mp4", "m4v", "mov"].contains(e), a("ftyp", 4) { return .video }
        if a("AMIROMTYPE1") { return .rom }
        if [262_144, 524_288, 1_048_576].contains(n), o([0x11, 0x11]) || o([0x11, 0x14]) || o([0x11, 0x16]) || ["rom", "a500", "a600", "a1200", "a3000", "a4000", "cd32", "bin"].contains(e) { return .rom }
        if o([0, 0, 3, 0xf3]) { return .programme }
        if d.count >= 1084, ["M.K.", "M!K!", "FLT4", "4CHN", "6CHN", "8CHN"].contains(where: { a($0, 1080) }) || a("MMD") || a("Extended Module:") { return .musique }
        if a("FORM"), a("ILBM", 8) { return .image }
        if e == "iso" { return .cd }
        return nil
    }
    /// « Jeu (1990)(Disk 1 of 2).adf » : nom du titre et numéro de disquette.
    /// `cle` : même titre, même édition ; `copie` : ses étiquettes entre crochets, qui distinguent deux copies.
    public static func disque(_ nom: String) -> (titre: String, numero: Int, cle: String, copie: String, marque: Bool) {
        let base = (nom as NSString).deletingPathExtension
        var numero = 1
        func rendre(_ t: String, _ m: Bool) -> (titre: String, numero: Int, cle: String, copie: String, marque: Bool) {
            let crochets = #"\[[^\]]*\]"#; var c = "", r = t.startIndex..<t.endIndex
            while let x = t.range(of: crochets, options: .regularExpression, range: r) { c += t[x]; r = x.upperBound..<t.endIndex }
            let k = t.replacingOccurrences(of: crochets, with: "", options: .regularExpression).replacingOccurrences(of: #"[\s_]+"#, with: " ", options: .regularExpression)
            return (propre(t), max(1, numero), k.trimmingCharacters(in: .whitespaces).lowercased(), c.lowercased(), m)
        }
        for motif in [#"(?i)[\s_\-\(\[]*(?:disk|disc|disquette|disque|side|part|dsk)[\s_\-]*([0-9]{1,2}|[a-h])(?:\s*(?:of|sur|/|-)\s*[0-9]{1,2})?[\)\]]?"#, #"(?i)[_\-\s]d([0-9]{1,2})$"#] {
            guard let r = base.range(of: motif, options: .regularExpression) else { continue }
            let t = String(base[r]).lowercased()
            if let c = t.range(of: "[0-9]{1,2}", options: .regularExpression) ?? t.range(of: "(?<![a-z])[a-h](?![a-z])", options: .regularExpression) {
                let v = String(t[c]); numero = Int(v) ?? Int(v.unicodeScalars.first!.value) - 96
            }
            var titre = base, zone = r
            // « (Disk 8 of 8)(Boot) » : l'étiquette de la disquette ne fait pas partie du titre.
            if t.contains(" of "), let e = base.range(of: #"^\s*\([^)]*\)"#, options: .regularExpression, range: r.upperBound..<base.endIndex) { zone = r.lowerBound..<e.upperBound }
            titre.removeSubrange(zone)
            return rendre(titre, true)
        }
        return rendre(base, false)
    }
    /// Étiquette d'une disquette d'un lot : « (Disk 8 of 8)(Boot) » → « boot ».
    public static func etiquette(_ nom: String) -> String {
        guard let r = nom.range(of: #"(?i)\(dis[kc] \d+ of \d+\)\s*\([^)]*\)"#, options: .regularExpression), let p = nom[r].range(of: "(", options: .backwards) else { return "" }
        return nom[r][p.upperBound...].dropLast().trimmingCharacters(in: .whitespaces).lowercased()
    }
    /// Numéro sous lequel le jeu réclame cette disquette : celui de l'étiquette s'il y en a un, sinon son rang.
    public static func demande(_ chemin: String) -> Int {
        let nom = (Chemin.membre(chemin) as NSString).lastPathComponent, e = etiquette(nom)
        if let n = Int(e) ?? e.range(of: #"^(?:game |data )?dis[kc] (\d+)$"#, options: .regularExpression).flatMap({ Int(e[$0].filter(\.isNumber)) }) { return n }
        return disque(nom).numero
    }
    /// Retire étiquettes entre parenthèses et soulignés.
    public static func propre(_ s: String) -> String {
        var t = s.replacingOccurrences(of: #"\s*[\(\[][^\)\]]*[\)\]]"#, with: "", options: .regularExpression).replacingOccurrences(of: "_", with: " ")
        t = t.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: CharacterSet(charactersIn: " -.,"))
        return t.isEmpty ? s : t
    }
}

/// Parcourt le dossier Amiga, sous-dossiers et archives comprises. Lecture seule : rien n'est déplacé, renommé ni supprimé.
public final class Analyseur: @unchecked Sendable {
    public struct Trouvaille: Codable, Sendable, Hashable { var chemin: String, nature: Nature, octets: Int64, crc: UInt32, support: String? = nil, donnees: String? = nil }
    struct Vu: Codable, Sendable { var octets: Int64, date: Double, trouvailles: [Trouvaille], roms: [RomTrouvee], ecartes: [Ecarte]
        func deplace(_ a: String, _ b: String) -> Vu {
            let m = [a: b]; var v = self
            for i in v.trouvailles.indices { v.trouvailles[i].chemin = Deplacement.suivre(v.trouvailles[i].chemin, m); v.trouvailles[i].donnees = v.trouvailles[i].donnees.map { ($0 as NSString).lastPathComponent }.map { n in let d = (v.trouvailles[i].chemin as NSString).deletingLastPathComponent; return d.isEmpty || v.trouvailles[i].chemin.contains("!") ? v.trouvailles[i].donnees! : d + "/" + n } }
            v.roms = v.roms.map { RomTrouvee(chemin: Deplacement.suivre($0.chemin, m), crc: $0.crc, nom: $0.nom, version: $0.version, modeles: $0.modeles, type: $0.type) }
            v.ecartes = v.ecartes.map { Ecarte(chemin: Deplacement.suivre($0.chemin, m), motif: $0.motif) }; return v
        }
    }
    public struct Bilan: Sendable { public var titres: [Titre] = [], roms: [RomTrouvee] = [], ecartes: [Ecarte] = [], lus = 0, relus = 0
        /// Fichiers déplacés depuis la dernière analyse : ancien chemin, nouveau chemin.
        public var deplaces: [String: String] = [:] }
    let racine: URL, dossiers: Dossiers, roms: [UInt32: RomConnue], archives: Bool
    private var cache: [String: Vu] = [:]
    private let verrou = NSLock()
    private var arret = false

    /// À changer quand la reconnaissance change : tout est alors relu.
    private static let regles = "#7"
    public init(racine: URL, dossiers: Dossiers, roms: [RomConnue], archives: Bool = true) {
        self.racine = racine; self.dossiers = dossiers; self.archives = archives
        self.roms = Dictionary(roms.map { ($0.crc, $0) }, uniquingKeysWith: { a, _ in a })
        if let d = try? Data(contentsOf: dossiers.index), let c = try? JSONDecoder().decode([String: [String: Vu]].self, from: d) { cache = c[self.racine.path + Self.regles] ?? [:] }
    }
    public func annuler() { verrou.withLock { arret = true } }
    private var annule: Bool { verrou.withLock { arret } }

    public func analyser(progres: @escaping @Sendable (Int, Int) -> Void = { _, _ in }) throws -> Bilan {
        let cles: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey, .isPackageKey]
        guard (try? racine.checkResourceIsReachable()) == true, let e = FileManager.default.enumerator(atPath: racine.path) else { throw ErreurAmiga("err.dossier.absent") }
        var fichiers: [(String, URL, Int64, Double)] = []
        // Chemins relatifs, donc insensibles à la façon dont macOS écrit la racine (/var ou /private/var). Les liens ne sont pas suivis.
        while let rel = e.nextObject() as? String {
            if annule { throw CancellationError() }
            let nom = (rel as NSString).lastPathComponent, u = racine.appendingPathComponent(rel)
            // Sur un simple fichier (.DS_Store), skipDescendants sauterait la fin du dossier parent.
            if nom.hasPrefix(".") { if e.fileAttributes?[.type] as? FileAttributeType == .typeDirectory { e.skipDescendants() }; continue }
            guard let v = try? u.resourceValues(forKeys: cles) else { continue }
            if v.isPackage == true { e.skipDescendants(); continue }
            guard v.isRegularFile == true, v.isSymbolicLink != true, !nom.hasSuffix(".part") else { continue }
            fichiers.append((rel, u, Int64(v.fileSize ?? 0), v.contentModificationDate?.timeIntervalSince1970 ?? 0))
        }
        var b = Bilan(); b.lus = fichiers.count
        let ancien = cache; var neuf: [String: Vu] = [:]; var fait = 0
        let total = fichiers.count
        // Un fichier rangé ailleurs garde son nom, sa taille et sa date : il est reconnu sans être relu, et ses réglages le suivent.
        func signe(_ rel: String, _ v: Vu) -> String { "\((rel as NSString).lastPathComponent)|\(v.octets)|\(v.date)" }
        let ici = Set(fichiers.map(\.0)); var partis: [String: [String]] = [:], suivis: [String: String] = [:]
        for (rel, v) in ancien where !ici.contains(rel) { partis[signe(rel, v), default: []].append(rel) }
        if !partis.isEmpty { for (rel, _, n, d) in fichiers where ancien[rel] == nil { if let l = partis[signe(rel, Vu(octets: n, date: d, trouvailles: [], roms: [], ecartes: []))], l.count == 1 { suivis[rel] = l[0] } } }
        // Deux fichiers neufs ne peuvent pas venir du même ancien : ce serait une copie.
        var fois: [String: Int] = [:]; for o in suivis.values { fois[o, default: 0] += 1 }; suivis = suivis.filter { fois[$0.value] == 1 }
        for (n, o) in suivis { b.deplaces[Chemin.coder(o)] = Chemin.coder(n) }
        // Un disque dur Amiga change de date en servant : à nom et taille uniques, ses réglages le suivent, mais il est relu.
        func proche(_ rel: String, _ n: Int64) -> String { "\((rel as NSString).lastPathComponent)|\(n)" }
        let pris = Set(suivis.values); var restes: [String: [String]] = [:], nouveaux: [String: [String]] = [:]
        for (rel, v) in ancien where !ici.contains(rel) && !pris.contains(rel) { restes[proche(rel, v.octets), default: []].append(rel) }
        if !restes.isEmpty { for (rel, _, n, _) in fichiers where ancien[rel] == nil && suivis[rel] == nil { nouveaux[proche(rel, n), default: []].append(rel) } }
        for (k, l) in nouveaux where l.count == 1 { if let o = restes[k], o.count == 1 { b.deplaces[Chemin.coder(o[0])] = Chemin.coder(l[0]) } }
        let trajets = suivis
        DispatchQueue.concurrentPerform(iterations: min(4, max(1, total))) { fil in
            var i = fil
            while i < total {
                if annule { return }
                let (rel, u, n, date) = fichiers[i]
                var vu: Vu
                if let a = ancien[rel], a.octets == n, a.date == date { vu = a }
                else if let o = trajets[rel], let a = ancien[o] { vu = a.deplace(Chemin.coder(o), Chemin.coder(rel)) }
                else {
                    vu = Vu(octets: n, date: date, trouvailles: [], roms: [], ecartes: [])
                    autoreleasepool { lire(u, Chemin.coder(rel), n, 0, &vu) }
                    verrou.withLock { b.relus += 1 }
                }
                let k = verrou.withLock { neuf[rel] = vu; fait += 1; return fait }
                if k % 25 == 0 || k == total { progres(k, total) }
                i += 4
            }
        }
        if annule { throw CancellationError() }
        cache = neuf
        if b.relus > 0 || !b.deplaces.isEmpty || neuf.count != ancien.count { ranger() }
        let ordre = neuf.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        for k in ordre { b.roms += neuf[k]!.roms; b.ecartes += neuf[k]!.ecartes }
        // La même ROM rangée en plusieurs exemplaires ne compte qu'une fois.
        var vues = Set<UInt32>(); b.roms = b.roms.filter { $0.type == "INCONNUE" || vues.insert($0.crc).inserted }
        // Un fichier posé tel quel l'emporte sur sa copie dans une archive.
        let tout = ordre.flatMap { neuf[$0]!.trouvailles }
        b.titres = Self.grouper(tout.filter { !$0.chemin.contains("!") } + tout.filter { $0.chemin.contains("!") }, dates: neuf.mapValues { $0.date })
        return b
    }
    private func ranger() {
        guard let d = try? JSONEncoder().encode([racine.path + Self.regles: cache]) else { return }
        try? d.write(to: dossiers.index, options: .atomic)
    }

    private func lire(_ u: URL, _ rel: String, _ n: Int64, _ prof: Int, _ v: inout Vu) {
        guard n > 0, let h = try? FileHandle(forReadingFrom: u) else { if n > 0 { v.ecartes.append(Ecarte(chemin: rel, motif: "illisible")) }; return }
        defer { try? h.close() }
        let tete = (try? h.read(upToCount: Reconnaissance.tete)) ?? Data()
        let nom = (Chemin.membre(rel) as NSString).lastPathComponent
        guard let nature = Reconnaissance.nature(tete, octets: n, nom: nom) else { return }
        func crc() -> UInt32 { n < 64 << 20 ? ((try? Data(contentsOf: u, options: .mappedIfSafe))?.empreinte ?? 0) : tete.empreinte ^ UInt32(truncatingIfNeeded: n) }
        // Disquette Kickstart d'un Amiga 1000 ou 3000 : elle charge le système, ce n'est pas un titre.
        if nature == .disquette, tete.starts(with: Data("KICK".utf8)) { return }
        if nature == .rom { return ajouterRom(rel, nom, crc(), n, &v) }
        guard nature.archive else {
            if n == 262_144 || n == 524_288, let r = roms[crc()] { v.roms.append(rom(rel, r)); return }
            // Un programme isolé ne devient un titre que s'il est rangé comme tel ; la musique et les images, toujours.
            var x = Trouvaille(chemin: rel, nature: nature, octets: n, crc: crc())
            if nature == .cd, nom.lowercased().hasSuffix(".cue"), let f = Pistes.fichiers(u).first { x.donnees = (rel as NSString).deletingLastPathComponent.isEmpty ? Chemin.coder(f) : (rel as NSString).deletingLastPathComponent + "/" + Chemin.coder(f) }
            v.trouvailles.append(x); return
        }
        guard archives else { return }
        if prof >= Archives.profondeur { v.ecartes.append(Ecarte(chemin: rel, motif: "imbrique")); return }
        do {
            if nature == .gzip {
                let t = try dossiers.neuf(); defer { try? FileManager.default.removeItem(at: t) }
                let f = t.appendingPathComponent("contenu"); try Archives.gunzip(u, vers: f)
                let interieur = nom.lowercased().hasSuffix(".adz") ? "disque.adf" : nom.lowercased().hasSuffix(".hdz") ? "disque.hdf" : (nom as NSString).deletingPathExtension
                var w = Vu(octets: 0, date: 0, trouvailles: [], roms: [], ecartes: [])
                lire(f, rel + "!" + Chemin.coder(interieur), Int64((try f.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0), prof + 1, &w)
                v.trouvailles += w.trouvailles; v.roms += w.roms; v.ecartes += w.ecartes; return
            }
            let m = try Archives.membres(u).filter { !$0.nom.hasPrefix("__MACOSX") && !($0.nom as NSString).lastPathComponent.hasPrefix("._") }
            if m.isEmpty { return }
            // Archive de titre : programme installé ou WHDLoad. On la garde entière.
            let ext = m.map { ($0.nom as NSString).pathExtension.lowercased() }
            if ext.contains("slave") { v.trouvailles.append(Trouvaille(chemin: rel, nature: .lha, octets: n, crc: crc(), support: "WHDLoad")); return }
            // Image de CD : la liste et les premiers secteurs suffisent. Déplier des centaines de Mo ne dirait rien de plus.
            if let p = Pistes.principal(m) {
                let d = m.filter { ["iso", "bin", "img"].contains(($0.nom as NSString).pathExtension.lowercased()) }.max { $0.octets < $1.octets } ?? p
                let t = (try? Archives.tete(d.nom, de: u, octets: Reconnaissance.tete)) ?? Data()
                v.trouvailles.append(Trouvaille(chemin: rel + "!" + Chemin.coder(p.nom), nature: .cd, octets: m.reduce(0) { $0 + $1.octets }, crc: t.isEmpty ? 0 : t.empreinte ^ UInt32(truncatingIfNeeded: d.octets))); return
            }
            let interessants = m.enumerated().filter { ["adf", "adz", "dms", "ipf", "hdf", "hdz", "rom", "iso", "cue", "chd", "zip", "lha", "lzh", "7z", "rar", "gz", "bin", "a500", "a600", "a1200", "a4000"].contains(ext[$0.offset]) || [262_144, 524_288].contains($0.element.octets) }
            let disquettes = interessants.filter { ["adf", "adz", "dms", "ipf", "hdf", "hdz", "rom", "iso", "cue", "chd", "a500", "a600", "a1200", "a4000"].contains(ext[$0.offset]) || [262_144, 524_288].contains($0.element.octets) && ["", "bin"].contains(ext[$0.offset]) }
            let imbriquees = interessants.filter { ["zip", "lha", "lzh", "7z", "rar", "gz"].contains(ext[$0.offset]) }
            // Un paquet Aminet peut contenir des archives annexes : on n'y entre que s'il n'y a rien d'autre à lancer.
            let ouvrir = disquettes.isEmpty ? (imbriquees.count == m.count || m.count <= imbriquees.count + 3 ? imbriquees : []) : disquettes
            guard !ouvrir.isEmpty, ouvrir.count <= 400 else { v.trouvailles.append(Trouvaille(chemin: rel, nature: nature, octets: n, crc: crc())); return }
            let t = try dossiers.neuf(); defer { try? FileManager.default.removeItem(at: t) }
            // Un ZIP n'est ouvert que pour les fichiers utiles ; les autres formats sont dépliés d'un coup.
            if let z = Zip(u) {
                for (k, x) in ouvrir.enumerated() {
                    guard let e = z.entrees.first(where: { $0.nom == x.element.nom }) else { continue }; let f = t.appendingPathComponent("\(k)"); defer { try? FileManager.default.removeItem(at: f) }
                    try Archives.placeLibre(e.octets, pour: t); try z.extraire(e, vers: f); lire(f, rel + "!" + Chemin.coder(e.nom), e.octets, prof + 1, &v)
                }
                return
            }
            try Archives.extraire(u, vers: t)
            for (_, x) in ouvrir {
                let f = t.appendingPathComponent(x.nom)
                guard f.standardizedFileURL.path.hasPrefix(t.standardizedFileURL.path + "/"), FileManager.default.fileExists(atPath: f.path) else { continue }
                lire(f, rel + "!" + Chemin.coder(x.nom), x.octets, prof + 1, &v)
            }
        } catch let e as ErreurAmiga { v.ecartes.append(Ecarte(chemin: rel, motif: e.cle == "err.archive.grosse" ? "grosse" : e.detail.localizedCaseInsensitiveContains("passphrase") || e.detail.localizedCaseInsensitiveContains("encrypt") ? "protegee" : "illisible"))
        } catch { v.ecartes.append(Ecarte(chemin: rel, motif: "illisible")) }
    }
    private func rom(_ c: String, _ r: RomConnue) -> RomTrouvee { RomTrouvee(chemin: c, crc: r.crc, nom: r.nom, version: r.version, modeles: r.modeles, type: r.type) }
    private func ajouterRom(_ c: String, _ nom: String, _ crc: UInt32, _ n: Int64, _ v: inout Vu) {
        if let r = roms[crc] { v.roms.append(rom(c, r)) }
        else if nom.lowercased().hasPrefix("aros-") { v.roms.append(RomTrouvee(chemin: c, crc: crc, nom: "AROS", version: "", modeles: [], type: nom.lowercased().contains("ext") ? "AROSEXT" : "AROS")) }
        else if !nom.lowercased().hasSuffix(".bin") { v.roms.append(RomTrouvee(chemin: c, crc: crc, nom: nom, version: "", modeles: [], type: "INCONNUE")) }
    }

    /// Copie la plus sûre d'abord : vérifiée, sans étiquette, autre copie, modifiée, abîmée (étiquettes TOSEC).
    static func rang(_ etiquettes: String) -> Int {
        let l = etiquettes.lowercased().components(separatedBy: "[").dropFirst().map { String($0.prefix { $0 != "]" }) }
        return l.reduce(0) { n, e in
            if e == "!" { return n - 1 }
            switch e.first { case "b", "v": return n + 100; case "u": return n + 50; case "a": return n + 1; case "o": return n + 3; default: return n + 5 }
        }
    }
    /// « ark1.adf » et « ark2.adf » dans la même archive : un seul jeu, même si rien ne dit « disk ».
    static func series(_ l: [Trouvaille]) -> [String: (cle: String, numero: Int)] {
        // Le dernier numéro du nom, ou « 1 of 4 », « 1-4 ».
        let motifs = [#"^(.*?)[\s_\-\.]*(\d{1,2}|[a-h])$"#, #"^(.*?)[\s_\-\.]*(\d{1,2})\s*(?:of|-)\s*\d{1,2}$"#].map { try! NSRegularExpression(pattern: $0, options: .caseInsensitive) }; var r: [String: (cle: String, numero: Int)] = [:]
        for (archive, m) in Dictionary(grouping: l.filter { $0.nature == .disquette && $0.chemin.contains("!") }, by: { Chemin.fichier($0.chemin) }) where m.count > 1 { for motif in motifs {
            var g: [String: [(String, String)]] = [:]
            for t in m {
                let f = (Chemin.membre(t.chemin) as NSString).lastPathComponent, n = (f as NSString).deletingPathExtension
                guard r[t.chemin] == nil, DisqueSysteme(f) == nil, !Reconnaissance.disque(f).marque, let x = motif.firstMatch(in: n, range: NSRange(n.startIndex..., in: n)), let a = Range(x.range(at: 1), in: n), let b = Range(x.range(at: 2), in: n) else { continue }
                g[n[a].lowercased(), default: []].append((t.chemin, n[b].lowercased()))
            }
            for (prefixe, v) in g where v.count > 1 {
                var n = v.map { Int($0.1) ?? Int($0.1.unicodeScalars.first!.value) - 96 }
                if let bas = n.min(), bas > 9, Set(n.map { $0 / 10 }).count == 1 { n = n.map { $0 % 10 } }        // « elvira21 », « elvira26 »
                guard let bas = n.min(), bas <= 1, Set(n).count == n.count else { continue }
                for (i, x) in v.enumerated() { r[x.0] = (archive + "|" + prefixe, n[i] + (bas == 0 ? 1 : 0)) }
            }
        } }
        return r
    }
    /// Réunit les disquettes d'un même titre, copie par copie, et écarte les doublons exacts.
    static func grouper(_ l: [Trouvaille], dates: [String: Double]) -> [Titre] {
        struct Place { var t: Trouvaille, k: String, copie: String, num: Int, plusieurs: Bool, empreinte: UInt64 }
        var places: [Place] = [], groupes: [String: [String: [Int: Trouvaille]]] = [:], ordre: [String] = []
        // La feuille .cue représente son CD : le fichier de données ne fait pas un second titre.
        let lies = Dictionary(l.compactMap { t in t.donnees.map { ($0.lowercased(), t.chemin) } }, uniquingKeysWith: { a, _ in a }), parDonnees = Dictionary(l.filter { $0.nature == .cd }.map { ($0.chemin.lowercased(), $0) }, uniquingKeysWith: { a, _ in a })
        let suites = series(l)
        for var t in l {
            if t.nature == .cd, lies[t.chemin.lowercased()] != nil { continue }
            if let d = t.donnees.flatMap({ parDonnees[$0.lowercased()] }) { t.octets += d.octets; t.crc = d.crc }
            let nom = (Chemin.membre(t.chemin) as NSString).lastPathComponent
            var k = "x|" + t.chemin, copie = "", num = 1, plusieurs = false
            if t.nature == .disquette, let w = DisqueSysteme(nom) {
                num = w.role; plusieurs = true; copie = nom.lowercased().components(separatedBy: "[").dropFirst().map { "[" + $0 }.joined() + (nom.lowercased().hasPrefix("amiga-os") ? "[x]" : ""); k = "s|" + w.nom
            } else if let s = suites[t.chemin] {
                num = s.numero; plusieurs = true; k = "a|" + s.cle
            } else if t.nature == .disquette {
                let d = Reconnaissance.disque(nom); num = d.numero; plusieurs = d.marque
                copie = d.copie; k = "d|" + (t.chemin.components(separatedBy: "!").first! as NSString).deletingLastPathComponent + "|" + d.cle
            } else if t.nature == .cd, (nom as NSString).pathExtension.lowercased() == "iso" || nom.lowercased().hasSuffix(".cue") {
                k = "c|" + (t.chemin as NSString).deletingPathExtension
            }
            places.append(Place(t: t, k: k, copie: copie, num: num, plusieurs: plusieurs, empreinte: t.crc == 0 ? 0 : UInt64(t.crc) << 32 | UInt64(truncatingIfNeeded: t.octets & 0xffff_ffff)))
        }
        // Un doublon exact disparaît, mais un jeu de disquettes reste entier : il ne part que si un autre jeu contient toutes les siennes.
        var lots: [String: Set<UInt64>] = [:], rangs: [String: Int] = [:], connus: [UInt64: [String]] = [:], partis = Set<String>()
        for (i, p) in places.enumerated() where p.plusieurs && !p.k.hasPrefix("s|") { lots[p.k, default: []].insert(p.empreinte); if rangs[p.k] == nil { rangs[p.k] = i } }
        for (k, e) in lots.sorted(by: { $0.value.count != $1.value.count ? $0.value.count > $1.value.count : rangs[$0.key]! < rangs[$1.key]! }) {
            if !e.contains(0), let x = e.first, connus[x, default: []].contains(where: { e.isSubset(of: lots[$0]!) }) { partis.insert(k) } else { for x in e where x != 0 { connus[x, default: []].append(k) } }
        }
        var vus = Set<UInt64>()
        for var p in places {
            if p.plusieurs { if partis.contains(p.k) { continue } } else if p.empreinte != 0, connus[p.empreinte] != nil || !vus.insert(p.empreinte).inserted { continue }
            if groupes[p.k] == nil { ordre.append(p.k); groupes[p.k] = [:] }
            while groupes[p.k]![p.copie]?[p.num] != nil { p.copie += "+" }
            groupes[p.k]![p.copie, default: [:]][p.num] = p.t
        }
        return ordre.map { k in
            let g = groupes[k]!, total = g.values.flatMap(\.keys).max() ?? 1
            let tri = g.keys.sorted { rang($0) != rang($1) ? rang($0) < rang($1) : $0.localizedStandardCompare($1) == .orderedAscending }
            // Une disquette absente d'une copie est prise dans la meilleure des autres.
            var jeux: [[Trouvaille]] = []
            for c in tri { let j = (1...max(1, total)).compactMap { n in g[c]![n] ?? tri.lazy.compactMap { g[$0]![n] }.first }; if !jeux.contains(j) { jeux.append(j) } }
            let premier = jeux[0][0]
            // La disquette de démarrage passe devant, quel que soit son numéro.
            jeux = jeux.map { j in guard j.count > 1, let i = j.firstIndex(where: { Reconnaissance.etiquette((Chemin.membre($0.chemin) as NSString).lastPathComponent).range(of: #"\bboot|^start"#, options: .regularExpression) != nil }), i > 0 else { return j }; return [j[i]] + j[..<i] + j[(i + 1)...] }
            let j = jeux[0], p = premier, externe = Chemin.fichier(p.chemin), fichier = (Chemin.membre(p.chemin) as NSString).lastPathComponent
            let generique = suites[p.chemin] != nil || fichier.hasPrefix("disque.") || fichier.count < 5 || p.nature == .cd && p.chemin.contains("!")
            let nomFichier = generique ? (externe as NSString).lastPathComponent : fichier
            var nom = p.nature == .disquette ? Reconnaissance.disque(nomFichier).titre : Reconnaissance.propre((nomFichier as NSString).deletingPathExtension)
            if p.nature == .musique, nomFichier.lowercased().hasPrefix("mod.") { nom = Reconnaissance.propre(String(nomFichier.dropFirst(4))) }
            let w = p.nature == .disquette || p.nature == .disqueDur ? DisqueSysteme(fichier) : nil; if let w { nom = w.nom }
            if p.nature == .video || p.nature == .document {
                nom = nom.replacingOccurrences(of: #"^\d{1,3}[\s._-]+(?=\D)"#, with: "", options: .regularExpression)
                // « manual.pdf » ne dit rien sans le dossier qui le contient.
                let d = externe.components(separatedBy: "/").dropLast(); if d.count > 1, let q = d.last, !Pistes.vagues.contains(q.lowercased()) || d.count > 2 { nom = Noms.propre(nom) + " (" + Reconnaissance.propre(Pistes.vagues.contains(q.lowercased()) ? d[d.count - 2] : q) + ")" }
            }
            let genre = p.nature == .video ? .video : p.nature == .document ? .document : w != nil ? .systeme : p.support == "WHDLoad" ? .jeu : externe.components(separatedBy: "/").dropLast().lazy.compactMap { Genre.depuis(dossier: $0) }.first { $0 != .rom }
                ?? { switch p.nature { case .disqueDur: return .disque; case .musique: return .musique; case .image: return .image; case .cd, .disquette: return .jeu; default: return .programme } }()
            var t = Titre(id: p.chemin, nom: nom, genre: genre, nature: p.nature, disques: j.map(\.chemin), octets: j.reduce(0) { $0 + $1.octets }, ajoute: Date(timeIntervalSince1970: dates[externe] ?? 0))
            t.support = p.support
            if jeux.count > 1 { t.copies = jeux.dropFirst().map { $0.map(\.chemin) } }
            return t
        }
    }
}
