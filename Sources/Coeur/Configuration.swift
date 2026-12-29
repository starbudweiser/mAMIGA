import Foundation

/// Réglage trouvé automatiquement pour un titre. Le choix de l'utilisateur l'emporte toujours.
public struct Config: Codable, Hashable, Sendable {
    public enum Etat: String, Codable, Sendable { case verifie, incertain, echec }
    public var machine: String, kickstart: String, programme: String?, disques: [String]?
    public var etat: Etat, motif: String, signature: String, date: Date
    public var large: Bool?            // Amiga 500 avec plus de mémoire
    public var appui: Bool?            // disque qui ne démarre pas seul, ouvert depuis un bureau
    public init(machine: String, kickstart: String, programme: String? = nil, disques: [String]? = nil, etat: Etat, motif: String = "", signature: String, date: Date = Date()) {
        self.machine = machine; self.kickstart = kickstart; self.programme = programme; self.disques = disques; self.etat = etat; self.motif = motif; self.signature = signature; self.date = date
    }
}

public enum ConfigAuto {
    public struct Candidat: Hashable, Sendable { public var machine: String, kickstart: String, programme: String?, disques: [String]? = nil, large: Bool? = nil
        public init(machine: String, kickstart: String, programme: String?, disques: [String]? = nil, large: Bool? = nil) { self.machine = machine; self.kickstart = kickstart; self.programme = programme; self.disques = disques; self.large = large }
        public var appui: Bool? = nil }
    /// À changer quand le choix des candidats ou la façon de juger change : les titres sont alors réessayés.
    static let regles = 4

