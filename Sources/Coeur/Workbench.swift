import Foundation

/// Workbench 3.x d'origine sur carte graphique : 256 couleurs, grande définition, fond et icônes en couleurs.
/// Tout se fait dans une copie installée : la disquette ou le disque dur de l'utilisateur ne change pas.
public extension Preparation {
    static func gros(_ v: UInt32) -> [UInt8] { withUnsafeBytes(of: v.bigEndian, Array.init) }
    static func moyen(_ v: Int) -> [UInt8] { withUnsafeBytes(of: UInt16(truncatingIfNeeded: v).bigEndian, Array.init) }

    /// Titre à ouvrir en couleurs : Workbench 3.x, avec une carte graphique permise.
    static func workbenchColore(_ t: Titre?, _ m: Machine) -> Bool {
        guard let t, let v = DisqueSysteme.version(t), v.hasPrefix("3"), t.nature == .disqueDur || t.nature == .disquette else { return false }
        return m.carte != "aucune" && !m.ppc && !m.console && m.kickstart != "aros"
    }
    /// Disque dur qui contient déjà son système : AmigaSYS et les autres installations toutes faites.
    static func systemeInstalle(_ t: Titre?) -> Bool { t.map { $0.nature == .disqueDur && disqueSysteme($0) } ?? false }

    private static let modesP96: [String: Int] = ["640x480": 3, "800x600": 4, "1024x768": 5, "1280x1024": 7, "1280x720": 142, "1280x800": 144, "1440x900": 148, "1600x1200": 150, "1680x1050": 151, "1920x1080": 152, "1920x1200": 153, "1600x900": 170, "2560x1440": 175]
    /// Identifiant Picasso96 d'une définition en 256 couleurs, tel que le moteur le calcule.
    static func modeP96(_ l: Int, _ h: Int) -> UInt32? {
        let n = modesP96["\(l)x\(h)"]
        return n.map { 0x5000_1000 | UInt32($0) << 16 }
    }
    private static func prefs(_ l: [(String, [UInt8])]) -> Data {
        var c = Array("PREFPRHD".utf8) + gros(6) + [UInt8](repeating: 0, count: 6)
        for (n, d) in l { c += Array(n.utf8) + gros(UInt32(d.count)) + d + (d.count & 1 == 1 ? [0] : []) }
        return Data(Array("FORM".utf8) + gros(UInt32(c.count)) + c)
    }
    private static func police(_ quoi: Int, _ nom: String, _ taille: Int, _ crayon: UInt8, _ mode: UInt8 = 0) -> [UInt8] {
        [UInt8](repeating: 0, count: 14) + moyen(quoi) + [crayon, 0, mode, 0] + gros(0) + moyen(taille) + [0, 0] + Array(nom.utf8) + [UInt8](repeating: 0, count: 128 - nom.utf8.count)
    }

