import Foundation

/// Ce qu'un écran de l'Amiga demande ou annonce, d'après le texte lu à l'image.
public enum Message: Equatable, Sendable {
    case disque(Int)            // « Insert disk 2 »
    case volume(String)         // « Please insert volume king2 »
    case bureau                 // un Workbench ouvert : le jeu attend un double-clic sur son icône
    case panne                  // Guru Meditation, Software Failure
    case memoire, puces, kick13, kickstart      // il faut plus de mémoire, un Amiga AGA, un Kickstart 1.3, un système plus récent
    case disqueDur              // à installer sur un disque dur
    case lecture                // disquette illisible
    case protection             // code du manuel
    case saisie                 // une question dans une fenêtre AmigaDOS : le programme attend une touche ou un nom
    case commande               // AmigaDOS refuse la commande : le programme n'est pas parti
    case repos                  // écran « insère une disquette » du Kickstart
    /// Motif enregistré avec le réglage ; vide pour ce qui n'est pas un échec.
    public var motif: String { switch self { case .disque, .volume: return ""; case .bureau: return "icone"; case .panne: return "erreur"; case .memoire: return "memoire"; case .puces: return "puces"; case .kick13, .kickstart: return "kickstart"; case .disqueDur: return "installer"; case .lecture: return "lecture"; case .protection: return "protection"; case .commande: return "invite"; case .saisie: return "saisie"; case .repos: return "disque" } }
}

