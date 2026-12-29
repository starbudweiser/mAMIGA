import Foundation

/// Tout ce que le moteur doit savoir pour une partie.
public struct Plan: Sendable, Equatable {
    public var options: [String]       // clé=valeur, lues par le cœur
    public var arguments: [String]     // arguments d'Amiberry
    public var roms: URL               // dossier système vu par le moteur
    public var sauvegardes: URL
    public var aros: Bool              // Kickstart libre utilisé
    public var ppc = false             // moteur PowerPC (QEMU) au lieu d'Amiberry
}

/// Prépare un titre (extraction, copie des disquettes, script de démarrage) puis écrit les arguments du moteur.
/// Les fichiers du dossier Amiga ne sont jamais modifiés, sauf un disque dur HDF, qui est fait pour ça.
public struct Preparation: Sendable {
    public let dossiers: Dossiers, racine: URL, ressources: URL
    /// Workbench du dossier, le plus récent d'abord : ils ouvrent les disques qui ne démarrent pas seuls.
    public var bureaux: [Titre] = []
    /// Essai automatique, sans utilisateur devant l'écran.
    public var essai = false
    public init(dossiers: Dossiers, racine: URL, ressources: URL) { self.dossiers = dossiers; self.racine = racine; self.ressources = ressources }

    public static func cle(_ id: String) -> String {
        let d = Data(id.utf8); let a = d.empreinte, b = Data(d.reversed()).empreinte
        return String(format: "%08x%08x", a, b)
    }
    public func atelier(_ t: Titre) -> URL { dossiers.titres.appendingPathComponent(Self.cle(t.id), isDirectory: true) }
    public func parties(_ t: String) -> URL { dossiers.parties.appendingPathComponent(Self.cle(t), isDirectory: true) }

    // MARK: Fichiers

    /// Amène un membre (éventuellement dans une archive, elle-même dans une archive) à `but`.
    func sortir(_ chemin: String, vers but: URL) throws {
        let fm = FileManager.default, parts = chemin.components(separatedBy: "!").map(Chemin.clair)
        var courant = racine.appendingPathComponent(parts[0])
        guard fm.fileExists(atPath: courant.path) else { throw ErreurAmiga(fm.fileExists(atPath: racine.path) ? "err.fichier.absent" : "err.dossier.absent", parts[0]) }
        let t = try dossiers.neuf(); defer { try? fm.removeItem(at: t) }
        for (i, p) in parts.dropFirst().enumerated() {
            let f = t.appendingPathComponent("\(i)")
            let tete = try FileHandle(forReadingFrom: courant).read(upToCount: 4) ?? Data()
            if tete.starts(with: [0x1f, 0x8b]) { try Archives.gunzip(courant, vers: f) } else { try Archives.extraire(p, de: courant, vers: f) }
            courant = f
        }
        if fm.fileExists(atPath: but.path) { try fm.removeItem(at: but) }
        try fm.copyItem(at: courant, to: but)
        try? fm.setAttributes([.posixPermissions: 0o644], ofItemAtPath: but.path)
    }
    static func extension_(_ chemin: String) -> String {
        let e = (Chemin.membre(chemin) as NSString).pathExtension.lowercased()
        return ["adf", "adz", "dms", "ipf", "fdi", "scp", "hdf", "hdz", "iso", "cue", "chd", "nrg", "ccd", "mds", "lha", "lzh"].contains(e) ? e : "adf"
    }
    /// Disquettes copiées une fois : les scores s'écrivent dans la copie.
    func disquettes(_ t: Titre) throws -> [URL] {
        let liste = t.config?.disques ?? t.disques
        let d = atelier(t).appendingPathComponent(t.config?.disques == nil && liste.first == t.id ? "disquettes" : "disquettes-" + Self.cle(liste.joined(separator: "|")).prefix(12), isDirectory: true); try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return try liste.enumerated().map { i, c in
            let u = d.appendingPathComponent(String(format: "disque-%02d.", i + 1) + Self.extension_(c))
            if !FileManager.default.fileExists(atPath: u.path) { try sortir(c, vers: u) }
            return u
        }
    }

