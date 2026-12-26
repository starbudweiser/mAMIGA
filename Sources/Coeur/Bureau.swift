import CryptoKit
import Foundation

/// Bureau AROS : Magellan, définition de l'écran et pilote de la carte graphique.
public extension Preparation {
    /// Picasso96 2.0, de Tobias Abt et Alexander Kneer. Sa licence interdit de n'en livrer qu'une partie : l'appli le prend donc sur Aminet.
    static let picasso96 = (url: "https://aminet.net/driver/video/Picasso96.lha", miroir: "https://ftp.fau.de/aminet/driver/video/Picasso96.lha", empreinte: "0146d4a2aaadb82ec454dde6ca4fb33a3f646ca4c0daa46e569c025f4d9728af")
    var pilotes: URL { dossiers.moteur.appendingPathComponent("Picasso96", isDirectory: true) }

    func piloteManquant(_ m: Machine, bureau: Bool) -> Bool {
        guard bureau, let p = m.carteBranchee(bureauAros: true)?.pilote else { return false }
        return !FileManager.default.fileExists(atPath: pilotes.appendingPathComponent(p + ".card").path)
    }
    func installerPilotes(_ archive: URL) throws {
        let d = try Data(contentsOf: archive), e = SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined()
        guard e == Self.picasso96.empreinte else { throw ErreurAmiga("err.pilote") }
        let fm = FileManager.default, t = try dossiers.neuf(); defer { try? fm.removeItem(at: t) }
        let x = t.appendingPathComponent("x", isDirectory: true); try Archives.extraire(archive, vers: x)
        let s = x.appendingPathComponent("Picasso96Install/Libs/Picasso96"); guard fm.fileExists(atPath: s.appendingPathComponent("PicassoII.card").path) else { throw ErreurAmiga("err.pilote") }
        if fm.fileExists(atPath: pilotes.path) { try fm.removeItem(at: pilotes) }
        try fm.createDirectory(at: dossiers.moteur, withIntermediateDirectories: true); try fm.moveItem(at: s, to: pilotes)
    }

    private static let debut = "; mAMIGA : début du bloc géré par l'appli", fin = "; mAMIGA : fin du bloc"
    /// Bloc de mAMIGA dans S:User-Startup. Les lignes ajoutées par l'utilisateur sont gardées.
    static func demarrage(_ ancien: String, magellan: Bool) -> String {
        var l = ancien.components(separatedBy: "\n")
        if let i = l.firstIndex(of: debut), let j = l.firstIndex(of: fin), i < j { l.removeSubrange(i...j) }
        l.removeAll { $0 == "Stack 400000" }; while l.first?.isEmpty == true { l.removeFirst() }
        var b = [debut, "Stack 400000"]
        if magellan { b += ["Assign DOpus5: SYS:DOpus5", "Path DOpus5:C ADD", "Assign LIBS: DOpus5:Libs ADD", "Assign WANDERER: DOpus5:Bureau"] }
        return (b + [fin] + l).joined(separator: "\n") + (l.last?.isEmpty == false || l.isEmpty ? "\n" : "")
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
        let fm = FileManager.default, magellan = m.bureau != "wanderer"
        if magellan, !fm.fileExists(atPath: sys.appendingPathComponent("DOpus5/Bureau/Wanderer").path) {
            let t = try dossiers.neuf(); defer { try? fm.removeItem(at: t) }
            let x = t.appendingPathComponent("x", isDirectory: true); try Archives.extraire(ressources.appendingPathComponent("magellan.zip"), vers: x)
            let d = sys.appendingPathComponent("DOpus5"); if fm.fileExists(atPath: d.path) { try fm.removeItem(at: d) }
            try fm.moveItem(at: x.appendingPathComponent("DOpus5"), to: d)
        }
        let us = sys.appendingPathComponent("S/User-Startup"), ancien = (try? String(contentsOf: us, encoding: .isoLatin1)) ?? "", neuf = Self.demarrage(ancien, magellan: magellan)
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