    /// Couleurs 0 à 3, puis les quatre dernières de l'écran. Un seul -1 ferme la liste : IPrefs 40 perd le rouge s'il y en a plusieurs.
    static func palette() -> Data {
        let l = [(186, 188, 194), (0, 0, 0), (255, 255, 255), (102, 152, 203), (140, 140, 140), (255, 203, 0), (210, 60, 50), (168, 110, 40)]
        let crayons = [0, 1, 1, 2, 1, 3, 1, 0, 2, 1, 2, 1, 0xffff].flatMap(moyen) + [UInt8](repeating: 0, count: 38)
        var c: [UInt8] = []; for (n, p) in l.enumerated() { c += moyen(n) + moyen(p.0 * 257) + moyen(p.1 * 257) + moyen(p.2 * 257) }
        c += moyen(0xffff) + [UInt8](repeating: 0, count: 6 + 23 * 8)
        return prefs([("PALT", [UInt8](repeating: 0, count: 16) + crayons + crayons + c)])
    }
    /// Fond d'écran 8 bits tramé : dégradé bleu nuit, deux halos et de grands cercles discrets. Rien n'est repris d'un fond existant.
    static func fond(_ l: Int, _ h: Int) -> Data {
        let teintes = 60, w = (l + 15) / 16 * 2; var corps = [UInt8](repeating: 0, count: w * 8 * h)
        let trame: [Double] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map { ($0 + 0.5) / 16 }
        corps.withUnsafeMutableBufferPointer { c in
            for y in 0..<h { for x in 0..<l {
                let u = Double(x) / Double(h), v = Double(y) / Double(h), lh = Double(l) / Double(h)
                func halo(_ a: Double, _ b: Double, _ r: Double) -> Double { exp(-((u - a) * (u - a) + (v - b) * (v - b)) / (r * r)) }
                var k = 0.10 + 0.22 * v + 0.46 * halo(lh * 0.78, 0.92, 0.62) + 0.20 * halo(lh * 0.18, 0.15, 0.5)
                let r = ((u - lh * 0.80) * (u - lh * 0.80) + (v - 1.02) * (v - 1.02)).squareRoot()
                for a in [0.34, 0.52, 0.74, 1.0] where r > a { k -= 0.032 }
                let p = UInt8(max(0, min(Double(teintes - 1), k * Double(teintes - 1) + trame[(y & 3) * 4 + (x & 3)])))
                let o = y * w * 8 + x / 8, b = UInt8(128 >> (x & 7)); for n in 0..<6 where p >> n & 1 == 1 { c[o + n * w] |= b }
            } }
        }
        var carte = [UInt8](repeating: 0, count: 768)
        for n in 0..<teintes { let k = Double(n) / Double(teintes - 1); for (i, (a, b)) in [(10.0, 96.0), (20.0, 178.0), (46.0, 226.0)].enumerated() { carte[n * 3 + i] = UInt8(a + (b - a) * pow(k, i == 0 ? 1.7 : 1.15)) } }
        func bloc(_ n: String, _ d: [UInt8]) -> [UInt8] { Array(n.utf8) + gros(UInt32(d.count)) + d }
        let c = Array("ILBM".utf8) + bloc("BMHD", moyen(l) + moyen(h) + [0, 0, 0, 0, 8, 0, 0, 0, 0, 0, 1, 1] + moyen(l) + moyen(h)) + bloc("CMAP", carte) + bloc("BODY", corps)
        return Data(Array("FORM".utf8) + gros(UInt32(c.count)) + c)
    }

    /// Morceaux d'une icône Workbench : en-tête, tiroir, images et suite.
    private static func icone(_ b: [UInt8]) -> (image: Range<Int>, tiroir: Bool)? {
        func u(_ o: Int) -> Int { o + 4 <= b.count ? Int(b[o]) << 24 | Int(b[o + 1]) << 16 | Int(b[o + 2]) << 8 | Int(b[o + 3]) : 0 }
        guard b.count > 98, b[0] == 0xe3, b[1] == 0x10 else { return nil }
        let debut = 78 + (u(66) != 0 ? 56 : 0); var o = debut
        for g in [22, 26] where u(g) != 0 {
            guard o + 20 <= b.count else { return nil }
            let l = Int(b[o + 4]) << 8 | Int(b[o + 5]), h = Int(b[o + 6]) << 8 | Int(b[o + 7]), p = Int(b[o + 8]) << 8 | Int(b[o + 9])
            guard l < 1024, h < 1024, p <= 8 else { return nil }; o += 20 + (u(o + 10) != 0 ? (l + 15) / 16 * 2 * h * p : 0)
        }
        return o <= b.count ? (debut..<o, u(66) != 0) : nil
    }
    /// Remplace le dessin d'une icône en gardant tout le reste : type, tiroir, programme associé, arguments.
    static func redessiner(_ b: [UInt8], avec s: [UInt8]) -> [UInt8]? {
        guard let a = icone(b), let i = icone(s) else { return nil }
        var t = Array(b[..<a.image.lowerBound]); t.replaceSubrange(12..<16, with: s[12..<16]); t.replaceSubrange(16..<18, with: [0, 4]); t.replaceSubrange(22..<30, with: gros(1) + gros(0))
        if a.tiroir { t.replaceSubrange(78..<86, with: moyen(110) + moyen(48) + moyen(540) + moyen(330)) }        // des fenêtres à la taille de l'écran
        return t + s[i.image] + b[a.image.upperBound...]
    }