    /// Noms de volume des disquettes, tels que l'Amiga les réclame.
    /// Le premier disque du titre a-t-il quelque chose à ouvrir depuis un bureau ?
    public func ouvrable(_ t: Titre) -> Bool {
        if t.nature == .disqueDur || t.nature.archive, let d = try? contenu(t), let e = FileManager.default.enumerator(atPath: d.path) {
            for case let c as String in e where c.lowercased().hasSuffix(".info") && c.split(separator: "/").count <= 2 && !["disk.info", "trashcan.info"].contains(c.lowercased()) { return true }
            return false
        }
        guard t.nature == .disquette, let u = (try? disquettes(t))?.first, let v = VolumeAmiga(u) else { return false }
        return v.entrees().contains { e in let n = e.chemin.lowercased(); return !e.dossier && !n.contains("/") && n.hasSuffix(".info") && !["disk.info", "trashcan.info"].contains(n) }
    }
    /// Numéros sous lesquels le jeu réclame ses disquettes, dans l'ordre où elles sont rangées.
    public static func numeros(_ t: Titre) -> [Int] { (t.config?.disques ?? t.disques).map(Reconnaissance.demande) }
    /// Rang de la première disquette que l'Amiga sait démarrer ; nil si aucune.
    public func amorce(_ t: Titre) -> Int? {
        ((try? disquettes(t)) ?? []).firstIndex { u in
            guard let h = try? FileHandle(forReadingFrom: u), let d = try? h.read(upToCount: 1024), d.count == 1024, d.prefix(3) == Data("DOS".utf8) else { return false }
            var s: UInt64 = 0; let b = [UInt8](d)
            for i in stride(from: 0, to: 1024, by: 4) { s += UInt64(b[i]) << 24 | UInt64(b[i + 1]) << 16 | UInt64(b[i + 2]) << 8 | UInt64(b[i + 3]); if s > 0xffff_ffff { s = s & 0xffff_ffff + 1 } }
            return s == 0xffff_ffff
        }
    }
    public func volumes(_ t: Titre) -> [String] { t.nature == .disquette ? ((try? disquettes(t)) ?? []).map { VolumeAmiga($0)?.nom ?? "" } : [] }

    // MARK: Programmes

