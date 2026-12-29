import Foundation

/// Un jeu du catalogue livré avec l'appli (Wikidata, données CC0).
public struct Reference: Sendable, Equatable { public let id: String, nom: String, annee: Int, studio: String, editeur: String, type: String }

/// Noms de fichiers rendus lisibles.
public enum Noms {
    /// Clé de comparaison : sans article, accent, ponctuation ni version ; chiffres romains convertis.
    public static func cle(_ s: String) -> String {
        var t = s.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US")).lowercased().replacingOccurrences(of: "&", with: " and ")
        t = t.replacingOccurrences(of: #"\bv(er(sion)?)?\.?\s*\d+(\.\d+)*[a-z]?\b"#, with: " ", options: .regularExpression).replacingOccurrences(of: "['’`]", with: "", options: .regularExpression)
        var m = t.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
        m.removeAll { ["the", "le", "la", "les", "der", "die", "das"].contains($0) }
        let r = ["ii": "2", "iii": "3", "iv": "4", "vi": "6", "vii": "7", "viii": "8", "ix": "9"]
        for i in m.indices where i > 0 { if let x = r[m[i]] { m[i] = x } }
        let c = m.joined(); return c.isEmpty ? s.lowercased() : c
    }
    private static let petits: Set<String> = ["of", "the", "and", "a", "an", "in", "on", "at", "to", "for", "de", "du", "des", "le", "la", "les", "et", "en", "der", "die", "das", "und", "von", "di", "del", "y", "vs"]
    /// « Basket Manager, The » → « The Basket Manager » ; « DeluxeGalaga_AGA » → « Deluxe Galaga ».
    public static func propre(_ brut: String) -> String {
        var s = brut.replacingOccurrences(of: "_", with: " ")
        // Étiquettes techniques en fin de nom.
        while let r = s.range(of: #"(?i)[\s\-\.]+(aga|ecs|ocs|aga|68k|680[0-6]0|ppc|os[34]|whdload|install|cd32|cdtv|hd|final|e|a|lha|exe)$"#, options: .regularExpression), r.lowerBound > s.startIndex, s[s.startIndex..<r.lowerBound].count > 2 { s.removeSubrange(r) }
        if let r = s.range(of: #"(?<=[a-z0-9])(AGA|ECS|OCS|CD32|CDTV|PPC|HD)$"#, options: .regularExpression) { s.removeSubrange(r) }
        if !s.contains(" ") {
            s = s.replacingOccurrences(of: #"-[A-Za-z]+-cd-?32-\d{4}$"#, with: "", options: [.regularExpression, .caseInsensitive])
            s = s.replacingOccurrences(of: #"(?<=[a-zà-ÿ]{3})(?=[A-Z])|(?<=[a-z]{2})(?=[A-Z][a-z]{2})|(?<=[a-z]{2})(?=[A-Z]{2})|(?<=[A-Z]{2})(?=[A-Z][a-z]{2})|(?<=[a-z]{2})(?=\d)|(?<=\d)(?=[A-Z][a-z]{2})"#, with: " ", options: .regularExpression)
            s = s.replacingOccurrences(of: #"(?<=[a-z]{2})-(?=\d)"#, with: " ", options: .regularExpression)
            // « WrathoftheDemon » : les petits mots collés au précédent.
            for (a, b) in [("ofthe", "of the"), ("andthe", "and the"), ("forthe", "for the"), ("the", "the"), ("(?<!o)of", "of")] { s = s.replacingOccurrences(of: "(?<=[a-z]{3})" + a + "(?= [A-Z])", with: " " + b, options: .regularExpression) }
            // « StateOfTheArt » : les petits mots en capitale au milieu d'un nom.
            for _ in 0..<2 { s = s.replacingOccurrences(of: #"(?<=[a-z])(\s?)(Of|The|And|In|On|To|For)(?=\s?[A-Z])"#, with: " $2 ", options: .regularExpression) }
            s = s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            for m in ["Of", "The", "And", "In", "On", "To", "For"] { s = s.replacingOccurrences(of: "(?<=[a-z] )\(m)(?= [A-Z]| the)", with: m.lowercased(), options: .regularExpression) }
            s = s.replacingOccurrences(of: #"(?i)\bcd 32\b"#, with: "CD32", options: .regularExpression)
            if s.contains("-"), s == s.lowercased() { s = s.replacingOccurrences(of: "-", with: " ") }
        }
        s = s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: CharacterSet(charactersIn: " -.,"))
        if let r = s.range(of: #"(?i)^(.+?), (the|a|an|le|la|les|l'|der|die|das|el|il|los|las)(?=$| - |: )"#, options: .regularExpression) {
            let t = String(s[r]), i = t.range(of: ", ", options: .backwards)!, a = String(t[i.upperBound...])
            s = a.prefix(1).uppercased() + a.dropFirst() + (a.hasSuffix("'") ? "" : " ") + t[..<i.lowerBound] + s[r.upperBound...]
        }
        // Tout en minuscules ou tout en capitales : une majuscule à chaque mot important.
        if s == s.lowercased() || (s == s.uppercased() && s.count > 6) {
            s = s.lowercased().components(separatedBy: " ").enumerated().map { i, m in i > 0 && petits.contains(m) ? m : m.prefix(1).uppercased() + m.dropFirst() }.joined(separator: " ")
        }
        return s.isEmpty ? brut : s
    }
    /// Année et éditeur d'un nom TOSEC : « Titre (1990)(Ocean)(Disk 1 of 2) ».
    public static func tosec(_ fichier: String) -> (annee: Int, editeur: String) {
        guard let r = fichier.range(of: #"\((19[89]\d|20[0-3]\d)[^)]*\)(\([^)]*\))?"#, options: .regularExpression) else { return (0, "") }
        let p = fichier[r].components(separatedBy: CharacterSet(charactersIn: "()")).filter { !$0.isEmpty }, e = p.count > 1 ? p[1].trimmingCharacters(in: .whitespaces) : ""
        return (Int(p[0].prefix(4)) ?? 0, e.count > 1 && e.range(of: #"^(Disk .*|M\d|AGA|[A-Z][a-z](-[A-Z][a-z])*)$"#, options: .regularExpression) == nil ? e : "")
    }
}

/// Types de jeux, de programmes et de démos.
public enum Classement {
    public static let jeux = ["action", "plateforme", "tir", "combat", "aventure", "role", "strategie", "gestion", "simulation", "course", "sport", "reflexion", "flipper", "deux", "educatif", "complement"]
    public static let programmes = ["graphisme", "son", "bureautique", "texte", "developpement", "internet", "disques", "utilitaires", "materiel", "documents"]
    public static let demos = ["demo", "intro", "cracktro", "musicdisk", "diaporama", "magazine"]
    public static func liste(_ g: Genre) -> [String] { switch g { case .jeu: return jeux; case .programme: return programmes; case .demo: return demos; default: return [] } }

    private static let aminetJeux = ["2play": "deux", "actio": "action", "board": "reflexion", "think": "reflexion", "data": "complement", "edit": "complement", "hint": "complement", "patch": "complement", "demo": "action", "jump": "plateforme", "race": "course", "role": "role", "shoot": "tir", "text": "aventure", "wb": "action"]
    private static let aminetProgrammes = ["biz": "bureautique", "comm": "internet", "dev": "developpement", "disk": "disques", "docs": "documents", "driver": "materiel", "gfx": "graphisme", "hard": "materiel", "mus": "son", "text": "texte", "util": "utilitaires"]
    /// Type déduit de la rubrique Aminet, « game/shoot » ou « gfx/edit ».
    public static func aminet(_ rubrique: String) -> String {
        let p = rubrique.split(separator: "/").map(String.init); guard p.count > 1 else { return "" }
        if p[0] == "game" { return aminetJeux[p[1]] ?? "" }
        if p[0] == "demo" { return p[1] == "intro" ? "intro" : p[1] == "slide" ? "diaporama" : p[1] == "mag" ? "magazine" : "demo" }
        return aminetProgrammes[p[0]] ?? ""
    }
    private static let mots: [(String, String)] = [("flipper", "pinball|flipper"), ("course", "racing|grand prix|rally|race|racer|formula one|formula 1|\\bf1\\b|motorbike|superbike|\\bcars?\\b"), ("sport", "football|soccer|golf|tennis|hockey|basketball|baseball|cricket|rugby|snooker|pool|billiard|boxing|wrestling|olympi|athletic|volley|bowling|darts|\\bski\\b|skate|judo"),
        ("gestion", "manager|tycoon|simcity|director"), ("reflexion", "chess|puzzle|tetris|backgammon|solitaire|\\bcards?\\b|poker|quiz|trivia|mahjong|othello|reversi|jigsaw|hangman|scrabble|bridge|mastermind|domino"), ("simulation", "simulator|flight|\\bf-?\\d{2}\\b|tank|submarine|helicopter|combat pilot"),
        ("combat", "karate|kung|fighter|ninja|kombat|martial"), ("educatif", "learn|maths?\\b|spelling|teach|fun school|adi junior|\\badi\\b|education"), ("aventure", "adventure|quest|mystery|detective"), ("tir", "invaders|blaster|shoot|galaga|asteroids"), ("role", "dungeon|wizard|dragon")]
    /// Type deviné d'après les mots du titre, quand aucun catalogue ne le connaît.
    public static func devine(_ nom: String) -> String { let n = nom.lowercased(); return mots.first { n.range(of: $0.1, options: .regularExpression) != nil }?.0 ?? "" }
    public static func demozoo(_ resume: String) -> String {
        let t = resume.components(separatedBy: ",").first!.lowercased()
        if t.contains("cracktro") { return "cracktro" }; if t.contains("musicdisk") || t.contains("chip music pack") { return "musicdisk" }; if t.contains("slideshow") || t.contains("artpack") { return "diaporama" }; if t.contains("diskmag") || t.contains("papermag") { return "magazine" }
        return t.contains("intro") || t.hasSuffix("k") || t.contains("bbstro") ? "intro" : "demo"
    }
    static func type(_ f: Fiche, _ b: Bible?) -> String {
        if f.rubrique.hasPrefix("demozoo") { return f.genre == .demo ? demozoo(f.resume) : "" }
        let a = aminet(f.rubrique); if !a.isEmpty { return a }
        if f.source == "WHDLoad", f.genre == .demo { return "demo" }
        guard f.genre == .jeu else { return "" }
        return b?.chercher(f.titre)?.type.nonVide ?? devine(f.titre + " " + (f.source == "itch.io" ? f.resume : ""))
    }
}
extension String { var nonVide: String? { isEmpty ? nil : self } }

/// Catalogue des jeux Amiga embarqué : corrige les noms, date et classe les titres.
public final class Bible: @unchecked Sendable {
    public static var commune: Bible?
    public let nombre: Int
    private let l: [Reference]
    private var index: [String: [Int]] = [:]
    public convenience init?(_ u: URL) { guard let d = try? Data(contentsOf: u), let x = Sources.gunzip(d), let j = (try? JSONSerialization.jsonObject(with: x)) as? [[Any]] else { return nil }; self.init(j) }
    init(_ j: [[Any]]) {
        var r: [Reference] = [], ix: [String: [Int]] = [:], sous: [String: Set<Int>] = [:]
        for x in j where x.count >= 7 {
            guard let id = x[0] as? String, let n = x[1] as? String, let a = x[2] as? [String] else { continue }
            let i = r.count; r.append(Reference(id: id, nom: n, annee: x[3] as? Int ?? 0, studio: x[4] as? String ?? "", editeur: x[5] as? String ?? "", type: (x[6] as? String).map { $0 == "arcade" ? "action" : $0 } ?? ""))
            for k in Set(([n] + a).map(Noms.cle)) { ix[k, default: []].append(i) }
            for y in [n] + a { if let s = Self.court(y) { sous[Noms.cle(s), default: []].insert(i) } }
        }
        // Titre sans son sous-titre, seulement s'il ne désigne qu'un jeu.
        for (k, s) in sous where ix[k] == nil && s.count == 1 { ix[k] = Array(s) }
        l = r; index = ix; nombre = r.count
    }
    static func court(_ s: String) -> String? { guard let r = s.range(of: #" - |: "#, options: .regularExpression), s.distance(from: s.startIndex, to: r.lowerBound) > 3 else { return nil }; return String(s[..<r.lowerBound]) }
    /// Le jeu de ce nom ; l'année et l'éditeur départagent les homonymes.
    public func chercher(_ nom: String, annee: Int = 0, editeur: String = "") -> Reference? {
        for n in [nom, Self.court(nom)].compactMap({ $0 }) {
            guard let c = index[Noms.cle(n)] else { continue }
            let e = Noms.cle(editeur)
            let p = c.map { i -> (Int, Int) in let x = l[i]; var s = 0; if annee > 0, x.annee > 0 { s += abs(annee - x.annee) <= 1 ? 4 : abs(annee - x.annee) <= 4 ? 1 : -3 }; if !e.isEmpty, [x.editeur, x.studio].contains(where: { !$0.isEmpty && (Noms.cle($0).hasPrefix(e) || e.hasPrefix(Noms.cle($0))) }) { s += 5 }; return (s, i) }.max { $0.0 != $1.0 ? $0.0 < $1.0 : $0.1 > $1.1 }!
            // Dates très éloignées et rien d'autre en commun : un homonyme.
            if p.0 < 0 { continue }
            return l[p.1]
        }
        return nil
    }
}

/// Nettoie les noms des titres trouvés et complète leur fiche.
public enum Identification {
    public static func enrichir(_ titres: [Titre], bible: Bible?, catalogue: Catalogue?) -> [Titre] {
        let demos = titres.contains { $0.genre == .demo } ? catalogue?.noms(source: "Demozoo") ?? [:] : [:], whd = titres.isEmpty ? [:] : catalogue?.noms(source: "WHDLoad") ?? [:]
        return titres.map { un($0, bible, catalogue, demos, whd) }
    }
    static func un(_ t0: Titre, _ bible: Bible?, _ catalogue: Catalogue?, _ demos: [String: Fiche], _ whd: [String: Fiche]) -> Titre {
        var t = t0; let externe = Chemin.fichier(t.id), fichier = (Chemin.membre(t.id) as NSString).lastPathComponent
        // Un paquet d'Aminet se reconnaît à son nom de fichier et à sa taille.
        if !t.id.contains("!") || t.nature.archive, let f = catalogue?.aminet((externe as NSString).lastPathComponent), f.octets == 0 || abs(f.octets - t.octets) <= max(2048, f.octets / 20) {
            t.resume = f.resume; t.source = f.source; t.type = f.type; t.genre = f.genre
        }
        let x = Noms.tosec(fichier).annee > 0 ? Noms.tosec(fichier) : Noms.tosec((externe as NSString).lastPathComponent)
        if x.annee > 0 { t.annee = x.annee }; if !x.editeur.isEmpty { t.auteur = x.editeur }
        t.nom = Noms.propre(t.nom)
        if t.nature.media || DisqueSysteme.version(t) != nil { return t }
        if t.nom.range(of: #"(?i)^(super)?(kickstart|workbench|amigaos|amiga ?sys\d?|aros)\b"#, options: .regularExpression) != nil { t.genre = .systeme; return t }
        if t.genre == .demo, let f = demos[Noms.cle(t.nom)] ?? groupe(t.nom, demos) { t.nom = f.titre; t.auteur = f.auteur; if f.annee > 0 { t.annee = f.annee }; t.type = f.type; if t.image.isEmpty { t.image = f.image }; return t }
        guard t.genre == .jeu else { return t }
        if let r = bible?.chercher(t.nom, annee: t.annee ?? 0, editeur: t.auteur) {
            t.nom = r.nom; t.reference = r.id; if t.annee == nil, r.annee > 0 { t.annee = r.annee }; if t.auteur.isEmpty { t.auteur = r.editeur.nonVide ?? r.studio }; if t.type == nil || t.type == "" { t.type = r.type }
        } else if let f = whd[Noms.cle(t.nom)] { t.nom = f.titre }
        if t.type == nil || t.type == "" { t.type = Classement.devine(t.nom + " " + t.resume) }
        return t
    }
    /// « tbl-magia » : le sigle du groupe précède souvent le nom de la démo.
    private static func groupe(_ nom: String, _ demos: [String: Fiche]) -> Fiche? {
        let m = nom.split(separator: " ", maxSplits: 1).map(String.init); guard m.count == 2, m[0].count <= 4, let f = demos[Noms.cle(m[1])] else { return nil }
        var reste = Substring(f.auteur.lowercased()); for c in m[0].lowercased() { guard let i = reste.firstIndex(of: c) else { return nil }; reste = reste[reste.index(after: i)...] }
        return f
    }
    /// Nom retrouvé grâce au programme d'une archive : « Scorch185.lha » contient « Scorched_TanksV1.85 ».
    public static func parProgramme(_ t: Titre, _ programme: String?, bible: Bible?, catalogue: Catalogue?) -> String? {
        guard t.reference == nil, t.fiche == nil, let p = programme else { return nil }
        let morceaux = p.components(separatedBy: "/").reversed().map { Noms.propre((($0 as NSString).pathExtension.count == 3 ? ($0 as NSString).deletingPathExtension : $0).replacingOccurrences(of: #"[\s_]*[vV]\d+(\.\d+)*.*$"#, with: "", options: .regularExpression)) }
        let noms = catalogue.map { c in (t.genre == .demo ? c.noms(source: "Demozoo") : c.noms(source: "WHDLoad")) } ?? [:], a = Noms.cle(t.nom)
        // Seulement un nom qui prolonge celui du fichier : « Deluxe Pacman » ne devient pas « Pac-Man ».
        let c = a.filter(\.isLetter); guard c.count >= 4 else { return nil }
        for m in morceaux where m.count > 3 && Noms.cle(m).hasPrefix(c) && Noms.cle(m).count > c.count { return bible?.chercher(m)?.nom ?? noms[Noms.cle(m)]?.titre ?? m
        }
        return nil
    }
}

/// Codes, conseils et solutions livrés avec l'appli (CheatCollection de Dirk Stoecker, traduit en français).
public struct Astuce: Identifiable, Sendable, Equatable {
    public let id: Int, nom: String, sortes: String, en: String, fr: String
    public func texte(_ langue: String) -> String { langue == "fr" && !fr.isEmpty ? fr : en }
}
public final class Astuces: @unchecked Sendable {
    public let toutes: [Astuce]
    private var index: [String: Int] = [:], plis: [String] = [], cles: [String] = []
    public init(_ u: URL) {
        let j = (try? Data(contentsOf: u)).flatMap { Sources.gunzip($0) }.flatMap { (try? JSONSerialization.jsonObject(with: $0)) as? [[String]] } ?? []
        toutes = j.enumerated().compactMap { i, x in x.count >= 4 ? Astuce(id: i, nom: Noms.propre(x[0]), sortes: x[1], en: x[2], fr: x[3]) : nil }
        for (i, a) in toutes.enumerated() {
            plis.append(Self.plier(a.nom)); cles.append(Noms.cle(a.nom)); if index[cles[i]] == nil { index[cles[i]] = i }
        }
        for (i, a) in toutes.enumerated() { if let c = Bible.court(a.nom) { let k = Noms.cle(c); if index[k] == nil { index[k] = i } } }
    }
    static func plier(_ s: String) -> String { s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil) }
    /// L'astuce d'un titre : même nom, sinon même nom sans sous-titre, sinon la seule dont le nom commence pareil.
    public func pour(_ nom: String) -> Astuce? {
        for n in [nom, Bible.court(nom)].compactMap({ $0 }) { if let i = index[Noms.cle(n)] { return toutes[i] } }
        let k = Noms.cle(nom); guard k.count >= 6 else { return nil }
        let l = cles.indices.filter { cles[$0].hasPrefix(k) && cles[$0].dropFirst(k.count).first?.isNumber != true }; return l.count == 1 ? toutes[l[0]] : nil
    }
    /// Cherche dans les noms, puis dans les textes.
    public func chercher(_ s: String, sorte: String = "") -> [Astuce] {
        let m = Self.plier(s).split(separator: " ").map(String.init), l = sorte.isEmpty ? toutes : toutes.filter { a in sorte.contains { a.sortes.contains($0) } }
        guard !m.isEmpty else { return l }
        let noms = l.filter { a in m.allSatisfy { plis[a.id].contains($0) } }; guard s.count >= 3 else { return noms }
        let vus = Set(noms.map(\.id)); return noms + l.filter { a in !vus.contains(a.id) && m.allSatisfy { x in a.en.range(of: x, options: [.caseInsensitive, .diacriticInsensitive]) != nil || a.fr.range(of: x, options: [.caseInsensitive, .diacriticInsensitive]) != nil } }
    }
}