    /// Installe le système dans l'atelier du titre, une seule fois, puis règle l'écran choisi. nil : ce disque ne s'y prête pas.
    internal func poserWorkbench(_ t: Titre, _ m: Machine) throws -> URL? {
        let fm = FileManager.default, sys = atelier(t).appendingPathComponent("workbench", isDirectory: true), env = sys.appendingPathComponent("Prefs/Env-Archive/Sys", isDirectory: true)
        let (l, h) = Self.ecranWorkbench(m), temoin = atelier(t).appendingPathComponent("workbench.ecran")
        if !fm.fileExists(atPath: sys.path) {
            guard fm.fileExists(atPath: pilotes.appendingPathComponent("API/picture.datatype").path) else { return nil }
            let tmp = try dossiers.neuf(); defer { try? fm.removeItem(at: tmp) }
            let n = tmp.appendingPathComponent("sys", isDirectory: true)
            if t.nature == .disqueDur {
                let src: URL; if t.id.contains("!") { src = tmp.appendingPathComponent("disque.hdf"); try sortir(t.id, vers: src) } else { src = racine.appendingPathComponent(Chemin.fichier(t.id)) }
                guard let v = VolumeAmiga(src) else { return nil }; try v.sortir(vers: n)
            } else {
                // Les six disquettes sont réunies comme le fait l'installation de Commodore.
                for u in try disquettes(t) { guard let v = VolumeAmiga(u) else { continue }; let nom = v.nom.lowercased()
                    if nom.hasPrefix("workbench") || nom.hasPrefix("extras") { try v.sortir(vers: n) }
                    else if nom.hasPrefix("storage") { try v.sortir(vers: n.appendingPathComponent("Storage")) } else if nom.hasPrefix("fonts") { try v.sortir(vers: n.appendingPathComponent("Fonts")) } else if nom.hasPrefix("locale") { try v.sortir(vers: n.appendingPathComponent("Locale")) }
                }
            }
            // Un système incomplet, ou qui a déjà sa carte graphique, démarre tel quel.
            guard ["C/LoadWB", "C/IPrefs", "S/Startup-Sequence", "Classes/DataTypes"].allSatisfy({ fm.fileExists(atPath: n.appendingPathComponent($0).path) }), !["uaegfx", "UAE", "Picasso96"].contains(where: { fm.fileExists(atPath: n.appendingPathComponent("Devs/Monitors/" + $0).path) }) else { return nil }
            try habiller(n)
            try fm.createDirectory(at: atelier(t), withIntermediateDirectories: true); try? fm.removeItem(at: temoin); try fm.moveItem(at: n, to: sys)
        }
        let voulu = "\(l)x\(h)"
        if (try? String(contentsOf: temoin, encoding: .utf8)) != voulu {
            let c = [UInt8](repeating: 0, count: 16) + Self.gros(Self.modeP96(l, h)!) + Self.moyen(l) + Self.moyen(h) + Self.moyen(8) + Self.moyen(1)
            try Self.prefs([("SCRM", c)]).write(to: env.appendingPathComponent("screenmode.prefs"))
            try Self.fond(l, h).write(to: sys.appendingPathComponent("Prefs/Presets/mAMIGA.iff"))
            try Self.prefs([("WBCF", [UInt8](repeating: 0, count: 10) + Self.moyen(14) + Self.moyen(l) + Self.moyen(h - 14) + [0, 1, 0, 0])]).write(to: env.appendingPathComponent("wbconfig.prefs"))
            try Data(voulu.utf8).write(to: temoin)
        }
        return sys
    }
    /// Définition choisie sur la machine, ramenée à celles que le Workbench sait ouvrir.
    static func ecranWorkbench(_ m: Machine) -> (Int, Int) { if let e = m.ecran.flatMap(Machine.definition), e.0 >= 640 {
        if modeP96(e.0, e.1) != nil { return e }
        if let d = modesP96.keys.compactMap(Machine.definition).filter({ $0.0 <= e.0 && $0.1 <= e.1 }).max(by: { $0.0 * $0.1 < $1.0 * $1.1 }) { return d }
    }; return (1280, 720) }

