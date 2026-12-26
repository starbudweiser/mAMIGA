import Foundation

public enum Genre: String, Codable, CaseIterable, Sendable {
    case systeme, disque, jeu, programme, demo, musique, image, rom
    /// Sous-dossier du dossier Amiga où se rangent les téléchargements.
    public var dossier: String {
        switch self {
        case .systeme: return "Systèmes"
        case .disque: return "Disques durs"
        case .jeu: return "Jeux"
        case .programme: return "Programmes"
        case .demo: return "Démos"
        case .musique: return "Musique"
        case .image: return "Images"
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
            (.musique, ["musi", "mods", "sound"]), (.image, ["image", "pict", "immagin", "imagen"])]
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
    case disquette, disqueDur, cd, rom, musique, programme, image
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
    public init(id: String, nom: String, modele: String, cpu: Int, memoire: Int, puces: String, kickstart: String = "", exacte: Bool) {
        self.id = id; self.nom = nom; self.modele = modele; self.cpu = cpu; self.memoire = memoire; self.puces = puces; self.kickstart = kickstart; self.exacte = exacte
    }
    public static let modeles: [Machine] = [
        Machine(id: "a500", nom: "Amiga 500", modele: "A500", cpu: 68000, memoire: 0, puces: "ocs", exacte: true),
        Machine(id: "a1200", nom: "Amiga 1200", modele: "A1200", cpu: 68020, memoire: 8, puces: "aga", exacte: true),
        Machine(id: "a1200x", nom: "Amiga 1200, 68060", modele: "A1200", cpu: 68060, memoire: 128, puces: "aga", exacte: false),
        Machine(id: "a4000", nom: "Amiga 4000", modele: "A4000", cpu: 68040, memoire: 64, puces: "aga", exacte: false),
        Machine(id: "cd32", nom: "CD32", modele: "CD32", cpu: 68020, memoire: 8, puces: "aga", exacte: true),
        Machine(id: "a600", nom: "Amiga 600", modele: "A600", cpu: 68000, memoire: 4, puces: "ecs", exacte: true)]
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
