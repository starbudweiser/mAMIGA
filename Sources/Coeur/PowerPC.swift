import CryptoKit
import Foundation

/// Machine PowerPC : une carte Sam460ex émulée par QEMU, pour AROS PowerPC et AmigaOS 4.1 (édition Sam460).
public extension Machine {
    var ppc: Bool { modele == "SAM460" }
}
public extension Preparation {
    static let tailleDisquePPC: Int64 = 8 << 30
    var dossierPPC: URL { dossiers.moteur.appendingPathComponent("PowerPC", isDirectory: true) }
    var cdArosPPC: URL { dossierPPC.appendingPathComponent("aros-ppc.iso") }
    func disquePPC(_ m: Machine) -> URL { parties("machine:" + m.id).appendingPathComponent("disque.img") }
    /// Le disque dur contient-il un système ? Il est créé vide, et les blocs jamais écrits n'occupent rien.
    func disqueInstalle(_ m: Machine) -> Bool {
        var s = stat(); return stat(disquePPC(m).path, &s) == 0 && Int64(s.st_blocks) * 512 > 16 << 20
    }
    /// Sans CD choisi ni système installé, la machine démarre sur le CD d'AROS, qu'il faut donc avoir.
    func cdManquant(_ t: Titre?, _ m: Machine) -> Bool { m.ppc && t == nil && !disqueInstalle(m) && !FileManager.default.fileExists(atPath: cdArosPPC.path) }

    /// Adresse du dernier CD d'AROS PowerPC d'après le flux de SourceForge, et celle de son empreinte.
    static func dernierCdPPC(_ flux: String) -> (cd: URL, empreinte: URL)? {
        let motif = #"/nightly2/\d{8}/Binaries/AROS-\d{8}-sam440-ppc-boot-iso\.zip"#
        var l = Set<String>(), r = flux.startIndex..<flux.endIndex
        while let m = flux.range(of: motif, options: .regularExpression, range: r) { l.insert(String(flux[m])); r = m.upperBound..<flux.endIndex }
        guard let c = l.max(), let u = URL(string: "https://sourceforge.net/projects/aros/files\(c)/download"), let e = URL(string: "https://sourceforge.net/projects/aros/files\(c).md5/download") else { return nil }
        return (u, e)
    }
    /// Empreinte publiée par AROS, qui ne donne que du MD5 : elle repère un fichier abîmé.
    static func md5(_ u: URL) throws -> String {
        let h = try FileHandle(forReadingFrom: u); defer { try? h.close() }; var m = Insecure.MD5()
        while let d = try h.read(upToCount: 4 << 20), !d.isEmpty { m.update(data: d) }
        return m.finalize().map { String(format: "%02x", $0) }.joined()
    }
    static let fluxPPC = URL(string: "https://sourceforge.net/projects/aros/rss?path=/nightly2&limit=100")!

    func installerCdPPC(_ zip: URL, md5: String) throws {
        guard try Self.md5(zip) == md5.lowercased() else { throw ErreurAmiga("err.ppc.cd") }
        let fm = FileManager.default, t = try dossiers.neuf(); defer { try? fm.removeItem(at: t) }
        guard let m = try Archives.membres(zip).first(where: { $0.nom.lowercased().hasSuffix(".iso") }) else { throw ErreurAmiga("err.ppc.cd") }
        let iso = t.appendingPathComponent("aros.iso"); try Archives.extraire(m.nom, de: zip, vers: iso)
        try fm.createDirectory(at: dossierPPC, withIntermediateDirectories: true); try? fm.removeItem(at: cdArosPPC); try fm.moveItem(at: iso, to: cdArosPPC)
    }

    /// AmigaOS 4 pour une autre carte : inutile de démarrer, le noyau du CD ne connaît pas la Sam460ex.
    static func carteEtrangere(_ t: Titre) -> Bool {
        let s = t.id.lowercased(); return !s.contains("aros") && !s.contains("sam460") && s.range(of: #"sam440|pegasos|x1000|x5000|a1222"#, options: .regularExpression) != nil
    }
    internal func planPPC(_ t: Titre?, _ m: Machine) throws -> Plan {
        let fm = FileManager.default, garde = parties("machine:" + m.id); try fm.createDirectory(at: garde, withIntermediateDirectories: true)
        let d = disquePPC(m)
        if !fm.fileExists(atPath: d.path) {
            guard fm.createFile(atPath: d.path, contents: nil), let h = try? FileHandle(forWritingTo: d) else { throw ErreurAmiga("err.ppc.disque") }
            defer { try? h.close() }; try h.truncate(atOffset: UInt64(Self.tailleDisquePPC))
        }
        var cd: URL?
        if let t {
            guard t.nature == .cd else { throw ErreurAmiga("err.ppc.titre", t.nom) }
            if Self.carteEtrangere(t) { throw ErreurAmiga("err.ppc.carte", t.nom) }
            var c = racine.appendingPathComponent(Chemin.fichier(t.id))
            if t.id.contains("!") { c = atelier(t).appendingPathComponent("disque." + Self.extension_(t.id)); if !fm.fileExists(atPath: c.path) { try fm.createDirectory(at: atelier(t), withIntermediateDirectories: true); try sortir(t.id, vers: c) } }
            cd = c
        } else if !disqueInstalle(m) { cd = cdArosPPC }
        // Une virgule sépare les options de QEMU : elle se double dans un chemin.
        func q(_ u: URL) -> String { u.path.replacingOccurrences(of: ",", with: ",,") }
        var a = ["-M", "sam460ex", "-m", String(m.memoire >= 1024 ? 1024 : 512), "-rtc", "base=localtime",
                 "-drive", "if=none,id=dd,format=raw,file=" + q(d), "-device", "ide-hd,drive=dd,bus=ide.0"]
        if let cd { a += ["-drive", "if=none,id=cd,media=cdrom,readonly=on,format=raw,file=" + q(cd), "-device", "ide-cd,drive=cd,bus=ide.1"] }
        // Le noyau AROS ne pilote pas l'USB 2 de la carte : clavier et souris passent par un contrôleur USB 1 ajouté.
        a += ["-device", "pci-ohci,id=usb1", "-device", "usb-kbd,bus=usb1.0", "-device", "usb-mouse,bus=usb1.0",
              "-audiodev", "coreaudio,id=son", "-device", "ES1370,audiodev=son", "-nic", "user,model=rtl8139"]
        return Plan(options: ["ecran=" + m.ecranPPC], arguments: a, roms: ressources.appendingPathComponent("ppc", isDirectory: true), sauvegardes: garde, aros: false, ppc: true)
    }
}