    /// Pilote Picasso96, réglages d'écran, polices et icônes.
    private func habiller(_ n: URL) throws {
        let fm = FileManager.default, p96 = n.appendingPathComponent("Libs/Picasso96", isDirectory: true), mon = n.appendingPathComponent("Devs/Monitors", isDirectory: true), env = n.appendingPathComponent("Prefs/Env-Archive/Sys", isDirectory: true)
        for d in [p96, mon, env, n.appendingPathComponent("Prefs/Presets")] { try fm.createDirectory(at: d, withIntermediateDirectories: true) }
        for f in ["rtg.library", "emulation.library", "fastlayers.library", "uaegfx.card"] { let b = p96.appendingPathComponent(f); try? fm.removeItem(at: b); try fm.copyItem(at: pilotes.appendingPathComponent(f), to: b) }
        // Le lecteur d'images de Commodore n'affiche rien sur une carte graphique ; celui de Picasso96 le remplace.
        let api = pilotes.appendingPathComponent("API"), lib = n.appendingPathComponent("Libs/Picasso96API.library"); try? fm.removeItem(at: lib); try fm.copyItem(at: api.appendingPathComponent("Picasso96API.library"), to: lib)
        let images = n.appendingPathComponent("Classes/DataTypes/picture.datatype"); try? fm.removeItem(at: images); try fm.copyItem(at: api.appendingPathComponent("picture.datatype"), to: images)
        let pilote = mon.appendingPathComponent("uaegfx"); try? fm.removeItem(at: pilote); try fm.copyItem(at: api.appendingPathComponent("Picasso96"), to: pilote)
        let i = [UInt8](try Data(contentsOf: api.appendingPathComponent("Picasso96.info"))), o = Array("BOARDTYPE=uaegfx\0".utf8)
        let type: [UInt8] = Array(i[..<(i.count - 4)]) + Self.gros(8) + Self.gros(UInt32(o.count)) + o; try Data(type).write(to: mon.appendingPathComponent("uaegfx.info"))
        // Noms d'icônes en noir sur gris : lisibles sur le fond comme dans les fenêtres.
        let vide = [UInt8](repeating: 0, count: 16)
        try Self.prefs([("FONT", Self.police(0, "helvetica.font", 13, 1, 1)), ("FONT", Self.police(1, "topaz.font", 11, 1)), ("FONT", Self.police(2, "helvetica.font", 13, 1))]).write(to: env.appendingPathComponent("font.prefs"))
        let image = Array("SYS:Prefs/Presets/mAMIGA.iff".utf8)
        try Self.prefs([("PTRN", vide + Self.moyen(0) + Self.moyen(0) + [0, 0] + Self.moyen(image.count) + image)]).write(to: env.appendingPathComponent("wbpattern.prefs"))
        let t = try dossiers.neuf(), x = t.appendingPathComponent("x", isDirectory: true); defer { try? fm.removeItem(at: t) }
        try Archives.extraire(ressources.appendingPathComponent("bureau.zip"), vers: x)
        try Self.palette().write(to: env.appendingPathComponent("palette.prefs"))
        // Icônes : disques, tiroirs et modèles par défaut. Les programmes gardent la leur.
        func dessin(_ s: String) -> [UInt8] { (try? Data(contentsOf: x.appendingPathComponent("Icones/def_\(s).info"))).map { [UInt8]($0) } ?? [] }
        let tiroir = dessin("Drawer"), disque = dessin("Harddisk"), memoire = dessin("RAM")
        guard let e = fm.enumerator(at: n, includingPropertiesForKeys: nil) else { return }
        for case let u as URL in e where u.pathExtension.lowercased() == "info" {
            guard var b = (try? Data(contentsOf: u)).map({ [UInt8]($0) }), b.count > 78 else { continue }
            // Nos dessins sont plus grands : les places notées feraient se chevaucher les icônes, le Workbench les range lui-même.
            b.replaceSubrange(58..<66, with: Self.gros(0x8000_0000) + Self.gros(0x8000_0000))
            if let s = b[0x30] == 1 ? disque : b[0x30] == 2 ? tiroir : nil, let r = Self.redessiner(b, avec: s) { b = r }
            try Data(b).write(to: u)
        }
        for (nom, s) in [("def_drawer", tiroir), ("def_disk", disque), ("def_ram", memoire), ("def_tool", dessin("Tool")), ("def_project", dessin("Project")), ("def_trashcan", dessin("Trashcan"))] where !s.isEmpty { try Data(s).write(to: env.appendingPathComponent(nom + ".info")) }
        // Le disque RAM prend son icône au démarrage ; un écran manqué ne doit pas bloquer la suite.
        let us = n.appendingPathComponent("S/User-Startup"), ancien = (try? Data(contentsOf: us)) ?? Data()
        if !memoire.isEmpty { try (ancien + Data("\nC:Copy >NIL: ENVARC:Sys/def_ram.info RAM:Disk.info\n".utf8)).write(to: us) }
    }
}
