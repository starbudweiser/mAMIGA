import CryptoKit
import Foundation
import Partage

/// Disquette Workbench reconnue à son nom : TOSEC (« Workbench v3.1 rev 40.42 (1994)(Commodore)(Disk 2 of 6)(Workbench) ») ou « amiga-os-310-workbench ».
public struct DisqueSysteme: Sendable, Equatable {
    public let version: String, edition: String, role: Int          // 1 : la disquette de démarrage
    static let roles = ["workbench", "extras", "fonts", "locale", "storage", "install"]
    public var nom: String { "Workbench " + version + (edition.isEmpty ? "" : " (" + edition + ")") }
    public init?(_ fichier: String) {
        let n = (fichier as NSString).deletingPathExtension, bas = n.lowercased()
        func morceaux(_ motif: String, _ s: String) -> [String]? {
            guard let e = try? NSRegularExpression(pattern: motif), let r = e.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
            return (0..<r.numberOfRanges).map { Range(r.range(at: $0), in: s).map { String(s[$0]) } ?? "" }
        }
        if let m = morceaux(#"^(?:amiga-?os|workbench)-(\d)(\d)(\d)(?:-([a-z]+))?$"#, bas) {
            version = m[3] == "0" ? m[1] + "." + m[2] : m[2] == "0" ? m[1] + ".0" + m[3] : m[1] + "." + m[2] + "." + m[3]
            edition = ""; role = m[4].isEmpty ? 1 : (Self.roles.firstIndex(of: m[4]) ?? 6) + 1; return
        }
        guard let m = morceaux(#"^workbench v?(\d\.\d+(?:\.\d+)?)"#, bas) else { return nil }
        version = m[1]
        var e: [String] = []; let sans = n.replacingOccurrences(of: #"\[[^\]]*\]"#, with: "", options: .regularExpression)
        if sans.contains("(alpha)") { e.append("alpha") }; if sans.contains("(beta)") { e.append("bêta") }; if sans.contains("(ESCOM)") { e.append("ESCOM") }
        if let l = morceaux(#"\(([A-Z]{2})\)"#, sans) { e.append(l[1]) }
        edition = e.joined(separator: ", ")
        if let r = morceaux(#"\((workbench|extras|fonts|locale|storage|install)[^)]*\)"#, sans.lowercased()) { role = Self.roles.firstIndex(of: r[1])! + 1 } else { role = sans.contains("(Disk ") ? 7 : 1 }
    }
    /// Version d'un titre système, « 3.1 » ; nil pour tout autre titre.
    public static func version(_ t: Titre) -> String? { t.nature == .disquette || t.nature == .disqueDur ? DisqueSysteme((Chemin.membre(t.id) as NSString).lastPathComponent)?.version : nil }
}

/// Feuilles .cue : les CD Amiga circulent souvent avec des pistes audio recompressées, ou sans feuille du tout.
enum Pistes {
    static let vagues: Set<String> = ["manuals", "manual", "manuels", "docs", "doc", "documents", "pdf"]
    static let sons: Set<String> = ["ogg", "mp3", "wav", "flac"]
    private static func ext(_ s: String) -> String { (s as NSString).pathExtension.lowercased() }
    /// Fichier qui représente le CD d'une archive.
    static func principal(_ m: [Archives.Membre]) -> Archives.Membre? {
        for e in ["cue", "ccd", "chd", "nrg", "mds", "iso"] { if let x = m.first(where: { ext($0.nom) == e }) { return x } }
        return nil
    }
    private static func texte(_ u: URL) -> String { guard let h = try? FileHandle(forReadingFrom: u), let d = try? h.read(upToCount: 1 << 18) else { return "" }; try? h.close(); return String(data: d, encoding: .utf8) ?? String(data: d, encoding: .isoLatin1) ?? "" }
    private static func ligne(_ l: String) -> (nom: String, type: String)? {
        let t = l.trimmingCharacters(in: .whitespacesAndNewlines); guard t.uppercased().hasPrefix("FILE "), let e = t.lastIndex(of: " ") else { return nil }
        let n = t[t.index(t.startIndex, offsetBy: 5)...].prefix(upTo: max(e, t.index(t.startIndex, offsetBy: 5))).trimmingCharacters(in: CharacterSet(charactersIn: " \""))
        return n.isEmpty ? nil : (n.components(separatedBy: CharacterSet(charactersIn: "/\\")).last!, String(t[t.index(after: e)...]))        // jamais hors du dossier de la feuille
    }
    static func fichiers(_ cue: URL) -> [String] { texte(cue).components(separatedBy: .newlines).compactMap { ligne($0)?.nom } }

    /// Pistes à convertir ou feuille à fabriquer : le CD doit être préparé dans un dossier à part.
    static func aPreparer(_ u: URL) -> Bool {
        let d = u.deletingLastPathComponent(), l = (try? FileManager.default.contentsOfDirectory(atPath: d.path)) ?? []
        if u.path.rangeOfCharacter(from: CharacterSet(charactersIn: ",\"")) != nil { return true }
        if ext(u.lastPathComponent) == "cue" { let noms = Set(l.map { $0.lowercased() }); return fichiers(u).contains { !noms.contains($0.lowercased()) || ext($0) == "ogg" } }
        return ext(u.lastPathComponent) == "iso" && !freres(u, l).isEmpty
    }
    /// Pistes audio du même CD, dans l'ordre : « Jeu02.ogg » suit « Jeu01.iso ».
    private static func freres(_ iso: URL, _ l: [String]) -> [String] {
        let base = (iso.lastPathComponent as NSString).deletingPathExtension.lowercased(), c = base.replacingOccurrences(of: #"[\s_(\-]*(track)?\s*0*1(\s*of\s*\d+)?\)?$"#, with: "", options: .regularExpression)
        return l.filter { sons.contains(ext($0)) && $0.lowercased().hasPrefix(c) }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
    /// Feuille aux noms un peu différents de ceux des fichiers : le numéro de piste tranche, ou l'unique fichier possible.
    private static func voisin(_ nom: String, _ l: [String]) -> String? {
        func numero(_ s: String) -> Int? { s.range(of: #"(?i)track\s*\d+"#, options: .regularExpression).flatMap { Int(s[$0].filter(\.isNumber)) } }
        if let n = numero(nom) { let c = l.filter { numero($0) == n }; return c.count == 1 ? c[0] : nil }
        return l.count == 1 ? l[0] : nil
    }
    /// Écrit une feuille que le moteur sait lire et rend son adresse.
    static func preparer(_ u: URL) throws -> URL {
        let fm = FileManager.default, d = u.deletingLastPathComponent(), l = try fm.contentsOfDirectory(atPath: d.path), e = ext(u.lastPathComponent)
        guard e == "cue" || e == "iso" else { return u }
        var lignes: [String]
        if e == "cue" { lignes = texte(u).components(separatedBy: .newlines) }
        else {
            lignes = ["FILE \"\(u.lastPathComponent)\" BINARY", "  TRACK 01 MODE1/2048", "    INDEX 01 00:00:00"]
            for (i, s) in freres(u, l).prefix(98).enumerated() { lignes += ["FILE \"\(s)\" WAVE", String(format: "  TRACK %02d AUDIO", i + 2)] + (i == 0 ? ["    PREGAP 00:02:00"] : []) + ["    INDEX 01 00:00:00"] }
        }
        var aConvertir: [(URL, URL)] = []
        for (i, x) in lignes.enumerated() {
            guard let (nom, type) = ligne(x) else { continue }
            let racine = (nom as NSString).deletingPathExtension.lowercased()
            // La feuille cite souvent un .wav quand la piste est un .ogg.
            let audio = sons.contains(ext(nom)) || ["WAVE", "MP3"].contains(type.uppercased())
            let voulu: Set<String> = audio ? sons : ["iso", "bin", "img"]
            guard let f = l.first(where: { $0 == nom }) ?? l.first(where: { $0.lowercased() == nom.lowercased() }) ?? l.first(where: { ($0 as NSString).deletingPathExtension.lowercased() == racine && voulu.contains(ext($0)) }) ?? voisin(nom, l.filter { voulu.contains(ext($0)) }) else {
                if !audio { throw ErreurAmiga("err.cd", nom) }
                // Une piste audio manque : le jeu démarre quand même, sans elle ni les suivantes.
                lignes = Array(lignes[..<i]); break
            }
            var n = f, t = type
            if ext(f) == "ogg" { n = (f as NSString).deletingPathExtension + ".wav"; t = "WAVE"; if !l.contains(n) { aConvertir.append((d.appendingPathComponent(f), d.appendingPathComponent(n))) } }
            else if ext(f) == "mp3" { t = "MP3" }
            lignes[i] = "FILE \"\(n)\" \(t)"
        }
        let octets = aConvertir.reduce(Int64(0)) { $0 + Int64((try? $1.0.resolvingSymlinksInPath().resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
        try Archives.placeLibre(octets * 14, pour: d)
        let verrou = NSLock(); var rate: String?
        DispatchQueue.concurrentPerform(iterations: aConvertir.count) { i in
            let (a, b) = aConvertir[i]; if partage_ogg_wav(a.path, b.path) == 0 { verrou.withLock { rate = a.lastPathComponent } } else { try? fm.removeItem(at: a) }
        }
        if let rate { throw ErreurAmiga("err.cd", rate) }
        let c = d.appendingPathComponent("mamiga.cue"); try lignes.joined(separator: "\n").write(to: c, atomically: true, encoding: .utf8); return c
    }
}

public extension Preparation {
    /// CD prêt pour le moteur. Une archive est dépliée une fois ; seuls les derniers CD joués restent sur le disque.
    func disqueCD(_ t: Titre) throws -> URL {
        let fm = FileManager.default, source = racine.appendingPathComponent(Chemin.fichier(t.id)), d = atelier(t).appendingPathComponent("cd", isDirectory: true), marque = d.appendingPathComponent(".principal")
        guard fm.fileExists(atPath: source.path) else { throw ErreurAmiga(fm.fileExists(atPath: racine.path) ? "err.fichier.absent" : "err.dossier.absent", Chemin.fichier(t.id)) }
        if let r = try? String(contentsOf: marque, encoding: .utf8), fm.fileExists(atPath: d.appendingPathComponent(r).path) { try? fm.setAttributes([.modificationDate: Date()], ofItemAtPath: d.path); return d.appendingPathComponent(r) }
        let archive = t.id.contains("!"); if !archive, !Pistes.aPreparer(source) { return source }
        let tmp = try dossiers.neuf(); defer { try? fm.removeItem(at: tmp) }
        let x = tmp.appendingPathComponent("x", isDirectory: true), principal: URL
        if archive {
            var p = t.id.components(separatedBy: "!"); let membre = Chemin.clair(p.removeLast()), a: URL
            if p.count > 1 { a = tmp.appendingPathComponent("archive"); try sortir(p.joined(separator: "!"), vers: a) } else { a = source }
            try Archives.extraire(a, vers: x); principal = x.appendingPathComponent(membre)
        } else {
            // Rien n'est écrit à côté des fichiers de l'utilisateur : des liens suffisent.
            try fm.createDirectory(at: x, withIntermediateDirectories: true); let o = source.deletingLastPathComponent()
            for n in try fm.contentsOfDirectory(atPath: o.path).filter({ !$0.hasPrefix(".") }).prefix(400) { try fm.createSymbolicLink(at: x.appendingPathComponent(n), withDestinationURL: o.appendingPathComponent(n)) }
            principal = x.appendingPathComponent(source.lastPathComponent)
        }
        guard principal.standardizedFileURL.path.hasPrefix(x.standardizedFileURL.path + "/"), fm.fileExists(atPath: principal.path) else { throw ErreurAmiga("err.cd", principal.lastPathComponent) }
        let c = try Pistes.preparer(principal), rel = String(c.standardizedFileURL.path.dropFirst(x.standardizedFileURL.path.count + 1))
        try rel.write(to: x.appendingPathComponent(".principal"), atomically: true, encoding: .utf8)
        try fm.createDirectory(at: atelier(t), withIntermediateDirectories: true); if fm.fileExists(atPath: d.path) { try fm.removeItem(at: d) }
        try fm.moveItem(at: x, to: d); menageCD(sauf: d); return d.appendingPathComponent(rel)
    }
    static let cdGardes = 6
    private func menageCD(sauf d: URL) {
        let fm = FileManager.default, l = ((try? fm.contentsOfDirectory(at: dossiers.titres, includingPropertiesForKeys: nil)) ?? []).map { $0.appendingPathComponent("cd", isDirectory: true) }.filter { fm.fileExists(atPath: $0.path) && $0.standardizedFileURL != d.standardizedFileURL }
        func date(_ u: URL) -> Date { (try? fm.attributesOfItem(atPath: u.path)[.modificationDate] as? Date) ?? .distantPast }
        for u in l.sorted(by: { date($0) > date($1) }).dropFirst(Self.cdGardes - 1) { try? fm.removeItem(at: u) }
    }

    // MARK: WHDLoad
    /// WHDLoad, de Bert Jahn : gratuit, pris sur son site à la première utilisation. Rangé avec AROS, que partagent les essais automatiques.
    static let whdload = (url: "https://whdload.de/whdload/WHDLoad_usr_small.lha", miroir: "https://www.whdload.de/whdload/WHDLoad_usr_small.lha")
    /// Tables de relogement des Kickstart, de l'archive SKick : certains jeux installés en ont besoin.
    static let relogement = (url: "https://aminet.net/util/boot/skick346.lha", miroir: "https://ftp.fau.de/aminet/util/boot/skick346.lha", empreinte: "02b4d01852d12ab391c6469064f917221a0f7319fd0b3ba6c359403ec1d59f96")
    private var tables: URL { dossiers.aros.appendingPathComponent("WHDLoad/Kickstarts", isDirectory: true) }
    /// Noms sous lesquels WHDLoad cherche les Kickstart dans DEVS:Kickstarts.
    private static let kicksWHDLoad: [UInt32: String] = [0xa6ce1636: "kick33180.A500", 0xc4f0f55f: "kick34005.A500", 0xfc24ae0d: "kick40063.A600", 0x1483a091: "kick40068.A1200", 0xd6bae334: "kick40068.A4000"]
    private var programmeWHDLoad: URL { dossiers.aros.appendingPathComponent("WHDLoad/C/WHDLoad") }
    func whdloadManque(_ t: Titre?) -> Bool { t?.support == "WHDLoad" && !FileManager.default.fileExists(atPath: programmeWHDLoad.path) }
    internal func installerTables(_ archive: URL) throws {
        let fm = FileManager.default, t = try dossiers.neuf(); defer { try? fm.removeItem(at: t) }
        guard SHA256.hash(data: try Data(contentsOf: archive)).map({ String(format: "%02x", $0) }).joined() == Self.relogement.empreinte else { throw ErreurAmiga("err.whdload") }
        let a = t.appendingPathComponent("paquet.lha"), x = t.appendingPathComponent("x", isDirectory: true); try fm.copyItem(at: archive, to: a); try Archives.extraire(a, vers: x)
        if fm.fileExists(atPath: tables.path) { try fm.removeItem(at: tables) }; try fm.moveItem(at: x.appendingPathComponent("Kickstarts"), to: tables)
    }
    func tablesManquent(_ t: Titre?) -> Bool { t?.support == "WHDLoad" && !FileManager.default.fileExists(atPath: tables.path) }
    internal func installerWHDLoad(_ archive: URL) throws {
        let fm = FileManager.default, t = try dossiers.neuf(); defer { try? fm.removeItem(at: t) }
        let a = t.appendingPathComponent("paquet.lha"), x = t.appendingPathComponent("x", isDirectory: true); try fm.copyItem(at: archive, to: a); try Archives.extraire(a, vers: x)
        let s = x.appendingPathComponent("WHDLoad"), d = (try? Data(contentsOf: s.appendingPathComponent("C/WHDLoad"))) ?? Data(), but = dossiers.aros.appendingPathComponent("WHDLoad", isDirectory: true)
        guard d.starts(with: [0, 0, 3, 0xf3]) else { throw ErreurAmiga("err.whdload") }
        try fm.createDirectory(at: dossiers.aros, withIntermediateDirectories: true); if fm.fileExists(atPath: but.path) { try fm.removeItem(at: but) }
        try fm.moveItem(at: s, to: but)
    }
    /// Volume de démarrage d'un jeu installé : WHDLoad et une séquence qui lance son « slave ».
    internal func amorceWHDLoad(_ t: Titre, _ d: URL, _ roms: [RomTrouvee]) throws -> URL {
        let fm = FileManager.default, base = d.resolvingSymlinksInPath().path + "/"
        let l = (fm.enumerator(at: d, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)?.compactMap { $0 as? URL } ?? []).filter { $0.pathExtension.lowercased() == "slave" }.map { String($0.resolvingSymlinksInPath().path.dropFirst(base.count)) }
        guard let s = l.min(by: { ($0.filter { $0 == "/" }.count, $0) < ($1.filter { $0 == "/" }.count, $1) }) else { throw ErreurAmiga("err.programme", t.nom) }
        guard fm.fileExists(atPath: programmeWHDLoad.path) else { throw ErreurAmiga("err.whdload") }
        let am = atelier(t).appendingPathComponent("amorce", isDirectory: true), c = am.appendingPathComponent("C", isDirectory: true)
        for x in [c, am.appendingPathComponent("S")] { try fm.createDirectory(at: x, withIntermediateDirectories: true) }
        if !fm.fileExists(atPath: c.appendingPathComponent("WHDLoad").path) { try fm.copyItem(at: programmeWHDLoad, to: c.appendingPathComponent("WHDLoad")) }
        let k = am.appendingPathComponent("Devs/Kickstarts", isDirectory: true); try fm.createDirectory(at: k, withIntermediateDirectories: true)
        for r in roms { guard let n = Self.kicksWHDLoad[r.crc] else { continue }
            let f = k.appendingPathComponent(n), b = tables.appendingPathComponent(n + ".RTB"), c = k.appendingPathComponent(n + ".RTB")
            if !fm.fileExists(atPath: f.path) { try sortir(r.chemin, vers: f) }; if fm.fileExists(atPath: b.path), !fm.fileExists(atPath: c.path) { try fm.copyItem(at: b, to: c) }
        }
        let texte = ["Stack 100000", "CD " + Self.citer("TITRE:" + (s as NSString).deletingLastPathComponent), "SYS:C/WHDLoad " + Self.citer((s as NSString).lastPathComponent) + " PRELOAD", ""].joined(separator: "\n")
        guard let b = texte.data(using: .isoLatin1, allowLossyConversion: true) else { throw ErreurAmiga("err.programme", s) }
        try b.write(to: am.appendingPathComponent("S/Startup-Sequence"), options: .atomic); return am
    }
}
