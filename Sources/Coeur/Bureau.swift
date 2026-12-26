import CryptoKit
import Foundation

/// Bureau AROS : Magellan, définition de l'écran et pilote de la carte graphique.
public extension Preparation {
    /// Picasso96 2.0, de Tobias Abt et Alexander Kneer. Sa licence interdit de n'en livrer qu'une partie : l'appli le prend donc sur Aminet.
    static let picasso96 = (url: "https://aminet.net/driver/video/Picasso96.lha", miroir: "https://ftp.fau.de/aminet/driver/video/Picasso96.lha", empreinte: "0146d4a2aaadb82ec454dde6ca4fb33a3f646ca4c0daa46e569c025f4d9728af")
    var pilotes: URL { dossiers.moteur.appendingPathComponent("Picasso96", isDirectory: true) }

    /// Scalos 41.8, surtout sous licence BSD, pris sur SourceForge : une de ses bibliothèques n'y figure que par permission de son auteur.
    static let scalos = (url: "https://sourceforge.net/projects/scalos/files/41.8-rc1/scalos-amigaos3.lha/download", miroir: "https://downloads.sourceforge.net/project/scalos/41.8-rc1/scalos-amigaos3.lha", empreinte: "b487adca56e5976228a73508b2034c15dc504a9c060c621648ceb6ba9b8c8b85")
    var paquetScalos: URL { dossiers.moteur.appendingPathComponent("Scalos", isDirectory: true) }

    enum Complement: Sendable { case pilotes, scalos }
    /// Ce qu'il faut télécharger avant d'ouvrir le bureau de cette machine.
    func manquants(_ m: Machine) -> [Complement] {
        var l: [Complement] = []; let fm = FileManager.default
        if let p = m.carteBranchee(bureauAros: true)?.pilote, !fm.fileExists(atPath: pilotes.appendingPathComponent(p + ".card").path) { l.append(.pilotes) }
        if m.bureau == "scalos", !fm.fileExists(atPath: paquetScalos.appendingPathComponent("Scalos").path) { l.append(.scalos) }
        return l
    }
    func installer(_ c: Complement, _ archive: URL) throws {
        let (empreinte, sous, temoin, cible, faute) = c == .pilotes ? (Self.picasso96.empreinte, "Picasso96Install/Libs/Picasso96", "PicassoII.card", pilotes, "err.pilote") : (Self.scalos.empreinte, "ScalosBeta", "Scalos", paquetScalos, "err.scalos")
        let d = try Data(contentsOf: archive), e = SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined()
        guard e == empreinte else { throw ErreurAmiga(faute) }
        let fm = FileManager.default, t = try dossiers.neuf(); defer { try? fm.removeItem(at: t) }
        // Le nom fourni par le serveur peut manquer d'extension ; les LHA se reconnaissent à la leur.
        let a = t.appendingPathComponent("paquet.lha"); try fm.copyItem(at: archive, to: a)
        let x = t.appendingPathComponent("x", isDirectory: true); try Archives.extraire(a, vers: x)
        let s = x.appendingPathComponent(sous); guard fm.fileExists(atPath: s.appendingPathComponent(temoin).path) else { throw ErreurAmiga(faute) }
        if fm.fileExists(atPath: cible.path) { try fm.removeItem(at: cible) }
        try fm.createDirectory(at: dossiers.moteur, withIntermediateDirectories: true); try fm.moveItem(at: s, to: cible)
    }