public enum Lecture {
    private static func motif(_ s: String) -> NSRegularExpression { try! NSRegularExpression(pattern: s, options: [.caseInsensitive]) }
    private static let disquette = #"(?:disquettes?|disketten?|dischetto|disques?|disco|disks?|discs?|dyskietk\w+|dysk\w*)"#
    private static let numero = motif(#"\b"# + disquette + #"\W{0,3}(?:(?:no|nr|num\w*|n)\b\W{0,3})?(1\d|[1-9]|[a-e]|one|two|three|four|five|l|i|ii|iii|iv)\b"#)
    private static let rang = motif(#"\b(first|second|third|fourth|1st|2nd|3rd|4th|erste|zweite|dritte|premiere|deuxieme|seconde|troisieme|secondo|terzo|[1-9]\.)\s+(?:\w+\s+)?"# + disquette)
    private static let verbe = motif(#"insert|inser|einleg|\blege|\bplace\b|\bput\b|chang|swap|introdu|\bmet\w*|wechsel|\bneed|requi|please|bitte|\bin (?:any )?drive|\bdf\d|\bwloz|\bready\b"#)
    private static let regles: [(NSRegularExpression, Message)] = [
        (motif(#"software fa[il1]+ure|guru med|program failed|recoverable alert|error\W{0,4}8[08o]{3}|exception .{0,20}(?:pc|vector)"#), .panne),
        (motif(#"(?:not enough|insufficient|out of|more|extra|additional|low|pas assez de|zu wenig|nicht genug|poca|poca) (?:free |chip |fast )*(?:memory|memoire|speicher|ram|memoria)|(?:need|requir|minimum|at least)\w*.{0,24}(?:\d+ ?(?:kb?|m(?:b|eg\w*)?)\b|half a meg)|(?:1|one|2) ?m(?:b|eg\w*)\b.{0,30}(?:only|required|needed)"#), .memoire),
        (motif(#"(?:not|doesn.?t|won.?t).{0,20}(?:work|run).{0,24}(?:a ?1200|aga|kickstart (?:2|3)|kick ?2)|(?:need|requir|use)\w*.{0,16}(?:kickstart|kick|workbench|wb) ?1\.[23]"#), .kick13),
        (motif(#"(?:need|requir|only|work\w* on|must have)\w*.{0,30}\b(?:aga|a ?1200|aa chip\w*|a ?4000)\b|\b(?:aga|a ?1200)\b.{0,24}(?:only|requir\w*|need\w*|machine)|no aga"#), .puces),
        (motif(#"(?:need|requir|at least|use)\w*.{0,20}(?:kickstart|kick|workbench|wb|os|v) ?(?:2|3|37|39|40)\b|insert (?:your )?workbench|can.?t open .{0,30}\.library|\.library.{0,20}(?:v?3\d|not found|missing)"#), .kickstart),
        (motif(#"(?:need|requir|must|only|have to)\w*.{0,40}(?:hard ?(?:disk|drive)|hd install)|(?:boot|start) from (?:your |the |a )?(?:hd\b|hard)"#), .disqueDur),
        (motif(#"(?:read|disk|load\w*|track|checksum|dos|i/o) error|not a dos disk|unreadable|error (?:reading|loading|on track)|lesefehler|erreur de lecture"#), .lecture),
        (motif(#"protect(?:ion|io)|kopierschutz|code ?wheel|(?:enter|type|give|find|look).{0,50}\b(?:word|code|number|symbol)\b.{0,60}(?:page|manual|line|book)|(?:page|seite)\W{0,3}\d+.{0,40}(?:line|word|paragraph|ligne|mot|zeile|wort)|(?:manual|handbuch|manuel).{0,40}(?:page|seite)"#), .protection),
        (motif(#"\d\.\d ?rom\b.{0,60}commodore|bootable (?:media|disk)|waiting for boot|^\W*a[re]os\W*$"#), .repos),
        (motif(#"file is not executable|unknown command|object not found|file not found|returncode \d+|can.?t load"#), .commande)]
    private static let volume = motif(#"insert volume\W{0,3}(.{1,31}?)\W{0,3}(?:in any drive|in drive|retry|cancel|$)"#)
    private static let titreBureau = motif(#"commodore.{0,3}amiga.{0,8}all.{0,2}r|amiga workbench|kbench (?:release|screen)|free mem"#), invite = motif(#"\b[1-9][>.]\s?(?:$|sys|\S+:)|release \d\.\d|amiga ?rom|new cli|amigados"#)
    private static let nombres = ["a": 1, "b": 2, "c": 3, "d": 4, "e": 5, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "l": 1, "i": 1, "ii": 2, "iii": 3, "iv": 4, "first": 1, "second": 2, "third": 3, "fourth": 4, "1st": 1, "2nd": 2, "3rd": 3, "4th": 4,
                                  "erste": 1, "zweite": 2, "dritte": 3, "premiere": 1, "deuxieme": 2, "seconde": 2, "troisieme": 3, "secondo": 2, "terzo": 3]

    private static let question = motif(#"\by ?/ ?n\b|\bj ?/ ?n\b|(?:select|choose|which|press|type|enter|hit|pick|wahl|waehl|druck|taste|appuy|choisi|scegli|premi|nacisnij|wybierz)\w*.{0,60}(?:key|\b[1-9]\b|f[1-9]|mouse|keyboard|return|enter|option|name|language|taste|touche|tasto)|(?:your|dein|ihr|votre|tuo) name"#)
    /// La barre de titre du bureau, même en partie cachée par le pointeur.
    public static func barre(_ lignes: [String]) -> Bool { lignes.contains { l in let l = l.folding(options: [.diacriticInsensitive], locale: nil); return titreBureau.firstMatch(in: l, range: NSRange(l.startIndex..., in: l)) != nil } }
    /// Une fenêtre AmigaDOS pose une question.
    public static func demande(_ lignes: [String]) -> Bool {
        let t = lignes.joined(separator: " ").folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US")).lowercased(); return question.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil
    }

    /// Les lignes lues à l'écran, dans l'ordre. nil : rien de particulier, ou un simple écran-titre.
    public static func message(_ lignes: [String]) -> Message? {
        let t = lignes.joined(separator: " ").folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US")).lowercased(), n = NSRange(t.startIndex..., in: t)
        func trouve(_ r: NSRegularExpression) -> Bool { r.firstMatch(in: t, range: n) != nil }
        if trouve(regles[0].0) { return .panne }
        if let m = volume.firstMatch(in: t, range: n), let x = Range(m.range(at: 1), in: t) { return .volume(t[x].trimmingCharacters(in: .whitespaces)) }
        // Un écran court qui nomme une disquette suffit ; dans un texte long, il faut aussi qu'il la demande.
        let mots = t.split { !$0.isLetter && !$0.isNumber }.count
        if mots <= 40, mots <= 5 || trouve(verbe) {
            for r in [numero, rang] { if let m = r.matches(in: t, range: n).last, let x = Range(m.range(at: 1), in: t) { let s = t[x].filter { $0 != "." }; if let k = Int(s) ?? nombres[String(s)] { return .disque(k) } } }
        }
        if let m = regles.dropFirst().first(where: { trouve($0.0) })?.1 { return m }
        // La barre du bureau tient sur une seule ligne ; une fenêtre AmigaDOS, qui charge encore, coupe la même mention en deux.
        return lignes.count >= 2 && !trouve(invite) && barre(lignes) ? .bureau : nil
    }
}
