import Foundation

public enum Genre: String, Codable, CaseIterable, Sendable {
    case systeme, disque, jeu, programme, demo, musique, image, video, document, rom
    /// S'ouvre dans l'appli, sans machine.
    public var media: Bool { [.musique, .image, .video, .document].contains(self) }
    /// Sous-dossier du dossier Amiga où se rangent les téléchargements.
    public var dossier: String {
        switch self {
        case .systeme: return "SYSTÈMES"
        case .disque: return "DISQUES DURS"
        case .jeu: return "JEUX"
        case .programme: return "PROGRAMMES"
        case .demo: return "DÉMOS"
        case .musique: return "MUSIQUE"
        case .image: return "IMAGES"
        case .video: return "VIDÉOS"
        case .document: return "DOCUMENTS"
        case .rom: return "ROM"
        }
    }
    /// Genre d'après un nom de dossier, quelle que soit la langue.
    public static func depuis(dossier nom: String) -> Genre? {
        let n = nom.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
        let mots: [(Genre, [String])] = [
            (.rom, ["rom", "kickstart", "bios"]), (.systeme, ["system", "workbench", "amigaos", "aros"]),
            (.disque, ["disques durs", "hard", "hdf", "discos duros", "dischi"]), (.demo, ["demo"]),
            (.jeu, ["jeu", "game", "juego", "gioc", "whdload"]), (.programme, ["program", "appli", "util", "tool", "logiciel"]),
            (.musique, ["musi", "mods", "sound"]), (.image, ["image", "pict", "immagin", "imagen"]), (.video, ["video"]), (.document, ["document", "manual", "manuel"])]
        return mots.first { $0.1.contains { n.hasPrefix($0) || n.contains(" " + $0) } }?.0
    }
}

public enum Droit: String, Codable, Sendable { case libre, original, page }

/// Une fiche du catalogue.
public struct Fiche: Identifiable, Hashable, Sendable {
    public var id: String
    public var titre: String
    public var auteur: String
    public var genre: Genre
    public var rubrique: String
    public var resume: String
    public var source: String
    public var octets: Int64
    public var droit: Droit
    public var url: String
    public var page: String
    public var image: String
    public var annee: Int
    public var type = ""               // type de jeu, de programme ou de démo
    public var votes = 0               // votes de la scène (Pouët), pour classer
    public init(id: String, titre: String, auteur: String = "", genre: Genre, rubrique: String = "", resume: String = "", source: String,
                octets: Int64 = 0, droit: Droit = .libre, url: String = "", page: String = "", image: String = "", annee: Int = 0) {
        self.id = id; self.titre = titre; self.auteur = auteur; self.genre = genre; self.rubrique = rubrique; self.resume = resume
        self.source = source; self.octets = octets; self.droit = droit; self.url = url; self.page = page; self.image = image; self.annee = annee
    }
}

/// Nature d'un fichier, décidée par son contenu.
public enum Nature: String, Codable, Sendable {
    case zip, gzip, lha, sept = "7z", rar
    case disquette, disqueDur, cd, rom, musique, programme, image, video, document
    public var media: Bool { [.musique, .image, .video, .document].contains(self) }
    public var archive: Bool { [.zip, .gzip, .lha, .sept, .rar].contains(self) }
}

/// Un titre présent dans le dossier Amiga.
public struct Titre: Identifiable, Codable, Hashable, Sendable {
    public var id: String              // chemin relatif du premier fichier, « ! » avant le chemin dans l'archive
    public var nom: String
    public var genre: Genre
    public var nature: Nature
    public var disques: [String]       // toutes les disquettes ou parties, dans l'ordre
    public var octets: Int64
    public var ajoute: Date
    public var auteur = ""
    public var resume = ""
    public var source = ""
    public var image = ""
    public var favori = false
    public var lance: Date?
    public var secondes = 0
    public var machine: String?        // machine choisie par l'utilisateur
    public var programme: String?      // programme choisi par l'utilisateur
    public var fiche: String?
    public var annee: Int?
    public var type: String?           // voir Classement
    public var reference: String?      // jeu du catalogue embarqué
    public var nomTrouve: String?      // nom retrouvé pendant la configuration
    public var copies: [[String]]?     // autres copies du même titre, la plus sûre d'abord
    public var config: Config?         // réglage trouvé automatiquement
    public var support: String?        // « WHDLoad » pour un jeu installé, nil sinon
    public init(id: String, nom: String, genre: Genre, nature: Nature, disques: [String], octets: Int64, ajoute: Date = Date()) {
        self.id = id; self.nom = nom; self.genre = genre; self.nature = nature; self.disques = disques; self.octets = octets; self.ajoute = ajoute
    }
}