    public struct Programme: Sendable, Equatable, Identifiable { public var id: String { chemin }; public let chemin: String, octets: Int64, note: Int }
    static let annexes = ["more", "smore", "ppmore", "muchmore", "installer", "install", "readme", "multiview", "amigaguide", "lha", "lzx", "iconx", "execute", "setup", "config", "prefs", "uninstall", "sysinfo", "whdload", "diskmag"]
    /// Programmes Amiga d'un dossier, le plus vraisemblable d'abord : icône d'outil, nom proche du titre, taille.
    public static func programmes(dans d: URL, titre: String) -> [Programme] {
        guard let e = FileManager.default.enumerator(at: d, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey], options: [.skipsHiddenFiles]) else { return [] }
        let base = d.resolvingSymlinksInPath().path + "/"
        func net(_ s: String) -> String { s.lowercased().filter { $0.isLetter || $0.isNumber } }
        let but = net(titre); var r: [Programme] = []
        for case let u as URL in e {
            guard let v = try? u.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]), v.isRegularFile == true, let n = v.fileSize, n > 32,
                  let h = try? FileHandle(forReadingFrom: u), let t = try? h.read(upToCount: 4), t.elementsEqual([0, 0, 3, 0xf3]) else { continue }
            try? h.close()
            let c = u.resolvingSymlinksInPath().path; guard c.hasPrefix(base) else { continue }
            let rel = String(c.dropFirst(base.count)), nom = net((u.lastPathComponent as NSString).deletingPathExtension), bas = rel.lowercased()
            if bas.hasSuffix(".library") || bas.hasSuffix(".device") || bas.hasSuffix(".datatype") || bas.hasSuffix(".info") || bas.contains("/libs/") || bas.hasPrefix("libs/") || bas.hasSuffix(".slave") { continue }
            var note = min(20, n / 20_000)
            if let i = try? Data(contentsOf: URL(fileURLWithPath: u.path + ".info")), i.count > 0x30, i.starts(with: [0xe3, 0x10]) { note += i[i.startIndex + 0x30] == 3 ? 40 : 10 }   // 3 : icône d'outil
            if !but.isEmpty, !nom.isEmpty { if nom == but { note += 40 } else if but.contains(nom) && nom.count > 3 || nom.contains(but) { note += 38 } else if zip(nom, but).prefix(while: { $0 == $1 }).count > 3 { note += 12 } }
            if annexes.contains(where: { nom == $0 || nom.hasPrefix("install") }) { note -= 60 }
            if bas.hasSuffix(".exe") { note += 5 }
            note -= 4 * rel.filter { $0 == "/" }.count
            r.append(Programme(chemin: rel, octets: Int64(n), note: note))
        }
        return r.sorted { $0.note != $1.note ? $0.note > $1.note : $0.chemin < $1.chemin }
    }
    /// Image de disque dur sans script de démarrage : le jeu y est installé, mais rien ne le lance.
    public func sansDemarrage(_ t: Titre) -> Bool {
        guard t.nature == .disqueDur, !Self.disqueSysteme(t), t.octets < 200 << 20, let d = try? contenu(t) else { return false }
        return !["S/Startup-Sequence", "s/startup-sequence"].contains { FileManager.default.fileExists(atPath: d.appendingPathComponent($0).path) }
    }
    public func contenu(_ t: Titre) throws -> URL {
        let fm = FileManager.default, d = atelier(t).appendingPathComponent("contenu", isDirectory: true)
        if fm.fileExists(atPath: d.path) { return d }
        let tmp = try dossiers.neuf(), f = tmp.appendingPathComponent("archive")
        defer { try? fm.removeItem(at: tmp) }
        try sortir(t.id, vers: f)
        let x = tmp.appendingPathComponent("x", isDirectory: true)
        if t.nature == .programme {
            try fm.createDirectory(at: x, withIntermediateDirectories: true)
            try fm.moveItem(at: f, to: x.appendingPathComponent((Chemin.membre(t.id) as NSString).lastPathComponent.nomSur))
        } else if t.nature == .disqueDur { guard let v = VolumeAmiga(f) else { throw ErreurAmiga("err.programme", t.nom) }; try v.sortir(vers: x) } else { try Archives.extraire(f, vers: x) }
        try fm.createDirectory(at: atelier(t), withIntermediateDirectories: true)
        try fm.moveItem(at: x, to: d)            // d'un seul coup : jamais de contenu à moitié extrait
        return d
    }

    // MARK: Système AROS

    /// Système AROS livré avec l'appli, déplié une fois. Les titres le montent en lecture seule ; seul le bureau y écrit.
    /// Le bureau modifie le sien (polices, réglages), ce qui empêchait ensuite des jeux de démarrer : chacun sa copie.
    public func systemeAros(bureau: Bool) throws -> URL {
        Self.verrouAros.lock(); defer { Self.verrouAros.unlock() }
        let fm = FileManager.default, d = dossiers.aros.appendingPathComponent(bureau ? "Systeme" : "Titres", isDirectory: true)
        if fm.fileExists(atPath: d.appendingPathComponent("C/Assign").path) { return d }
        let t = try dossiers.neuf(); defer { try? fm.removeItem(at: t) }
        let x = t.appendingPathComponent("x", isDirectory: true)
        try Archives.extraire(ressources.appendingPathComponent("aros-systeme.zip"), vers: x)
        try fm.createDirectory(at: dossiers.aros, withIntermediateDirectories: true)
        if fm.fileExists(atPath: d.path) { try fm.removeItem(at: d) }
        try fm.moveItem(at: x, to: d); return d
    }
    /// Dossier de ROM du moteur : AROS toujours présent, plus la ROM choisie.
    /// AROS a son propre dossier : le moteur préfère sinon tout Kickstart d'origine qu'il y trouve.
    func roms(_ r: RomTrouvee?, etendue: RomTrouvee? = nil) throws -> (URL, URL?) {
        let fm = FileManager.default, d = dossiers.moteur.appendingPathComponent(r == nil ? "ROM-AROS" : "ROM", isDirectory: true); try fm.createDirectory(at: d, withIntermediateDirectories: true)
        for f in ["aros-rom.bin", "aros-ext.bin"] {
            let b = d.appendingPathComponent(f); if !fm.fileExists(atPath: b.path) { try fm.copyItem(at: ressources.appendingPathComponent(f), to: b) }
        }
        guard let r else { return (d, nil) }
        let b = d.appendingPathComponent(String(format: "kick-%08x.rom", r.crc))
        if !fm.fileExists(atPath: b.path) { try sortir(r.chemin, vers: b) }
        // Une console a deux ROM ; le moteur cherche la seconde sous ces noms.
        let e = d.appendingPathComponent(etendue?.type == "EXTCDTV" ? "cdtvext.rom" : "cd32ext.rom"); if let etendue, !fm.fileExists(atPath: e.path) { try sortir(etendue.chemin, vers: e) }
        // ROM chiffrée d'Amiga Forever : sa clé doit être à côté.
        if !r.chemin.contains("!") { let k = racine.appendingPathComponent(Chemin.fichier(r.chemin)).deletingLastPathComponent().appendingPathComponent("rom.key"), kb = d.appendingPathComponent("rom.key"); if fm.fileExists(atPath: k.path), !fm.fileExists(atPath: kb.path) { try? fm.copyItem(at: k, to: kb) } }
        return (d, b)
    }

    // MARK: Choix automatiques

    /// Workbench ou AmigaOS 68k qu'une machine peut démarrer. Les disquettes Kickstart de l'Amiga 1000 n'en sont pas.
    public static func disqueSysteme(_ t: Titre) -> Bool {
        guard t.nature == .disquette || t.nature == .disqueDur else { return false }
        if let w = DisqueSysteme((Chemin.membre(t.id) as NSString).lastPathComponent) { return w.role == 1 }
        let n = (t.nom + " " + t.id).lowercased()
        return n.range(of: "kickstart") == nil && n.range(of: #"\b(workbench|amiga ?os|amiga ?sys\d?)\b|\bwb ?[123]\b"#, options: .regularExpression) != nil
    }

    /// Une archive de programme démarre sous AROS, dont elle emprunte les commandes et les bibliothèques, sauf si la machine impose un Kickstart.
    public static func kickstart(_ m: Machine, _ l: [RomTrouvee], pour t: Titre?) -> RomTrouvee? {
        if let t, t.support != "WHDLoad", t.nature.archive || t.nature == .programme, m.kickstart.isEmpty {
            // Une démo parle directement aux puces et au Kickstart de l'époque : un vrai, 3.x, lui convient mieux.
            return t.genre == .demo ? kickstart(m, l).flatMap { $0.version.hasPrefix("3") ? $0 : nil } : nil
        }
        // Un Workbench demande un Kickstart de sa génération : 1.x, 2.x ou 3.x.
        if let t, m.kickstart.isEmpty, let v = DisqueSysteme.version(t) { return generation(m, l, v) ?? kickstart(m, l) }
        return kickstart(m, l)
    }
    /// ROM la mieux adaptée à une machine parmi celles du dossier ; nil : AROS.
    public static func kickstart(_ m: Machine, _ l: [RomTrouvee]) -> RomTrouvee? {
        if m.kickstart == "aros" { return nil }
        if let c = UInt32(m.kickstart, radix: 16), let r = l.first(where: { $0.crc == c }) { return r }
        if m.console, etendue(m, l) == nil { return nil }        // sans sa seconde ROM, une console reste noire
        let ordre: [String: [String]] = ["A500": ["1.3", "1.2", "2.4", "3.1"], "A600": ["2.5", "3.1"], "A1200": ["3.1", "3.2", "3.0"], "A4000": ["3.1", "3.2", "3.0"], "CD32": ["3.1"], "CDTV": ["1.3"]]
        let k = pourModele(m, l)
        for v in ordre[m.modele] ?? [] { if let r = k.first(where: { $0.version == v }) { return r } }
        return k.first
    }
    /// Un CDTV a le Kickstart 1.3 d'un Amiga 500.
    private static func pourModele(_ m: Machine, _ l: [RomTrouvee]) -> [RomTrouvee] { l.filter { $0.type.hasPrefix("KICK") && $0.modeles.contains { $0.hasPrefix(m.modele == "CDTV" ? "A500" : m.modele) } && (m.modele != "CDTV" || $0.version == "1.3") } }
    static func etendue(_ m: Machine, _ l: [RomTrouvee]) -> RomTrouvee? {
        guard m.console else { return nil }; let k = l.filter { $0.type == "EXT" + m.modele }
        return m.modele == "CDTV" ? k.first { $0.version == "1.0" } ?? k.first { $0.modeles == ["CDTV"] } : k.first
    }
    public static func generation(_ m: Machine, _ l: [RomTrouvee], _ v: String) -> RomTrouvee? {
        pourModele(m, l).filter { $0.version.prefix(1) == v.prefix(1) }.max { $0.version.localizedStandardCompare($1.version) == .orderedAscending }
    }
    /// Disques système que cette machine peut démarrer avec les ROM présentes, le plus récent d'abord.
    public static func disquesSysteme(_ m: Machine, _ l: [Titre], roms: [RomTrouvee]) -> [Titre] {
        guard !m.ppc, !m.console else { return [] }
        return l.filter { t in disqueSysteme(t) && (DisqueSysteme.version(t).map { generation(m, roms, $0) != nil } ?? (m.puces == "aga" && kickstart(m, roms) != nil)) }
            .sorted { a, b in let x = DisqueSysteme.version(a) ?? "0", y = DisqueSysteme.version(b) ?? "0"; return x == y ? a.nom < b.nom : x.localizedStandardCompare(y) == .orderedDescending }
    }
    /// Machine conseillée pour un titre, d'après sa rubrique et sa description.
    public static func machine(_ t: Titre) -> String {
        let s = (t.resume + " " + t.nom + " " + (t.fiche ?? "") + " " + t.id).lowercased()
        if t.nature == .cd {
            if s.range(of: #"amiga ?os[ ._-]*4|sam4[46]0|pegasos|aros.*ppc"#, options: .regularExpression) != nil { return "sam460" }
            if s.contains("aros") { return "a4000" }
            return s.contains("cdtv") && !s.contains("cdtv compatible") ? "cdtv" : "cd32"        // les deux consoles partagent la même signature de disque
        }
        if let v = DisqueSysteme.version(t) { return v.hasPrefix("1") ? "a500" : v.hasPrefix("2") ? "a600" : "a1200" }
        if s.range(of: #"0[46]0\b|68060|68040|\bwos\b|warp"#, options: .regularExpression) != nil { return "a1200x" }
        // Un disque dur système déjà installé : le plus rapide, avec carte graphique.
        if systemeInstalle(t) { return "a1200x" }
        // Les démos AGA livrées en archive visent en général un 68060 et beaucoup de mémoire.
        if t.genre == .demo, t.nature.archive, s.contains("aga") { return "a1200x" }
        if s.contains("aga") || t.nature == .disqueDur { return "a1200" }
        // L'Amiga 1200 date de la fin de 1992 : avant, ou sans date connue, une disquette vise l'Amiga 500, et ses polygones débordent sur une machine plus rapide.
        if t.nature == .disquette, s.contains("ocs") || s.contains("ecs") || (t.annee ?? 1985) <= 1993 || s.range(of: #"\(19(8\d|9[0-3])\)"#, options: .regularExpression) != nil { return "a500" }
        return "a1200"
    }

    // MARK: Arguments

    static func citer(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "*", with: "**").replacingOccurrences(of: "\"", with: "*\"") + "\"" }
    static func script(programme: String, sous: String, libs: Bool) -> String {
        var l = ["AROS:C/Assign C: AROS:C", "Assign L: AROS:L", "Assign LIBS: AROS:Libs", "Assign LIBS: AROS:Classes ADD", "Assign DEVS: AROS:Devs", "Assign FONTS: AROS:Fonts", "Assign ENVARC: AROS:Prefs/Env-Archive",
                 "Assign LOCALE: AROS:Locale", "MakeDir RAM:T RAM:ENV RAM:Clipboards", "Assign T: RAM:T", "Assign ENV: RAM:ENV", "Assign CLIPS: RAM:Clipboards"]
        if libs { l.append("Assign LIBS: TITRE:libs ADD") }
        return (l + ["Stack 200000", "CD " + citer("TITRE:" + sous), citer(programme), ""]).joined(separator: "\n")
    }
    /// Kickstart d'origine (2.0 ou plus) : seules ses commandes internes sont disponibles, sans Workbench.
    static func scriptOrigine(programme: String, sous: String, libs: Bool) -> String { ["Stack 100000", "CD " + citer("TITRE:" + sous), citer(programme), ""].joined(separator: "\n") }
    private static let verrouAros = NSLock()
    static func s(_ v: String) -> [String] { ["-s", v] }
    /// Une virgule ou un guillemet dans un chemin casserait la syntaxe d'Amiberry : on passe par un lien au nom simple.
    func simple(_ u: URL) throws -> String {
        if u.path.rangeOfCharacter(from: CharacterSet(charactersIn: ",\"")) == nil { return u.path }
        let d = dossiers.moteur.appendingPathComponent("Liens", isDirectory: true); try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        let l = d.appendingPathComponent(Self.cle(u.path) + "." + u.pathExtension); try? FileManager.default.removeItem(at: l)
        try FileManager.default.createSymbolicLink(at: l, withDestinationURL: u); return l.path
    }
    static func materiel(_ m: Machine, aros: Bool, programme: Bool, zorro2: Bool = false) -> (modele: String, args: [String]) {
        var a: [String] = []
        // Sous AROS, des programmes se figent au hasard avec un 68020 (3 démarrages sur 12) et jamais avec un 68030 (17 sur 17).
        var cpu = aros && programme ? max(68030, m.cpu) : m.cpu
        // Le calcul flottant d'un 68060 reste coupé tant que 68060.library n'est pas chargée : un Kickstart d'origine plante. Le 68040 émulé va aussi vite.
        if !aros { cpu = min(68040, cpu) }
        a += s("cpu_model=\(cpu)"); if cpu >= 68040 { a += s("fpu_model=\(cpu)") } else if cpu == 68030 { a += s("fpu_model=68882") }
        a += s("chipset=\(m.puces)")
        if m.exacte { a += s("cpu_speed=real") } else { a += s("cpu_speed=max"); if cpu >= 68020 { a += s("cachesize=16384") } }
        // Le profil A1200 du moteur est précis au cycle : sans ces lignes, il coupe l'accélérateur en silence et un 68060 se traîne.
        if !m.exacte && cpu >= 68020 || cpu >= 68030 { a += s("cycle_exact=false") }
        if cpu >= 68030 { a += s("cpu_24bit_addressing=false") }
        var rapide = m.memoire; if aros && programme { rapide = max(rapide, 8) }        // AROS occupe plus de mémoire qu'un Kickstart d'époque
        // Une carte graphique Zorro II partage les 8 Mo de cet espace avec la mémoire rapide : avec les deux, l'écran reste noir.
        if zorro2 && cpu >= 68030 { a += s("mbresmem_size=\([16, 32, 64, 128].first { $0 >= rapide } ?? 128)") + s("fastmem_size=0") }
        else if zorro2 { a += s("fastmem_size=\([4, 2, 1, 0].first { $0 <= rapide } ?? 0)") }
        else if rapide > 8 && cpu >= 68030 { a += s("mbresmem_size=\(min(128, rapide))") + s("fastmem_size=8") } else { a += s("fastmem_size=\([8, 4, 2, 1, 0].first { $0 <= rapide } ?? 0)") }
        if m.modele == "A500" { a += s("bogomem_size=2") }
        if m.large == true, m.cpu < 68020, !m.console { a += s("chipset=ecs_agnus") + s("chipmem_size=4") + s("bogomem_size=0") + s("fastmem_size=8") }
        return (m.modele, a)
    }

    public struct Reglages: Sendable { public var stereo = 7, filtre = "emulated", lecteur = false, recadrage = true
        public init(stereo: Int = 7, filtre: String = "emulated", lecteur: Bool = false, recadrage: Bool = true) { self.stereo = stereo; self.filtre = filtre; self.lecteur = lecteur; self.recadrage = recadrage } }

    /// Bureau d'appui : un Workbench du dossier, sinon celui d'AROS. Sa priorité dépasse celle du lecteur : il démarre d'abord, puis montre le disque.
    private func bureauPour(_ t: Titre, _ m: inout Machine, aros: Bool) throws -> [String] {
        m.exacte = false; m.cpu = 68040; m.memoire = max(32, m.memoire); var pose: URL?
        if aros { let x = try systemeAros(bureau: true); try preparerBureau(x, m); pose = x }
        else { for w in bureaux where Self.workbenchColore(w, m) { if let x = try poserWorkbench(w, m) { pose = x; break } } }
        guard let sys = pose else { throw ErreurAmiga("err.programme", t.nom) }
        return Self.s("filesystem2=rw,DH0:Workbench:" + (try simple(sys)) + ",10")
    }
    public func plan(_ t: Titre?, machine m: Machine, roms l: [RomTrouvee], reglages r: Reglages = Reglages()) throws -> Plan {
        if m.ppc { return try planPPC(t, m) }
        let kick = Self.kickstart(m, l, pour: t), (dossierRom, fichierRom) = try roms(kick, etendue: Self.etendue(m, l)), aros = kick == nil
        let garde = parties(t?.id ?? "machine:" + m.id); try FileManager.default.createDirectory(at: garde, withIntermediateDirectories: true)
        // joyport_order=12 : la manette 2 du frontal va au port 2 de l'Amiga ; la valeur « auto » la débranche.
        var o = ["amiberry_audio_rate=48000", "amiberry_joyport_order=12", "amiberry_stereo_separation=\(r.stereo)", "amiberry_sound_filter=\(r.filtre)", "amiberry_crop_overscan=disabled", "cadrage=\(r.recadrage ? 1 : 0)"], a: [String] = []
        var programme = false, bureau = t == nil || Self.systemeInstalle(t), m = m
        if bureau || Self.workbenchColore(t, m), !m.console, !aros { m.exacte = false; m.cpu = 68040; m.memoire = max(32, m.memoire) }
        if Self.workbenchColore(t, m), let sys = try poserWorkbench(t!, m) {
            a += Self.s("filesystem2=rw,DH0:Workbench:" + (try simple(sys)) + ",0"); programme = true; bureau = true
        } else { switch t?.nature {
        case .disquette:
            let d = try disquettes(t!), liste = atelier(t!).appendingPathComponent("disquettes.m3u")
            try d.map(\.path).joined(separator: "\n").write(to: liste, atomically: true, encoding: .utf8); o.append("contenu=" + liste.path)
            if m.appui == true { a += try bureauPour(t!, &m, aros: aros); bureau = true; programme = true }
        case .cd: o.append("contenu=" + (try simple(try disqueCD(t!))))
        case .disqueDur where m.appui != true && (t!.programme ?? t!.config?.programme) == nil:
            var c = racine.appendingPathComponent(Chemin.fichier(t!.id))
            // Un essai en arrière-plan travaille sur une copie : il peut être coupé en pleine écriture.
            if essai, !t!.id.contains("!") { let k = atelier(t!).appendingPathComponent("essai.hdf"); try FileManager.default.createDirectory(at: atelier(t!), withIntermediateDirectories: true); if !FileManager.default.fileExists(atPath: k.path) { try FileManager.default.copyItem(at: c, to: k) }; c = k }
            if t!.id.contains("!") { c = atelier(t!).appendingPathComponent("disque." + Self.extension_(t!.id)); if !FileManager.default.fileExists(atPath: c.path) { try FileManager.default.createDirectory(at: atelier(t!), withIntermediateDirectories: true); try sortir(t!.id, vers: c) } }
            let h = try FileHandle(forReadingFrom: c), rdb = (0..<16).contains { i in (try? h.seek(toOffset: UInt64(i * 512))) != nil && ((try? h.read(upToCount: 4)) ?? nil) == Data("RDSK".utf8) }; try? h.close()
            a += Self.s("hardfile2=rw,DH0:" + (try simple(c)) + (rdb ? ",0,0,0,512,0" : ",32,1,2,512,0")); programme = true
        case .zip, .lha, .sept, .rar, .programme, .gzip, .disqueDur:
            let d = try contenu(t!)
            if m.appui == true {
                let nom = t!.nom.folding(options: .diacriticInsensitive, locale: nil).filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == " ") }.prefix(24)
                a += try bureauPour(t!, &m, aros: aros) + Self.s("filesystem2=rw,DH1:\(nom.isEmpty ? "Titre" : String(nom)):" + (try simple(d)) + ",0"); bureau = true; programme = true; break
            }
            if t!.support == "WHDLoad" {
                guard !aros else { throw ErreurAmiga("err.whdload.rom") }
                a += Self.s("filesystem2=rw,DH0:AMORCE:" + (try simple(try amorceWHDLoad(t!, d, l))) + ",5") + Self.s("filesystem2=rw,DH2:TITRE:" + (try simple(d)) + ",0"); programme = true; break
            }
            guard let p = t!.programme ?? t!.config?.programme ?? Self.programmes(dans: d, titre: t!.nom).first?.chemin else { throw ErreurAmiga("err.programme", t!.nom) }
            let am = atelier(t!).appendingPathComponent("amorce/S", isDirectory: true); try FileManager.default.createDirectory(at: am, withIntermediateDirectories: true)
            let libs = ((try? FileManager.default.contentsOfDirectory(atPath: d.path)) ?? []).contains { $0.lowercased() == "libs" }
            // Les noms Amiga sont en Latin-1.
            let texte = (aros ? Self.script : Self.scriptOrigine)( (p as NSString).lastPathComponent, (p as NSString).deletingLastPathComponent, libs)
            guard let b = texte.data(using: .isoLatin1, allowLossyConversion: true) else { throw ErreurAmiga("err.programme", p) }
            try b.write(to: am.appendingPathComponent("Startup-Sequence"), options: .atomic)
            // Sans AROS, LIBS: désigne le volume de démarrage : les bibliothèques du titre y sont recopiées.
            if !aros, libs, let n = (try? FileManager.default.contentsOfDirectory(atPath: d.path))?.first(where: { $0.lowercased() == "libs" }) {
                let c = am.deletingLastPathComponent().appendingPathComponent("Libs"); if !FileManager.default.fileExists(atPath: c.path) { try FileManager.default.copyItem(at: d.appendingPathComponent(n), to: c) }
            }
            a += Self.s("filesystem2=rw,DH0:AMORCE:" + (try simple(am.deletingLastPathComponent())) + ",5") + Self.s("filesystem2=ro,DH1:AROS:" + (try simple(try systemeAros(bureau: false))) + ",0") + Self.s("filesystem2=rw,DH2:TITRE:" + (try simple(d)) + ",0")
            programme = true
        case .rom, .musique, .image, .video, .document: throw ErreurAmiga("err.lancer", t!.nom)
        case nil:
            if aros {
                let sys = try systemeAros(bureau: true); try preparerBureau(sys, m)
                a += Self.s("filesystem2=rw,DH0:System:" + (try simple(sys)) + ",0"); programme = true
            }
        } }
        // Carte graphique : pour les bureaux et les disques durs. Les jeux sur disquette ne s'en servent pas, et elle empêche les sauvegardes d'état.
        let carte = bureau || t?.nature == .disqueDur ? m.carteBranchee(bureauAros: t == nil ? aros : bureau) : nil
        if let carte {
            a += Self.s("gfxcard_type=" + carte.type) + Self.s("gfxcard_size=\(carte.memoire)")
            // Un système installé retrouve l'écran qu'il a enregistré, dans tous les formats de couleurs. 15 définitions au plus.
            let d = m.definition(carte); o.append("modes=" + (["\(d.0)x\(d.1)"] + (t == nil ? [] : ["640x480", "800x600", "1024x768", "1280x1024", "1600x1200", "1680x1050"]) + carte.ecrans).joined(separator: ","))
            if t != nil { a += Self.s("rtg_modes=830") }
            // Les écrans de Mac vont à 60 Hz : à 50, une image sur cinq serait doublée et le pointeur avancerait par à-coups.
            if bureau { a += Self.s("ntsc=true") }
        }
        // Le bureau AROS s'ouvre en 25 s avec un 68040 et 16 Mo ; il lui faut plus d'une minute à la vitesse d'origine ou avec un 68030.
        if t == nil && aros { m.exacte = false; m.cpu = max(68040, m.cpu); m.memoire = max(16, m.memoire) }
        let h = Self.materiel(m, aros: aros, programme: programme || aros, zorro2: carte?.zorro2 ?? false)
        o.append("amiberry_model=" + (m.modele == "A500" && m.memoire == 0 ? "A500" : m.modele))
        if let f = fichierRom { o.append("amiberry_kickstart=" + f.path) }
        a = h.args + a
        if r.lecteur { a += Self.s("floppy0sound=1") + Self.s("floppy0soundvolume_disk=33") }
        return Plan(options: o, arguments: a, roms: dossierRom, sauvegardes: garde, aros: aros)
    }

    public func oublier(_ t: Titre) throws { let a = atelier(t); if FileManager.default.fileExists(atPath: a.path) { try FileManager.default.removeItem(at: a) } }
    /// Oublie la copie de travail d'un titre ; elle sera refaite au prochain lancement.
    public func remettreANeuf(_ t: Titre) throws {
        let a = atelier(t); if FileManager.default.fileExists(atPath: a.path) { try FileManager.default.removeItem(at: a) }
    }
}
public extension Preparation {
    /// Contenu d'un titre à écouter ou à regarder : archive extraite, ou fichier seul copié.
    func contenuMedia(_ t: Titre) throws -> URL {
        if t.nature.archive { return try contenu(t) }
        if !t.id.contains("!"), t.nature == .video || t.nature == .document { return racine.appendingPathComponent(Chemin.fichier(t.id)) }        // des centaines de Mo : lu sur place
        let d = atelier(t).appendingPathComponent("contenu", isDirectory: true), u = d.appendingPathComponent((Chemin.membre(t.id) as NSString).lastPathComponent.nomSur)
        if !FileManager.default.fileExists(atPath: u.path) { try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true); try sortir(t.id, vers: u) }
        return d
    }
}