    /// Change quand les ROM utiles changent : un titre raté est alors réessayé.
    public static func signature(_ l: [RomTrouvee]) -> String {
        "\(regles)-" + l.filter { $0.type.hasPrefix("KICK") || $0.type == "EXTCD32" }.map { String($0.crc, radix: 16) }.sorted().joined(separator: ".")
    }
    /// Titres à essayer dans l'émulateur. La musique et les images se lisent directement, le CD d'AROS ouvre le bureau livré.
    public static func concerne(_ t: Titre) -> Bool {
        !t.nature.media && !t.genre.media && t.nature != .rom && t.genre != .rom && !cdAros(t) && Preparation.machine(t) != "sam460"
    }
    public static func cdAros(_ t: Titre) -> Bool { (t.genre == .systeme || t.nature == .cd) && t.id.range(of: #"(?i)aros[^!]*m68k"#, options: .regularExpression) != nil }
    /// Réglage trouvé par d'anciennes règles, qui envoyaient des démos et des disques système sur la mauvaise machine.
    public static func perime(_ t: Titre) -> Bool { t.config.map { !$0.signature.hasPrefix("\(regles)-") && (t.genre == .demo && t.nature == .disquette || Preparation.systemeInstalle(t)) } ?? false }
    /// Faut-il (ré)essayer ce titre ? Un succès reste acquis tant que les règles ne changent pas.
    public static func aFaire(_ t: Titre, _ s: String) -> Bool {
        guard concerne(t), t.machine == nil else { return false }
        guard let c = t.config else { return true }
        return c.etat == .verifie ? !c.signature.hasPrefix("\(regles)-") : c.signature != s
    }

    /// Réglage à glisser devant les autres quand le titre dit lui-même ce qui lui manque.
    public static func remede(_ x: Message, apres c: Candidat, _ t: Titre, roms l: [RomTrouvee]) -> Candidat? {
        func rom(_ id: String) -> String { Machine.modeles.first { $0.id == id }.flatMap { Preparation.kickstart($0, l) }.map { String($0.crc, radix: 16) } ?? "aros" }
        func vers(_ id: String, _ large: Bool? = nil) -> Candidat { Candidat(machine: id, kickstart: rom(id), programme: c.programme, disques: c.disques, large: large) }
        switch x {
        case .memoire: return c.machine == "a500" && c.large == nil ? vers("a500", true) : vers(c.machine == "a1200" ? "a1200x" : "a1200")
        case .puces: return c.machine.hasPrefix("a1200") ? nil : vers("a1200")
        case .kick13: return c.machine == "a500" ? nil : vers("a500")
        case .kickstart: return c.machine.hasPrefix("a1200") ? nil : vers("a1200")
        // Un programme isolé qui plante sur un Amiga 1200 nu a souvent besoin de mémoire et d'un processeur plus rapide.
        case .panne: return (t.nature.archive || t.nature == .programme) && c.machine == "a1200" ? Candidat(machine: "a1200x", kickstart: c.kickstart, programme: c.programme) : nil
        default: return nil
        }
    }
    /// La machine a déjà ce que le programme réclame : le message n'est qu'une notice.
    public static func satisfait(_ x: Message, _ m: Machine) -> Bool {
        switch x { case .memoire: return m.large == true || m.id == "a1200x"; case .puces, .kickstart: return m.modele == "A1200"; default: return false }
    }
    /// Disquette de données, de sauvegarde ou de documentation : elle se glisse dans un jeu, elle ne démarre pas.
    public static func accessoire(_ t: Titre) -> Bool {
        t.nature == .disquette && t.id.range(of: #"(?i)\b(?:data|save|update|scenario|levels?|mission|character|accessor\w+|supplemental)[ _-]?dis[kc]|[\[(]docs?[\])]|\(disk (?:0?[2-9]|1\d|[b-h]) of"#, options: .regularExpression) != nil
    }
    /// Configurations à essayer, la plus vraisemblable d'abord ; six au plus.
    public static func candidats(_ t: Titre, roms l: [RomTrouvee], programmes: [String] = []) -> [Candidat] {
        let conseil = Preparation.machine(t); var r: [Candidat] = []
        func rom(_ id: String) -> String { Machine.modeles.first { $0.id == id }.flatMap { Preparation.kickstart($0, l) }.map { String($0.crc, radix: 16) } ?? "aros" }
        func ajouter(_ m: String, _ k: String, _ p: String? = nil) { let c = Candidat(machine: m, kickstart: k, programme: p); if !r.contains(c) { r.append(c) } }
        if t.support == "WHDLoad" { for m in ["a1200", "a1200x", "a4000"] where rom(m) != "aros" { ajouter(m, rom(m)) }; if r.isEmpty { ajouter("a1200", "aros") }; return r }
        if DisqueSysteme.version(t) != nil {
            for m in [conseil, "a1200", "a4000"] { if let x = Machine.modeles.first(where: { $0.id == m }), let k = Preparation.generation(x, l, DisqueSysteme.version(t)!) { ajouter(m, String(k.crc, radix: 16)) } }
            if r.isEmpty { ajouter(conseil, rom(conseil)) }; return r
        }
        if t.nature.archive || t.nature == .programme {
            let p1 = t.programme ?? programmes.first, p2 = t.programme == nil ? programmes.dropFirst().first : nil
            if t.genre == .demo, rom("a1200") != "aros" { ajouter(conseil == "a500" ? "a1200" : conseil, rom("a1200"), p1) }
            ajouter(conseil, "aros", p1)
            // Il faut un Kickstart 2.0 ou plus pour lancer un programme sans Workbench.
            if rom("a1200") != "aros" { ajouter(conseil == "a500" ? "a1200" : conseil, rom("a1200"), p1) }
            // Les démos récentes réclament un 68060 et leur Kickstart d'origine.
            if t.genre == .demo, rom("a1200x") != "aros" { ajouter(conseil == "a1200x" ? "a1200" : "a1200x", rom("a1200x"), p1) }
            ajouter(conseil == "a1200x" ? "a1200" : "a1200x", "aros", p1)
            if let p2 { ajouter(conseil, "aros", p2) }
        } else if t.nature == .cd { ajouter(conseil, rom(conseil)); ajouter("cd32", rom("cd32")); ajouter("cd32x", rom("cd32x")); ajouter("a1200", rom("a1200"))
        } else if t.nature == .disqueDur, !programmes.isEmpty {
            for p in programmes.prefix(3) { ajouter("a1200", rom("a1200"), p) }; ajouter("a1200x", rom("a1200x"), programmes[0])
        } else if t.nature == .disqueDur { if conseil == "a1200x" { ajouter(conseil, rom(conseil)) }; ajouter("a1200", rom("a1200")); ajouter("a4000", rom("a4000")); ajouter("a1200x", rom("a1200x")); ajouter("a1200", "aros")
        } else {
            ajouter(conseil, rom(conseil)); for m in ["a500", "a1200", "a600"] where rom(m) != "aros" { ajouter(m, rom(m)) }; ajouter(conseil, "aros")
            // Une autre copie du même titre vaut mieux qu'une troisième machine.
            for (i, c) in (t.copies ?? []).prefix(2).enumerated() { r.insert(Candidat(machine: conseil, kickstart: rom(conseil), programme: nil, disques: c), at: min(r.count, 2 + i)) }
            return Array(r.prefix(6))
        }
        return Array(r.prefix(5))
    }
}

/// Ce qu'on voit à l'écran, réduit à une grille de 64 × 48 points.
public struct Regard: Sendable, Equatable {
    public static let l = 64, h = 48
    public let points: [UInt32]
    /// Le dessin seul, sans ses marges : le même écran se reconnaît quel que soit le recadrage.
    public private(set) var forme: [UInt32] = []
    public init(_ p: [UInt32]) { points = p.map { $0 & 0xf0f0f0 } }
    public init(largeur: Int, hauteur: Int, _ pixel: (Int, Int) -> UInt32) {
        var p: [UInt32] = []; p.reserveCapacity(Self.l * Self.h)
        for y in 0..<Self.h { for x in 0..<Self.l { p.append(pixel((x * 2 + 1) * largeur / (Self.l * 2), (y * 2 + 1) * hauteur / (Self.h * 2))) } }
        self.init(p)
        let fond = pixel(2, hauteur / 2) & 0xf0f0f0; var a = largeur, b = -1, c = hauteur, d = -1
        for y in stride(from: 0, to: hauteur, by: 3) { for x in stride(from: 0, to: largeur, by: 3) where pixel(x, y) & 0xf0f0f0 != fond { a = min(a, x); b = max(b, x); c = min(c, y); d = max(d, y) } }
        guard b - a > 24, d - c > 24 else { return }
        for y in 0..<24 { for x in 0..<32 { forme.append(pixel(a + (x * 2 + 1) * (b - a) / 64, c + (y * 2 + 1) * (d - c) / 48) & 0xf0f0f0) } }
    }
    /// Part de l'écran qui n'est pas du fond, de 0 à 1.
    public var garni: Double { 1 - Double(comptes.values.max() ?? 0) / Double(max(1, points.count)) }
    /// Quelque chose est posé sur le bureau, sous la barre de titre.
    public var icones: Bool {
        let fond = points[Self.l * (Self.h / 2) + 1]; var n = 0
        for y in 6..<(Self.h - 1) { for x in 1..<(Self.l - 1) where points[y * Self.l + x] != fond { n += 1 } }
        return n >= 4 && n < points.count / 2
    }
    /// Nombre de couleurs vraiment présentes.
    public var couleurs: Int { comptes.values.filter { $0 >= 3 }.count }
    /// Part des points qui diffèrent, de 0 à 1.
    public func ecart(_ r: Regard) -> Double { guard points.count == r.points.count, !points.isEmpty else { return 1 }; return Double(zip(points, r.points).lazy.filter { $0 != $1 }.count) / Double(points.count) }
    /// Même écran d'attente : les dessins se recouvrent. Deux écrans presque noirs ne se ressemblent pas pour autant.
    func ressemble(_ r: Regard) -> Bool {
        if !forme.isEmpty, forme.count == r.forme.count, zip(forme, r.forme).lazy.filter({ $0 == $1 }).count > forme.count * 80 / 100 { return true }
        guard ecart(r) < 0.12, let fond = r.comptes.max(by: { $0.value < $1.value })?.key else { return false }
        var deux = 0, un = 0; for (a, b) in zip(points, r.points) { let x = a != fond, y = b != fond; if x && y { deux += 1 }; if x || y { un += 1 } }
        return un == 0 || deux * 2 > un
    }
    var comptes: [UInt32: Int] { points.reduce(into: [:]) { $0[$1, default: 0] += 1 } }
    /// Écran presque uni : rien d'affiché.
    public var vide: Bool { (comptes.values.max() ?? 0) >= points.count * 995 / 1000 }
    /// Fenêtre AmigaDOS seule sur fond gris : le programme est revenu à l'invite ou n'a pas démarré.
    public var invite: Bool {
        let c = comptes
        // Fenêtre bleue du Kickstart 1.3 : la disquette charge encore, ou s'est arrêtée là.
        if c.count <= 5, (c[0x0050a0] ?? 0) + (c[0x0050b0] ?? 0) > points.count * 85 / 100 { return true }
        let gris = c.filter { abs(Int($0.key >> 16 & 255) - Int($0.key & 255)) < 17 && abs(Int($0.key >> 8 & 255) - Int($0.key & 255)) < 17 && (0x80...0xc0).contains(Int($0.key & 255)) }.values.reduce(0, +)
        return gris > points.count * 85 / 100 && c.count <= 8
    }
    /// Erreur système : fond noir et cadre rouge ou orange dans le haut de l'écran.
    public var erreur: Bool {
        let haut = points.prefix(points.count / 3), rouge = haut.filter { ($0 >> 16 & 255) >= 0xc0 && ($0 >> 8 & 255) <= 0x90 && ($0 & 255) <= 0x40 }.count, noir = points.filter { $0 == 0 }.count
        return noir > points.count * 80 / 100 && rouge >= 40 && rouge + noir > points.count * 97 / 100
    }
}

/// Juge un essai à partir des images relevées chaque seconde.
public struct Jugement: Sendable {
    public private(set) var bonnes = 0, invites = 0, attentes = 0, erreurs = 0, vues = 0
    public private(set) var bouge = false
    public var son = false
    /// Ce que le texte de l'écran a appris : disquettes demandées et obtenues, dernière demande ou panne.
    public var demandes = 0, message: Message?
    private var dernier: Regard?, precedent: Regard?, figees = 0
    private let repos: [Regard]          // écrans de la même machine sans disque
    public init(repos: [Regard] = []) { self.repos = repos }
    public mutating func voir(_ r: Regard) {
        vues += 1; figes = precedent == r ? figes + 1 : 0; figees = precedent == r && (r.invite || r.erreur || repos.contains { r.ecart($0) < 0.12 || r.ressemble($0) }) ? figees + 1 : 0; precedent = r
        if r.vide || r.erreur || r.invite || repos.contains(where: { r.ressemble($0) }) { suite = 0 } else { suite += 1; longue = max(longue, suite) }
        if r.erreur { erreurs += 1 } else if repos.contains(where: { r.ressemble($0) }) { attentes += 1 } else if r.invite { invites += 1 } else if !r.vide {
            bonnes += 1; if let d = dernier, d.ecart(r) > 0.01 { bouge = true }; dernier = r
        }
    }
    /// Trente secondes Amiga sur le même écran d'échec : inutile d'attendre la fin.
    public var perdu: Bool { figees >= 10 }
    /// Le titre s'affiche mais rien ne bouge depuis un moment.
    public var immobile: Bool { figes >= 3 && bonnes >= 3 }
    /// Bonnes images de suite, jusqu'à la dernière vue : une démo calcule parfois longtemps avant de s'afficher.
    public private(set) var suite = 0, longue = 0
    /// Images de suite sans aucun changement.
    public private(set) var figes = 0
    /// Assez d'indices pour s'arrêter avant la fin.
    public var suffisant: Bool { bonnes >= 6 && erreurs == 0 && (message == nil || message == .protection || message == .bureau || message == .saisie) && (bouge || son) }
    /// `fixe` : un bureau attend sans bouger, c'est normal.
    public func verdict(vivant: Bool, fixe: Bool = false, demo: Bool = false) -> (etat: Config.Etat, motif: String) {
        if !vivant { return (.echec, "plante") }
        if erreurs > 0 { return (.echec, "erreur") }
        // Le texte lu l'emporte sur les images : un écran d'excuses bouge parfois, avec de la musique.
        if let m = message { if m == .protection || m == .bureau || m == .saisie { return (.verifie, m.motif) }; if m.motif.isEmpty {} else if !fixe { return (.echec, m.motif) } }
        if fixe && bonnes + invites >= 2 && bonnes + invites > attentes { return (.verifie, "") }
        if bonnes >= 2 && (bouge || son) && bonnes >= invites { return (.verifie, "") }
        // Une intro se termine et rend la main : elle a bien tourné.
        if suite >= 4 && bouge || demo && longue >= 4 && bouge { return (.verifie, "") }
        // Le titre a fini par s'afficher et y reste, après un long chargement.
        if suite >= 3 { return (.incertain, "fixe") }
        if attentes > bonnes { return (.echec, "disque") }
        if invites > bonnes { return (.echec, "invite") }
        return (.incertain, son ? "son" : bonnes > 0 ? "fixe" : "noir")
    }
}

/// Compte rendu d'une analyse, montré à l'utilisateur.
public struct Rapport: Codable, Sendable, Equatable {
    public struct Ligne: Codable, Sendable, Equatable, Identifiable { public var id: String, nom: String, detail: String, motif: String
        public init(id: String, nom: String, detail: String, motif: String = "") { self.id = id; self.nom = nom; self.detail = detail; self.motif = motif } }
    public var date = Date(), fichiers = 0, roms = 0, romsInconnues = 0, media = 0, choisis = 0, prevus = 0, copies = 0, interrompu = false
    public var machines: [Ligne] = [], prets: [Ligne] = [], incertains: [Ligne] = [], echecs: [Ligne] = [], ecartes: [Ecarte] = []
    public init() {}
    public func memeContenu(_ r: Rapport) -> Bool { var x = r; x.date = date; x.interrompu = interrompu; return x == self }
}