    private static let debut = "; mAMIGA : début du bloc géré par l'appli", fin = "; mAMIGA : fin du bloc"
    /// Blocs de mAMIGA dans S:User-Startup : un en tête, et un en fin si le bureau se lance lui-même. Les lignes de l'utilisateur sont gardées.
    static func demarrage(_ ancien: String, bureau: String) -> String {
        var l = ancien.components(separatedBy: "\n")
        while let i = l.firstIndex(of: debut), let j = l[i...].firstIndex(of: fin) { l.removeSubrange(i...j) }
        l.removeAll { $0 == "Stack 400000" }; while l.first?.isEmpty == true { l.removeFirst() }; while l.last?.isEmpty == true { l.removeLast() }
        var tete = [debut, "Stack 400000"], queue: [String] = []
        switch bureau {
        case "wanderer": break
        case "scalos":
            tete += ["Assign Scalos: SYS:Scalos", "Assign LIBS: Scalos:Libs ADD", "Assign THEME: Scalos:Themes/default"]
            queue = [debut, "Run <NIL: >NIL: Scalos:Scalos", "EndCLI", fin]
        default: tete += ["Assign DOpus5: SYS:DOpus5", "Path DOpus5:C ADD", "Assign LIBS: DOpus5:Libs ADD", "Assign WANDERER: DOpus5:Bureau"]
        }
        return (tete + [fin] + l + queue).joined(separator: "\n") + "\n"
    }
    /// Range Scalos là où il se cherche. Ses réglages ne sont posés que la première fois.
    private func poserScalos(_ sys: URL) throws {
        let fm = FileManager.default, p = paquetScalos, d = sys.appendingPathComponent("Scalos", isDirectory: true)
        guard fm.fileExists(atPath: p.appendingPathComponent("Scalos").path) else { throw ErreurAmiga("err.scalos") }
        if !fm.fileExists(atPath: d.appendingPathComponent("Scalos").path) {
            if fm.fileExists(atPath: d.path) { try fm.removeItem(at: d) }
            let t = try dossiers.neuf(); defer { try? fm.removeItem(at: t) }
            let n = t.appendingPathComponent("Scalos", isDirectory: true); try fm.createDirectory(at: n, withIntermediateDirectories: true)
            for (a, b) in [("Scalos", "Scalos"), ("modules", "modules"), ("Plugins", "Plugins"), ("Prefs", "Prefs"), ("Themes", "Themes"), ("libs", "Libs"), ("Icondatatypes", "IconDatatypes"), ("gpl-3.0.txt", "gpl-3.0.txt"), ("lgpl-3.0.txt", "lgpl-3.0.txt")] { try fm.copyItem(at: p.appendingPathComponent(a), to: n.appendingPathComponent(b)) }
            try fm.moveItem(at: n, to: d)
        }
        let env = sys.appendingPathComponent("Prefs/Env-Archive"), r = env.appendingPathComponent("Scalos", isDirectory: true)
        guard !fm.fileExists(atPath: r.appendingPathComponent("scalos.prefs").path) else { return }
        try fm.createDirectory(at: r, withIntermediateDirectories: true); let s = p.appendingPathComponent("env-archive/scalos.AROS")
        func verser(_ de: URL) throws { for f in try fm.contentsOfDirectory(at: de, includingPropertiesForKeys: nil) where !["Deutsch", "English"].contains(f.lastPathComponent) && !f.lastPathComponent.hasPrefix("Fran") { let b = r.appendingPathComponent(f.lastPathComponent); if !fm.fileExists(atPath: b.path) { try fm.copyItem(at: f, to: b) } } }
        try verser(s); try verser(s.appendingPathComponent("English"))
    }
    /// ScreenMode.prefs au format IFF. Identifiant inconnu : AROS prend le mode de même taille.
    static func ecranPrefs(_ l: Int, _ h: Int, _ bits: Int) -> Data {
        func u32(_ v: UInt32) -> [UInt8] { withUnsafeBytes(of: v.bigEndian, Array.init) }
        func u16(_ v: Int) -> [UInt8] { withUnsafeBytes(of: UInt16(v).bigEndian, Array.init) }
        let c = [UInt8](repeating: 0, count: 16) + u32(0xFFFF_FFFF) + u16(l) + u16(h) + u16(bits) + u16(1)
        let p = Array("PREFPRHD".utf8) + u32(6) + [UInt8](repeating: 0, count: 6) + Array("SCRM".utf8) + u32(UInt32(c.count)) + c
        return Data(Array("FORM".utf8) + u32(UInt32(p.count)) + p)
    }
    internal func preparerBureau(_ sys: URL, _ m: Machine) throws {
        let fm = FileManager.default, bureau = m.bureau ?? "magellan", magellan = bureau == "magellan"
        if bureau == "scalos" { try poserScalos(sys) }
        if magellan, !fm.fileExists(atPath: sys.appendingPathComponent("DOpus5/Bureau/Wanderer").path) {
            let t = try dossiers.neuf(); defer { try? fm.removeItem(at: t) }
            let x = t.appendingPathComponent("x", isDirectory: true); try Archives.extraire(ressources.appendingPathComponent("magellan.zip"), vers: x)
            let d = sys.appendingPathComponent("DOpus5"); if fm.fileExists(atPath: d.path) { try fm.removeItem(at: d) }
            try fm.moveItem(at: x.appendingPathComponent("DOpus5"), to: d)
        }
        let us = sys.appendingPathComponent("S/User-Startup"), ancien = (try? String(contentsOf: us, encoding: .isoLatin1)) ?? "", neuf = Self.demarrage(ancien, bureau: bureau)
        if neuf != ancien, let d = neuf.data(using: .isoLatin1) { try d.write(to: us, options: .atomic) }
        let carte = m.carteBranchee(bureauAros: true), prefs = sys.appendingPathComponent("Prefs/Env-Archive/SYS/screenmode.prefs"), moniteurs = sys.appendingPathComponent("Devs/Monitors")
        if let carte { let d = m.definition(carte); try Self.ecranPrefs(d.0, d.1, carte.bits).write(to: prefs, options: .atomic) }
        else if fm.fileExists(atPath: prefs.path) { try fm.removeItem(at: prefs) }
        // Le pilote P96 d'AROS charge la carte dont il porte le nom : une seule copie, celle de la carte branchée.
        for p in Set(Carte.toutes.compactMap(\.pilote)) where p != carte?.pilote { let f = moniteurs.appendingPathComponent(p); if fm.fileExists(atPath: f.path) { try fm.removeItem(at: f) } }
        guard let p = carte?.pilote else { return }
        let libs = sys.appendingPathComponent("Libs/Picasso96", isDirectory: true); try fm.createDirectory(at: libs, withIntermediateDirectories: true)
        guard let l = try? fm.contentsOfDirectory(at: pilotes, includingPropertiesForKeys: nil), l.contains(where: { $0.lastPathComponent == p + ".card" }) else { throw ErreurAmiga("err.pilote") }
        for f in l where ["card", "chip"].contains(f.pathExtension) { let b = libs.appendingPathComponent(f.lastPathComponent); if !fm.fileExists(atPath: b.path) { try fm.copyItem(at: f, to: b) } }
        let f = moniteurs.appendingPathComponent(p); if !fm.fileExists(atPath: f.path) { try fm.copyItem(at: moniteurs.appendingPathComponent("P96"), to: f) }
    }
}