public struct Machine: Identifiable, Codable, Hashable, Sendable {
    public var id: String
    public var nom: String
    public var modele: String          // A500, A600, A1200, A4000, CD32
    public var cpu: Int
    public var memoire: Int            // Mo de mémoire rapide
    public var puces: String           // ocs, ecs, aga
    public var kickstart: String       // "" : choix automatique ; "aros" ; sinon empreinte de la ROM
    public var exacte: Bool            // vitesse d'origine
    // Champs ajoutés en 1.1, absents des machines enregistrées avant.
    public var accelerateur: String?   // nom de la carte accélératrice, qui fixe processeur et mémoire
    public var carte: String?          // carte graphique : nil = automatique, "aucune", sinon Carte.id
    public var ecran: String?          // définition du bureau, « 1920x1080 » ou "ecran" ; nil = celle de la carte
    public var bureau: String?         // nil = Magellan, "beos" = Magellan façon BeOS, "scalos", "wanderer" = bureau d'origine d'AROS
    public var depart: String?         // ce qu'ouvre « Démarrer » : nil = automatique, "bureau", "kickstart", sinon l'identifiant d'un disque système
    public var appui: Bool?            // le disque du titre s'ouvre depuis un Workbench du dossier, ou depuis le bureau AROS
    public var large: Bool?            // Amiga 500 porté à 2 Mo de mémoire graphique et 8 Mo rapides, pour les titres qui en demandent
    public init(id: String, nom: String, modele: String, cpu: Int, memoire: Int, puces: String, kickstart: String = "", exacte: Bool) {
        self.id = id; self.nom = nom; self.modele = modele; self.cpu = cpu; self.memoire = memoire; self.puces = puces; self.kickstart = kickstart; self.exacte = exacte
    }
    public static let modeles: [Machine] = [
        Machine(id: "a500", nom: "Amiga 500", modele: "A500", cpu: 68000, memoire: 0, puces: "ocs", exacte: true),
        Machine(id: "a1200", nom: "Amiga 1200", modele: "A1200", cpu: 68020, memoire: 8, puces: "aga", exacte: true),
        Machine(id: "a1200x", nom: "Amiga 1200, 68060", modele: "A1200", cpu: 68060, memoire: 128, puces: "aga", exacte: false),
        Machine(id: "a4000", nom: "Amiga 4000", modele: "A4000", cpu: 68040, memoire: 64, puces: "aga", exacte: false),
        Machine(id: "cd32", nom: "CD32", modele: "CD32", cpu: 68020, memoire: 0, puces: "aga", exacte: true),
        Machine(id: "cd32x", nom: "CD32 Plus", modele: "CD32", cpu: 68020, memoire: 8, puces: "aga", exacte: true),
        Machine(id: "cdtv", nom: "CDTV", modele: "CDTV", cpu: 68000, memoire: 0, puces: "ecs", exacte: true),
        Machine(id: "a600", nom: "Amiga 600", modele: "A600", cpu: 68000, memoire: 4, puces: "ecs", exacte: true),
        Machine(id: "sam460", nom: "Sam460 PowerPC", modele: "SAM460", cpu: 460, memoire: 512, puces: "ppc", exacte: false)]
}

/// Carte graphique émulée. Les cartes d'époque passent par leur pilote Picasso96, téléchargé depuis Aminet.
public struct Carte: Identifiable, Sendable {
    public let id: String, nom: String, type: String, memoire: Int, pilote: String?, zorro2: Bool, ecrans: [String]
    public var bits: Int { pilote == nil ? 24 : 16 }
    /// Définition choisie d'office.
    public var defaut: String { pilote == nil ? "1280x720" : ecrans[0] }
    public static let modernes = ["1024x768", "1280x720", "1440x900", "1600x900", "1920x1080", "1920x1200", "2560x1440"]
    public static let toutes: [Carte] = [
        Carte(id: "moderne", nom: "uaegfx", type: "ZorroIII", memoire: 32, pilote: nil, zorro2: false, ecrans: modernes),
        // La Picasso II+, la Piccolo et la Retina démarrent aussi, mais sans rien de plus et avec le même défaut de couleurs sous AROS.
        Carte(id: "PicassoII", nom: "Picasso II", type: "PicassoII", memoire: 2, pilote: "PicassoII", zorro2: true, ecrans: ["800x600"]),
        Carte(id: "CV64", nom: "CyberVision 64", type: "CV64_Z3", memoire: 4, pilote: "CyberVision", zorro2: false, ecrans: ["800x600", "1024x768"])]
}
/// Carte accélératrice : mAMIGA reprend son processeur et sa mémoire, sans la ROM du constructeur.
public struct Accelerateur: Sendable {
    public let nom: String, modele: String, cpu: Int, memoire: Int
    public static let tous: [Accelerateur] = [
        .init(nom: "GVP A530", modele: "A500", cpu: 68030, memoire: 8), .init(nom: "ACA630", modele: "A600", cpu: 68030, memoire: 32),
        .init(nom: "Blizzard 1230 IV", modele: "A1200", cpu: 68030, memoire: 64), .init(nom: "Apollo 1240", modele: "A1200", cpu: 68040, memoire: 32), .init(nom: "Blizzard 1260", modele: "A1200", cpu: 68060, memoire: 64),
        .init(nom: "Warp Engine", modele: "A4000", cpu: 68040, memoire: 128), .init(nom: "CyberStorm MK III", modele: "A4000", cpu: 68060, memoire: 128),
        .init(nom: "SX32 Pro", modele: "CD32", cpu: 68030, memoire: 64)]
}
public extension Machine {
    /// Machines enregistrées par une version d'avant : ajoute les nouveaux modèles. La CD32 avait 8 Mo de trop, qui laissaient des jeux sur un écran noir.
    static func completer(_ l: [Machine]) -> [Machine] {
        var m = l; if !m.contains(where: { $0.id == "cd32x" }), let i = m.firstIndex(where: { $0.id == "cd32" && $0.memoire == 8 && $0.accelerateur == nil }) { m[i].memoire = 0 }
        return m + modeles.filter { n in (n.ppc || ["cdtv", "cd32x"].contains(n.id)) && !m.contains { $0.id == n.id } }
    }
    /// Ce qu'ouvre la machine lancée seule. Un Kickstart d'origine sans disque système s'arrête à « insère une disquette » :
    /// le bureau fourni passe donc avant, sauf sur CDTV et CD32, qui ont leur écran d'accueil, ou si une ROM précise a été choisie.
    func departChoisi(_ l: [RomTrouvee], disques: [String] = []) -> String {
        guard !ppc else { return "bureau" }
        let rom = Preparation.kickstart(self, l) != nil
        switch depart {
        case "bureau": return "bureau"
        case "kickstart": return rom ? "kickstart" : "bureau"
        case let d? where disques.contains(d): return d
        default: return rom && (console || !kickstart.isEmpty) ? "kickstart" : "bureau"
        }
    }
    /// Machine à CD, avec une seconde ROM et son propre écran d'accueil.
    var console: Bool { modele == "CD32" || modele == "CDTV" }
    /// Ces bureaux manquent de couleurs sans carte graphique.
    var bureauColore: Bool { bureau == "scalos" || bureau == "beos" }
    /// Carte branchée. Automatique : la carte moderne, pour un bureau AROS sur 68030 ou plus, un bureau en couleurs ou une définition choisie.
    func carteBranchee(bureauAros: Bool) -> Carte? {
        if modele == "SAM460" { return nil }
        guard let carte, !carte.isEmpty else { return bureauAros && (cpu >= 68030 || bureauColore || ecran != nil) ? Carte.toutes[0] : nil }
        return Carte.toutes.first { $0.id == carte }
    }
    static func definition(_ s: String) -> (Int, Int)? {
        let v = s.split(separator: "x").compactMap { Int($0) }; guard v.count == 2, (320...2560).contains(v[0]), (200...1600).contains(v[1]) else { return nil }
        return (v[0], v[1])
    }
    /// Définition proposée par la carte, ou la première qu'elle accepte.
    func definition(_ c: Carte) -> (Int, Int) {
        if let ecran, let d = Self.definition(ecran), c.pilote == nil || c.ecrans.contains(ecran) { return d }
        return Self.definition(c.defaut)!
    }
    /// Définitions proposées pour le bureau ; "" est l'écran d'origine, sans carte graphique, et "ecran" celui du Mac.
    var definitions: [String] {
        if ppc { return ["640x480"] + Carte.modernes + ["ecran"] }
        if let c = Carte.toutes.first(where: { $0.id == carte }), c.pilote != nil { return c.ecrans }
        return (carte == "aucune" || cpu < 68030 && !bureauColore ? [""] : []) + Carte.modernes + ["ecran"]
    }
    var definitionChoisie: String {
        if ppc { return ecran ?? "1280x720" }
        guard let c = carteBranchee(bureauAros: true) else { return "" }
        return ecran.flatMap { definitions.contains($0) ? $0 : nil } ?? c.defaut
    }
    /// Une définition moderne branche la carte qu'il lui faut.
    mutating func poserDefinition(_ d: String) { ecran = d.isEmpty ? nil : d; if !d.isEmpty, carte == "aucune" { carte = nil } }
    /// La Sam460 demande une largeur multiple de 32.
    var ecranPPC: String { let d = Self.definition(definitionChoisie) ?? (1280, 720); return "\(max(640, d.0 / 32 * 32))x\(max(480, d.1))" }
}

public struct ErreurAmiga: LocalizedError, Equatable {
    public let cle: String; public let detail: String
    public init(_ cle: String, _ detail: String = "") { self.cle = cle; self.detail = detail }
    public var errorDescription: String? { L(cle, detail) }
}

public enum Taille {
    /// « Mo » en français, « MB » dans les autres langues.
    public static func unite(_ p: String) -> String { Langue.code == "fr" ? p + "o" : p.uppercased() + "B" }
    public static func texte(_ o: Int64) -> String {
        guard o > 0 else { return "" }
        let v = Double(o), l = Locale(identifier: Langue.code)
        if o < 1_000_000 { return Int(max(1, (v / 1e3).rounded())).formatted(.number.locale(l)) + "\u{a0}" + unite("k") }
        let g = o >= 1_000_000_000; return (v / (g ? 1e9 : 1e6)).formatted(.number.precision(.fractionLength(0...1)).locale(l)) + "\u{a0}" + unite(g ? "G" : "M")
    }
}
