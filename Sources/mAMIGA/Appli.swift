import AppKit
import Coeur
import SwiftUI

enum Vue: String, CaseIterable { case biblio, cata, astuces, mach }
enum Affichage: String, CaseIterable { case grandes, petites, liste; var symbole: String { switch self { case .grandes: return "square.grid.2x2"; case .petites: return "square.grid.3x3"; case .liste: return "list.bullet" } } }
enum Tri: String, CaseIterable { case recents, nom, annee, type, etat }
enum Section: Hashable { case tout, favoris, decouvrir, kickstart, genre(Genre) }
enum Feuille: Identifiable, Equatable {
    case reglages(String), ajouter, original(Fiche), machine(Machine), programme(Titre), media(Titre), rapport
    var id: String { switch self { case .reglages: return "r"; case .ajouter: return "a"; case .original(let f): return "o" + f.id; case .machine(let m): return "m" + m.id; case .programme(let t): return "p" + t.id; case .media(let t): return "v" + t.id; case .rapport: return "rapport" } }
}
struct Travail: Equatable { var etape: String, part: Double }
struct Telechargement: Equatable { var nom: String, etape: String, part: Double, titre: String?, echec: String? }

@MainActor @Observable final class Appli {
    let reglages = Reglages(), dossiers: Dossiers, entrees = Entrees(), images: Images
    @ObservationIgnored let reseau = Reseau()
    @ObservationIgnored let biblio: Bibliotheque
    @ObservationIgnored let catalogue: Catalogue?
    @ObservationIgnored private let romsConnues: [RomConnue]
    @ObservationIgnored let ressources: URL

    var vue: Vue = .biblio { didSet { if oldValue != vue { section = vue == .cata ? .decouvrir : .tout; texte = "" ; selectionInitiale() } } }
    var section: Section = .tout { didSet { if oldValue != section { type = ""; rubriques = []; chercher(); compterTypes() } } }
    /// Type choisi dans la section, « plateforme » ou « graphisme » ; vide : tous.
    var type = "" { didSet { if oldValue != type { chercher() } } }
    var typesCata: [String: Int] = [:]
    var astuce: Astuce?
    var texteAstuce = ""
    var sorteAstuce = ""
    @ObservationIgnored let astuces: Astuces
    var rubriques: [String] = []
    var nomRubrique = ""
    var texte = "" { didSet { if oldValue != texte { chercher() } } }
    var droit: Droit? { didSet { chercher() } }
    var titres: [Titre] = [] { didSet { revision &+= 1 } }
    @ObservationIgnored private var revision = 0
    @ObservationIgnored private var visibles: (cle: String, l: [Titre]) = ("", [])
    var roms: [RomTrouvee] = []
    var ecartes: [Ecarte] = []
    var fiches: [Fiche] = []
    var finListe = false
    var comptes: [Genre: Int] = [:]
    var sources: [Catalogue.EtatSource] = []
    var titre: Titre? { didSet { if titre?.id != oldValue?.id { chargerParties() } } }
    /// Le volume est là, mais plus le dossier : ce n'est pas un disque débranché.
    var dossierPerdu: Bool { let p = reglages.dossier.pathComponents; return p.count < 3 || p[1] != "Volumes" || FileManager.default.fileExists(atPath: "/Volumes/" + p[2]) }
    var fiche: Fiche?
    var machine: Machine? { didSet { if machine?.id != oldValue?.id { chargerPartiesMachine() } } }
    var partiesMachine: [Sauvegarde] = []
    var machines: [Machine] = Machine.modeles
    var presentes: [String: String] = [:]           // fiche → titre installé
    var analyse: (fait: Int, total: Int)?
    var disqueAbsent = false
    var travaux: [String: Travail] = [:]
    var echecs: [String: String] = [:]
    var pack: Double?
    var packFini = false
    var packNom = ""
    var majEnCours = false
    var feuille: Feuille?
    /// Page d'accueil : présentation, puis analyse du dossier, puis premiers titres prêts.
    enum Etape { case presentation, analyse, pret }
    var etape = Etape.presentation
    var accueil = false { didSet { if oldValue, !accueil { reglages.accueilVu = true; reglages.guideVu = true; etape = .presentation; vitrine = []; proposees = [] } } }
    /// Titres connus essayés avant les autres, pour proposer tout de suite de quoi jouer.
    var vitrine: [String] = []
    var message: String?
    var partie: Partie?
    var web: Navigateur?
    let config = Configurateur()
    var parties: [Sauvegarde] = []
    var extrait: [String: String] = [:]             // fiche → texte long venu du .readme
    @ObservationIgnored private var tacheAnalyse: Task<Void, Never>?
    @ObservationIgnored private var analyseur: Analyseur?
    @ObservationIgnored private var encore = false
    @ObservationIgnored private var tacheRecherche: Task<Void, Never>?
    @ObservationIgnored private var taches: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var veille: Veille?
    @ObservationIgnored private var minuterie: Timer?
    @ObservationIgnored private var effacer: Task<Void, Never>?

    init() {
        let id = Bundle.main.bundleIdentifier ?? "fr.stephan.mamiga.dev"
        dossiers = ProcessInfo.processInfo.environment["MAMIGA_DONNEES"].map { Dossiers(donnees: URL(fileURLWithPath: $0)) } ?? .parDefaut(id)
        dossiers.nettoyer(); biblio = Bibliotheque(dossiers); images = Images(dossiers.vignettes)
        ressources = Bundle.main.resourceURL ?? URL(fileURLWithPath: ".")
        romsConnues = (try? JSONDecoder().decode([RomConnue].self, from: Data(contentsOf: ressources.appendingPathComponent("roms.json")))) ?? []
        Bible.commune = Bible(ressources.appendingPathComponent("bible.json.gz")); astuces = Astuces(ressources.appendingPathComponent("astuces.json.gz"))
        catalogue = try? Catalogue(dossiers.catalogue)
        if let d = try? Data(contentsOf: dossiers.machines), let m = try? JSONDecoder().decode([Machine].self, from: d), !m.isEmpty { machines = Machine.completer(m) }
        rafraichir(); accueil = !reglages.guideVu; selectionInitiale()
    }
    func demarrer() {
        entrees.port2 = reglages.port2; entrees.rafale = reglages.rafale
        entrees.surRembobiner = { [weak self] in self?.partie?.rembobiner() }
        if !reglages.accueilVu, !FileManager.default.fileExists(atPath: reglages.dossier.path) {} else { analyser() }
        surveiller(); Task { await actualiser(force: false) }
        minuterie = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.verifierDisque() } }; minuterie?.tolerance = 2
    }
    func dire(_ s: String) { message = s; effacer?.cancel(); effacer = Task { try? await Task.sleep(for: .seconds(5)); if !Task.isCancelled { message = nil } } }
    func dire(_ e: Error) { if !(e is CancellationError) { dire(e.localizedDescription) } }

    // MARK: Dossier
    var preparation: Preparation { var p = Preparation(dossiers: dossiers, racine: reglages.dossier, ressources: ressources); p.bureaux = bureaux; return p }
    /// Workbench 3.x du dossier, pour les disques qui s'ouvrent depuis un bureau.
    var bureaux: [Titre] { disquesSysteme(machine("a1200")).filter { DisqueSysteme.version($0)?.hasPrefix("3") == true } }
    func creerDossier() throws { if !FileManager.default.fileExists(atPath: reglages.dossier.path) {
        guard !reglages.dossier.path.hasPrefix("/Volumes/") || FileManager.default.fileExists(atPath: reglages.dossier.deletingLastPathComponent().path) else { throw ErreurAmiga("err.dossier.absent") }
        try FileManager.default.createDirectory(at: reglages.dossier, withIntermediateDirectories: true) } }
    func choisirDossier() {
        let p = NSOpenPanel(); p.canChooseDirectories = true; p.canChooseFiles = false; p.canCreateDirectories = true; p.directoryURL = reglages.dossier; p.prompt = L("choisir"); p.message = L("dossier.message")
        p.begin { [weak self] r in guard r == .OK, let u = p.url else { return }; MainActor.assumeIsolated { self?.poserDossier(u) } }
    }
    /// Premier parcours : le dossier choisi est analysé, puis quelques titres connus sont essayés avant les autres.
    func guider(_ u: URL?, pack avecPack: Bool = false) {
        feuille = nil; etape = .analyse
        if let u, u != reglages.dossier { poserDossier(u) } else if !avecPack { analyser() }
        Task {
            if avecPack { installerPack(); while pack != nil { try? await Task.sleep(for: .milliseconds(200)) }; analyser() }
            await attendreAnalyse(); config.montrer = false; guard accueil, etape == .analyse else { return }
            if disqueAbsent { etape = .presentation; dire(L("err.dossier.absent")); return }
            vitrine = choisirVitrine(); proposees = []; proposer(); etape = .pret
        }
    }
    func choisirDossierGuide() {
        let p = NSOpenPanel(); p.canChooseDirectories = true; p.canChooseFiles = false; p.canCreateDirectories = true; p.directoryURL = reglages.dossier; p.prompt = L("choisir"); p.message = L("dossier.message")
        p.begin { [weak self] r in guard r == .OK, let u = p.url else { return }; MainActor.assumeIsolated { self?.guider(u) } }
    }
    /// Jeux et démos décrits dans le catalogue, avec une année : les plus sûrs d'abord, un par initiale pour varier.
    private func choisirVitrine() -> [String] {
        let l = titres.filter { ($0.genre == .jeu || $0.genre == .demo) && $0.config?.etat != .echec && $0.annee != nil && !$0.resume.isEmpty }.sorted { ($0.config?.etat == .verifie ? 0 : 1, $0.support == "WHDLoad" ? 0 : 1, $0.nom) < ($1.config?.etat == .verifie ? 0 : 1, $1.support == "WHDLoad" ? 0 : 1, $1.nom) }
        var vus = Set<Character>(), r: [String] = []; for t in l { if let c = t.nom.uppercased().first, vus.insert(c).inserted { r.append(t.id) }; if r.count == 12 { break } }
        return r.count < 3 ? r + titres.filter { ($0.genre == .jeu || $0.genre == .demo) && !r.contains($0.id) }.prefix(12 - r.count).map(\.id) : r
    }
    /// Titres proposés sur la page d'accueil : seulement des démarrages vérifiés. Une carte affichée ne bouge plus.
    var proposees: [String] = []
    var propositions: [Titre] { proposees.compactMap { id in titres.first { $0.id == id } } }
    private func proposer() {
        func tete(_ t: Titre) -> String { t.nom.lowercased().split(separator: " ").prefix(2).joined(separator: " ") }
        let v = Set(vitrine), l = titres.filter { ($0.genre == .jeu || $0.genre == .demo) && ($0.config?.etat == .verifie || !reglages.autoConfig && v.contains($0.id)) }
        for t in l.filter({ v.contains($0.id) }) + l.filter({ !v.contains($0.id) }) where proposees.count < 3 && !proposees.contains(t.id) && !propositions.contains(where: { tete($0) == tete(t) }) { proposees.append(t.id) }
    }
    func poserDossier(_ u: URL) { config.arreter(); reglages.choisir(u); titres = []; surveiller(); analyser(demande: true) }
    private func surveiller() {
        veille = nil; guard reglages.surveiller, !disqueAbsent, FileManager.default.fileExists(atPath: reglages.dossier.path) else { return }
        veille = Veille(reglages.dossier) { [weak self] in Task { @MainActor in self?.analyser() } }
    }
    func basculerSurveillance(_ v: Bool) { reglages.surveiller = v; surveiller() }
    private func verifierDisque() {
        let absent = !((try? reglages.dossier.checkResourceIsReachable()) ?? false) && (reglages.accueilVu || !titres.isEmpty)
        if absent != disqueAbsent { disqueAbsent = absent; if absent { veille = nil; analyseur?.annuler(); config.arreter() } else { surveiller(); analyser() } }
    }
    func reessayerDisque() { verifierDisque(); if disqueAbsent { dire(L("disque.toujours")) } }
    /// Une seule analyse à la fois ; une demande arrivée entre-temps en relance une à la fin.
    func analyser(demande: Bool = false) {
        if demande { config.montrer = true }
        if tacheAnalyse != nil { encore = true; return }
        guard (try? reglages.dossier.checkResourceIsReachable()) == true else { disqueAbsent = reglages.accueilVu || !titres.isEmpty; return }
        disqueAbsent = false
        let a = Analyseur(racine: reglages.dossier, dossiers: dossiers, roms: romsConnues, archives: reglages.archives); analyseur = a
        tacheAnalyse = Task { [biblio, biblioDossiers = dossiers, cat = catalogue, weak self] in
            guard let self else { return }
            let r = await Task.detached(priority: .utility) { [weak self] () -> Result<Analyseur.Bilan, Error> in
                Result { let b = try a.analyser { [weak self] f, t in Task { @MainActor [weak self] in if self?.tacheAnalyse != nil, t > 40 { self?.analyse = (f, t) } } }; let partis = biblio.deplacer(b.deplaces); if !partis.isEmpty { Self.suivre(partis, biblioDossiers) }; biblio.recevoir(Identification.enrichir(b.titres, bible: Bible.commune, catalogue: cat)); return b }
            }.value
            tacheAnalyse = nil; analyse = nil; analyseur = nil
            switch r { case .success(let b): for i in machines.indices { if let d = machines[i].depart { let n = Deplacement.suivre(d, b.deplaces); if n != d { machines[i].depart = n; ecrireMachines() } } }; roms = b.roms; ecartes = b.ecartes; rafraichir(); config.lancer(self, fichiers: b.lus)
            case .failure(let e): if (e as? ErreurAmiga)?.cle == "err.dossier.absent" { verifierDisque() } else { dire(e) } }
            if encore { encore = false; analyser() }
        }
    }
    /// Parties sauvegardées, copies de travail et vignettes portent le nom du titre : elles le suivent.
    nonisolated static func suivre(_ l: [(String, String)], _ d: Dossiers) {
        let fm = FileManager.default
        for (a, b) in l {
            let x = Preparation.cle(a), y = Preparation.cle(b)
            for r in [d.parties, d.titres] { try? fm.moveItem(at: r.appendingPathComponent(x), to: r.appendingPathComponent(y)) }
            try? fm.moveItem(at: d.vignettes.appendingPathComponent(Preparation.cle("titre:" + a) + ".jpg"), to: d.vignettes.appendingPathComponent(Preparation.cle("titre:" + b) + ".jpg"))
        }
    }
    func attendreAnalyse() async { while let t = tacheAnalyse { await t.value } }
    func rafraichir() {
        titres = biblio.titres; presentes = biblio.fichesPresentes()
        if let t = titre { titre = titres.first { $0.id == t.id } ?? (vue == .biblio ? titresVisibles.first : nil) } else if vue == .biblio { titre = titresVisibles.first }
    }

    /// Met à jour un seul titre, sans retrier toute la bibliothèque.
    func remplacer(_ id: String) { guard let t = biblio.titre(id) else { return }; if let i = titres.firstIndex(where: { $0.id == id }) { titres[i] = t }; if titre?.id == id { titre = t }; if accueil, etape == .pret, proposees.count < 3 { proposer() } }

    // MARK: Listes
    /// Liste filtrée et triée, gardée tant que rien ne change : la vue la demande plusieurs fois par rendu.
    var titresVisibles: [Titre] {
        _ = titres; let k = "\(revision)|\(section)|\(type)|\(reglages.tri)|\(Langue.code)|\(texte)"; if visibles.cle != k { visibles = (k, calculerVisibles()) }; return visibles.l
    }
    private func calculerVisibles() -> [Titre] {
        let m = texte.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).split(separator: " ")
        return trier(titres.filter { t in
            switch section { case .favoris: if !t.favori { return false }; case .genre(let g): if t.genre != g { return false }; default: break }
            if !type.isEmpty, (t.type ?? "") != (type == "?" ? "" : type) { return false }
            guard !m.isEmpty else { return true }
            let s = (t.nom + " " + t.auteur + " " + t.resume).folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil); return m.allSatisfy { s.contains($0) }
        })
    }
    private func trier(_ l: [Titre]) -> [Titre] {
        func nom(_ a: Titre, _ b: Titre) -> Bool { a.nom.localizedStandardCompare(b.nom) == .orderedAscending }
        switch reglages.tri {
        case .recents: return l
        case .nom: return l.sorted(by: nom)
        case .annee: return l.sorted { ($0.annee ?? 9999) != ($1.annee ?? 9999) ? ($0.annee ?? 9999) < ($1.annee ?? 9999) : nom($0, $1) }
        case .type: return l.sorted { let a = $0.nomType, b = $1.nomType; return a != b ? (a.isEmpty ? false : b.isEmpty ? true : a.localizedStandardCompare(b) == .orderedAscending) : nom($0, $1) }
        case .etat: func r(_ t: Titre) -> Int { switch t.config?.etat { case .verifie: return 0; case nil: return 1; case .incertain: return 2; case .echec: return 3 } }; return l.sorted { r($0) != r($1) ? r($0) < r($1) : nom($0, $1) }
        }
    }
    /// Types présents dans la section affichée, avec leur nombre.
    var types: [(String, Int)] {
        guard case .genre(let g) = section else { return [] }
        let n = vue == .cata ? typesCata : titres.reduce(into: [String: Int]()) { if $1.genre == g { $0[$1.type?.nonVideOuNil ?? "?", default: 0] += 1 } }
        let l = Classement.liste(g); return l.isEmpty ? [] : (l + ["?"]).compactMap { k in n[k].map { (k, $0) } }
    }
    func compterTypes() { guard vue == .cata, case .genre(let g) = section, let c = catalogue else { typesCata = [:]; return }; Task { let r = await Task.detached { c.types(g) }.value; if section == .genre(g) { typesCata = r } } }
    func compte(_ s: Section) -> Int { switch s { case .favoris: return titres.lazy.filter(\.favori).count; case .genre(let g): return titres.lazy.filter { $0.genre == g }.count; default: return titres.count } }
    private var filtre: Catalogue.Filtre { var g: Genre?; if case .genre(let x) = section { g = x }; return .init(genre: rubriques.isEmpty ? g : nil, rubriques: rubriques, droit: droit, texte: texte, masquees: reglages.masquees, type: type) }
    func chercher() {
        guard vue == .cata, let c = catalogue else { return }
        if (section == .decouvrir || section == .kickstart), !texte.isEmpty { section = .tout; return }
        let f = filtre; tacheRecherche?.cancel()
        tacheRecherche = Task {
            let r = await Task.detached(priority: .userInitiated) { c.chercher(f) }.value
            guard !Task.isCancelled else { return }
            fiches = r; finListe = r.count < 200
            if section != .decouvrir && section != .kickstart, fiche == nil || !r.contains(where: { $0.id == fiche?.id }) { choisir(r.first) }
        }
    }
    func suite() {
        guard !finListe, let c = catalogue else { return }; let f = filtre, n = fiches.count; finListe = true
        Task { let r = await Task.detached { c.chercher(f, depuis: n) }.value; guard f == filtre, fiches.count == n else { return }; let vus = Set(fiches.map(\.id)); fiches += r.filter { !vus.contains($0.id) }; finListe = r.count < 200 }
    }
    func ouvrirCollection(_ c: Collection) { section = c.genre.map { .genre($0) } ?? .tout; rubriques = c.rubriques; nomRubrique = L(c.cle); chercher() }
    func choisir(_ f: Fiche?) {
        fiche = f; guard let f, extrait[f.id] == nil, f.source == "Aminet" else { return }
        // Fiche d'Aminet : auteur et description complète, lus dans le .readme du paquet.
        Task {
            try? await Task.sleep(for: .milliseconds(250)); guard fiche?.id == f.id, let u = URL(string: (f.url as NSString).deletingPathExtension + ".readme"), let d = try? await reseau.lire(u, max: 1 << 20) else { return }
            let r = Sources.readme(d); if extrait.count > 300 { extrait.removeAll() }
            extrait[f.id] = [r.champs["author"].map { L("auteur") + " : " + $0.replacingOccurrences(of: #"\S+@\S+"#, with: "", options: .regularExpression).trimmingCharacters(in: CharacterSet(charactersIn: " ()<>,")) }, r.texte.isEmpty ? nil : String(r.texte.prefix(2500))].compactMap { $0 }.joined(separator: "\n\n")
        }
    }
    private func selectionInitiale() {
        switch vue { case .biblio: titre = titresVisibles.first; chargerParties(); case .cata: fiche = catalogue?.fiche("mamiga:disque"); chercher(); case .astuces: break; case .mach: machine = machine ?? machines.first { $0.id == "a1200" } }
    }

    // MARK: Catalogue
    static let sourcesConnues = ["Aminet", "WHDLoad", "Demozoo", "itch.io"]
    func actualiser(force: Bool) async {
        guard let c = catalogue, !majEnCours else { return }; majEnCours = true; defer { majEnCours = false; relire() }
        relire(); let connues = Dictionary(uniqueKeysWithValues: c.sources().map { ($0.nom, $0) })
        func due(_ n: String) -> Bool { force || connues[n].map { Date().timeIntervalSince($0.date) > 86_400 || $0.nombre == 0 } ?? true }
        let res = ressources, net = reseau
        if connues["mAMIGA"] == nil || force || connues["mAMIGA"]!.nombre == 0 {
            await Task.detached {
                if let d = try? Data(contentsOf: res.appendingPathComponent("essentiels.json")), let l = (try? JSONSerialization.jsonObject(with: d)) as? [[String: Any]] {
                    try? c.remplacer(source: "mAMIGA", par: l.map { x in func s(_ k: String) -> String { x[k] as? String ?? "" }
                        return Fiche(id: s("id"), titre: s("titre"), genre: Genre(rawValue: s("genre")) ?? .systeme, rubrique: s("source"), resume: s("resume"), source: "mAMIGA", octets: Int64(x["octets"] as? Int ?? 0), droit: Droit(rawValue: s("droit")) ?? .libre, url: s("url"), page: s("page")) })
                }
            }.value; relire()
        }
        if connues["Demozoo"].map({ $0.nombre == 0 }) ?? true { await Task.detached { if let d = try? Data(contentsOf: res.appendingPathComponent("demozoo.json.gz")), let j = Sources.gunzip(d) { try? c.remplacer(source: "Demozoo", par: Sources.demozoo(j)) } }.value; relire() }
        // Instantané livré avec l'appli : tout Aminet est là dès le premier lancement, la version du jour suit.
        if connues["Aminet"].map({ $0.nombre == 0 }) ?? true { await Task.detached { if let d = try? Data(contentsOf: res.appendingPathComponent("aminet-index.gz")), let j = Sources.gunzip(d) { try? c.remplacer(source: "Aminet", par: Sources.aminet(j)) } }.value; relire() }
        // Premier remplissage : les noms et les types des titres déjà trouvés peuvent maintenant être complétés.
        if (connues["Aminet"]?.nombre ?? 0) == 0, !titres.isEmpty { analyser() }
        await withTaskGroup(of: Void.self) { g in
            @MainActor func source(_ n: String, _ f: @escaping @Sendable () async throws -> [Fiche]) { guard due(n) else { return }
                g.addTask { do { let l = try await f(); guard !l.isEmpty else { throw ErreurAmiga("err.reseau", n) }; try c.remplacer(source: n, par: l) } catch { c.echec(source: n, error.localizedDescription) }; await self.relire() } }
            source("Aminet") { guard let d = Sources.gunzip(try await net.lireAuPlusVite([URL(string: "https://aminet.net/INDEX.gz")!, URL(string: "https://ftp.fau.de/aminet/INDEX.gz")!])) else { return [] }; return Sources.aminet(d) }
            source("WHDLoad") { let j = try await net.lire(URL(string: "https://www.whdload.de/games/all.html")!), d = try await net.lire(URL(string: "https://www.whdload.de/demos/all.html")!); return Sources.whdload(j, jeux: true) + Sources.whdload(d, jeux: false) }
            source("itch.io") { var r: [Fiche] = [], vus = Set<String>(); for p in 1...4 { let l = Sources.itch(try await net.lire(URL(string: "https://itch.io/games/free/tag-amiga.xml?page=\(p)")!)).filter { vus.insert($0.id).inserted }; if l.isEmpty { break }; r += l }; return r }
        }
    }
    private func relire() { guard let c = catalogue else { return }; comptes = c.comptes(); sources = c.sources(); if vue == .cata { if fiche == nil { fiche = c.fiche("mamiga:disque") }; chercher() } }

    // MARK: Installer
    func action(_ f: Fiche) {
        choisir(f); echecs[f.id] = nil
        if f.id == "mamiga:disque" { lancerBureau(); return }
        if let id = presentes[f.id], let t = biblio.titre(id) { lancer(t); return }
        switch f.droit { case .page: ouvrirWeb(f.page); case .original: feuille = .original(f); case .libre: if f.url.isEmpty { ouvrirWeb(f.page) } else { installer(f) } }
    }
    func installer(_ f: Fiche, miroir: Bool = false) {
        guard taches[f.id] == nil else { return }; echecs[f.id] = nil; travaux[f.id] = Travail(etape: "etape.telecharger", part: 0)
        taches[f.id] = Task { do { try await telechargerSansFaute(f, miroir: miroir) } catch { if !(error is CancellationError) { echecs[f.id] = error.localizedDescription } }; travaux[f.id] = nil; taches[f.id] = nil }
    }
    func annuler(_ f: Fiche) { taches[f.id]?.cancel() }
    /// Aminet surchargé ou muet : le miroir prend le relais sans rien demander.
    private func telechargerSansFaute(_ f: Fiche, miroir: Bool = false) async throws {
        do { try await telecharger(f, miroir: miroir) }
        catch let e as ErreurAmiga where e.cle == "err.reseau" && f.source == "Aminet" && !Task.isCancelled { travaux[f.id] = Travail(etape: "etape.telecharger", part: -1); try await telecharger(f, miroir: !miroir) }
    }
    private func telecharger(_ f: Fiche, miroir: Bool = false) async throws {
        if disqueAbsent { throw ErreurAmiga("err.dossier.absent") }; try creerDossier()
        var u = URL(string: f.url)
        if miroir, f.source == "Aminet" { u = URL(string: f.url.replacingOccurrences(of: "https://aminet.net/", with: "https://ftp.fau.de/aminet/")) }
        guard let u else { throw ErreurAmiga("err.reseau", f.titre) }
        let id = f.id
        let (tmp, nom) = try await reseau.fichier(u, dans: dossiers.temporaire) { [weak self] p, _ in Task { @MainActor [weak self] in if self?.travaux[id]?.etape == "etape.telecharger" { self?.travaux[id]?.part = p } } }
        defer { try? FileManager.default.removeItem(at: tmp) }
        travaux[id] = Travail(etape: "etape.verifier", part: -1)
        let fichier = f.source == "Aminet" ? (f.id.split(separator: "/").last.map(String.init) ?? nom) : nom
        _ = try await recevoir(tmp, nom: fichier, fiche: f)
    }
    /// Vérifie, range et reconnaît un fichier fini. Rend le titre obtenu.
    @discardableResult func recevoir(_ tmp: URL, nom: String, fiche f: Fiche?) async throws -> Titre? {
        let racine = reglages.dossier, parType = reglages.parType, connues = romsConnues
        let (nature, octets) = try await Task.detached { () -> (Nature?, Int64) in
            let n = Int64(try tmp.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0); guard n > 0 else { throw ErreurAmiga("err.vide") }
            let h = try FileHandle(forReadingFrom: tmp); defer { try? h.close() }
            let tete = try h.read(upToCount: 32_780) ?? Data(), nat = Reconnaissance.nature(tete, octets: n, nom: nom)
            if nat == nil, String(decoding: tete.prefix(200), as: UTF8.self).lowercased().contains("<html") { throw ErreurAmiga("err.page") }
            if let nat, nat.archive, nat != .gzip { _ = try Archives.membres(tmp) }
            return (nat, n)
        }.value
        try Task.checkCancellation()
        let genre = f?.genre ?? { switch nature { case .rom: return .rom; case .disqueDur: return .disque; case .musique: return .musique; case .image: return .image; case .video: return .video; case .document: return .document; case .disquette, .cd: return .jeu; default: return Reconnaissance.nature(Data(), octets: 0, nom: nom) == nil ? .programme : .jeu } }()
        let but = try await Task.detached { try Rangement.ranger(tmp, nom: nom, genre: genre, racine: racine, parType: parType) }.value
        analyser(); await attendreAnalyse(); _ = connues
        let base = Chemin.coder(but.path.hasPrefix(racine.path + "/") ? String(but.path.dropFirst(racine.path.count + 1)) : but.lastPathComponent)
        let trouve = biblio.titres.first { $0.id == base || $0.id.hasPrefix(base + "!") || $0.disques.contains { $0 == base || $0.hasPrefix(base + "!") } }
        if let f { if let t = trouve { biblio.associer(t.id, f, nature: t.nature, octets: t.octets) } else if nature != .rom { biblio.associer(base, f, nature: nature ?? .image, octets: octets) } ; rafraichir() }
        return trouve.flatMap { biblio.titre($0.id) }
    }
    static let packNoms = ["aminet:game/jump/FaYoh2.lha": "New Adventure FaYoh 2", "aminet:game/shoot/DeluxeGalaga_E.lha": "Deluxe Galaga", "aminet:game/misc/DeluxePacman_A.lha": "Deluxe Pacman", "aminet:game/misc/amiganitzu.lha": "Amiganitzu", "aminet:game/misc/Solid2AGA.lha": "Solid 2", "aminet:demo/aga/Roots_Final.dms": "Roots 2.0", "aminet:demo/intro/hjb-edit.lha": "Edit 0.5"]
    /// Le pack s'installe même si le catalogue n'est pas encore chargé.
    private func fichePack(_ id: String) -> Fiche {
        let c = String(id.dropFirst(7)), nom = Self.packNoms[id]; var f = catalogue?.fiche(id) ?? Fiche(id: id, titre: ((c as NSString).lastPathComponent as NSString).deletingPathExtension, genre: c.hasPrefix("demo") ? .demo : .jeu, rubrique: (c as NSString).deletingLastPathComponent, resume: "", source: "Aminet", octets: 0, droit: .libre, url: "https://aminet.net/" + c, page: "https://aminet.net/package/" + (c as NSString).deletingPathExtension)
        if let nom { f.titre = nom }; return f
    }
    static let packIds = ["aminet:game/jump/FaYoh2.lha", "aminet:game/shoot/DeluxeGalaga_E.lha", "aminet:game/misc/DeluxePacman_A.lha", "aminet:game/jump/FaYoh.lha", "aminet:game/misc/amiganitzu.lha", "aminet:game/misc/Solid2AGA.lha", "aminet:demo/aga/Roots_Final.dms", "aminet:demo/intro/hjb-edit.lha"]
    func installerPack() {
        guard pack == nil else { return }; pack = 0
        Task {
            let l = Self.packIds.filter { presentes[$0] == nil }.map(fichePack); var rates = 0
            for (i, f) in l.enumerated() { packNom = f.titre; pack = Double(i) / Double(max(1, l.count)); travaux[f.id] = Travail(etape: "etape.telecharger", part: 0); do { try await telechargerSansFaute(f) } catch { rates += 1 }; travaux[f.id] = nil }
            pack = nil; if l.isEmpty && Self.packIds.contains(where: { presentes[$0] == nil }) || rates > 0 { dire(L("pack.rate", rates)) } else { packFini = true }
        }
    }
    /// Fichiers déposés ou choisis : copiés dans le dossier Amiga, l'original reste où il est.
    func ajouter(_ l: [URL]) {
        Task {
            var n = 0
            for u in l {
                do {
                    try creerDossier()
                    if u.standardizedFileURL.path.hasPrefix(reglages.dossier.standardizedFileURL.path + "/") { continue }
                    if (try? u.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                        let but = reglages.dossier.appendingPathComponent(u.lastPathComponent.nomSur); try await Task.detached { try FileManager.default.copyItem(at: u, to: but) }.value; n += 1
                    } else { let t = dossiers.temporaire.appendingPathComponent(UUID().uuidString + ".part"); try await Task.detached { try FileManager.default.copyItem(at: u, to: t) }.value; try await recevoir(t, nom: u.lastPathComponent, fiche: nil); n += 1 }
                } catch { dire(error) }
            }
            analyser(); if n > 0 { dire(L("ajoutes", n)) }
        }
    }
    func original(_ f: Fiche, _ l: [URL]) async -> Bool {
        do {
            // Ces disquettes sont déjà dans le dossier : la fiche s'y rattache, sans copie en double.
            let racine = reglages.dossier, connus = biblio.titres.filter { $0.nature == .disquette }
            if let u = l.first, let d = await Task.detached(operation: { () -> String? in
                let n = (try? u.resourceValues(forKeys: [.fileSizeKey]))?.fileSize
                return connus.first { t in let f = racine.appendingPathComponent(Chemin.clair(t.disques.first ?? t.id)); return (try? f.resourceValues(forKeys: [.fileSizeKey]))?.fileSize == n && FileManager.default.contentsEqual(atPath: f.path, andPath: u.path) }?.id
            }).value, let t = biblio.titre(d) { biblio.associer(d, f, nature: t.nature, octets: t.octets); rafraichir(); return true }
            try creerDossier(); let t = try dossiers.neuf(); defer { try? FileManager.default.removeItem(at: t) }
            let base = f.titre.nomSur; var premier: Titre?
            for (i, u) in l.enumerated() {
                let c = t.appendingPathComponent("\(i).part"); try await Task.detached { try FileManager.default.copyItem(at: u, to: c) }.value
                let e = u.pathExtension.isEmpty ? "adf" : u.pathExtension, r = try await recevoir(c, nom: l.count == 1 ? "\(base).\(e)" : "\(base) (Disk \(i + 1) of \(l.count)).\(e)", fiche: nil); premier = premier ?? r
            }
            await attendreAnalyse(); guard let p = premier ?? biblio.titres.first(where: { $0.nom == base }), let x = biblio.titres.first(where: { $0.disques.contains(p.id) }) else { throw ErreurAmiga("err.original") }
            biblio.associer(x.id, f, nature: x.nature, octets: x.octets); rafraichir(); return true
        } catch { dire(error); return false }
    }
    func retirer(_ t: Titre) {
        let c = Chemin.fichier(t.id)
        do { for x in Set(t.disques.map(Chemin.fichier) + [c]) { try FileManager.default.trashItem(at: reglages.dossier.appendingPathComponent(x), resultingItemURL: nil) }; try? preparation.remettreANeuf(t); titre = nil; analyser(); dire(L("corbeille", t.nom)) } catch { dire(error) }
    }
    func montrer(_ t: Titre) { NSWorkspace.shared.activateFileViewerSelecting([reglages.dossier.appendingPathComponent(Chemin.fichier(t.id))]) }
    func favori(_ t: Titre) { biblio.modifier(t.id) { $0.favori.toggle() }; rafraichir() }
    func poserMachine(_ t: Titre, _ m: String?) { biblio.modifier(t.id) { $0.machine = m }; rafraichir() }
    func poserProgramme(_ t: Titre, _ p: String?) { biblio.modifier(t.id) { $0.programme = p }; rafraichir() }

    // MARK: Machines
    func machine(_ id: String) -> Machine { machines.first { $0.id == id } ?? Machine.modeles.first { $0.id == id } ?? Machine.modeles[1] }
    /// Machine choisie à la main, sinon celle trouvée par la configuration automatique, sinon la plus vraisemblable.
    func machine(pour t: Titre) -> Machine {
        if let m = t.machine { return machine(m) }
        guard let c = t.config, !ConfigAuto.perime(t) else { return machine(Preparation.machine(t)) }
        var m = machine(c.machine); if m.kickstart.isEmpty { m.kickstart = c.kickstart }; m.large = c.large; m.appui = c.appui; return m
    }
    /// « Amiga 1200 · Kickstart 3.1 » : réglage en clair d'un titre.
    func reglage(_ t: Titre) -> String {
        let m = machine(pour: t); return m.nom + (m.appui == true ? " · Workbench" : "") + " · " + (Preparation.kickstart(m, roms, pour: t).map { "Kickstart " + $0.version } ?? "AROS")
    }
    func enregistrer(_ m: Machine) { if let i = machines.firstIndex(where: { $0.id == m.id }) { machines[i] = m } else { machines.append(m) }; machine = m; ecrireMachines() }
    func supprimer(_ m: Machine) { machines.removeAll { $0.id == m.id }; machine = machines.first; ecrireMachines() }
    private func ecrireMachines() { if let d = try? JSONEncoder().encode(machines) { try? d.write(to: dossiers.machines, options: .atomic) } }

    // MARK: Lancer
    func lancer(_ t: Titre, etat: Sauvegarde? = nil) {
        if disqueAbsent { dire(L("err.dossier.absent")); return }
        if t.nature.media || t.genre.media { feuille = .media(t); return }
        // Le CD d'AROS 68k ne démarre pas dans le moteur : on ouvre le même système, déjà installé.
        if ConfigAuto.cdAros(t) { lancerBureau(); return }
        demarrerPartie(titre: t, machine: machine(pour: t), etat: etat)
    }
    /// Bureau AROS, même quand un Kickstart d'origine est présent.
    func lancerBureau() { var m = machines.first { $0.id == "a4000" } ?? Machine.modeles[3]; m.kickstart = "aros"; m.depart = "bureau"; lancerMachine(m) }
    func lancerMachine(_ m: Machine, etat: Sauvegarde? = nil) {
        // Une sauvegarde d'état vient toujours d'un Kickstart d'origine : le bureau AROS n'en fait pas.
        let d = etat != nil && Preparation.kickstart(m, roms) != nil ? "kickstart" : m.departChoisi(roms, disques: disquesSysteme(m).map(\.id))
        if let t = disquesSysteme(m).first(where: { $0.id == d }) { if disqueAbsent { dire(L("err.dossier.absent")) } else { demarrerPartie(titre: t, machine: m, etat: nil) }; return }
        var m = m; if d == "bureau", !m.ppc { m.kickstart = "aros" }
        demarrerPartie(titre: nil, machine: m, etat: etat)
    }
    /// Workbench et disques durs système du dossier, à démarrer depuis une machine.
    func disquesSysteme(_ m: Machine) -> [Titre] { Preparation.disquesSysteme(m, titres, roms: roms) }
    func chargerPartiesMachine() { partiesMachine = machine.map { Sauvegarde.liste(preparation.parties("machine:" + $0.id)) } ?? [] }
    private func demarrerPartie(titre t: Titre?, machine m: Machine, etat: Sauvegarde?) {
        guard partie == nil else { return }; feuille = nil; accueil = false; reglages.accueilVu = true; config.suspendre()
        let p = Partie(self, titre: t, machine: m); partie = p; let prep = preparation, r = roms, reg = reglages.coeur
        var m = m; if m.ecran == "ecran" { m.ecran = Self.tailleEcran }
        Task { [m] in
            do {
                if prep.cdManquant(t, m) { try await chercherCdPPC() }
                if prep.whdloadManque(t) { dire(L("whdload.cours")); try await chercher(.whdload) }
                if prep.workbenchManque(t, m) { dire(L("pilote.cours")); try? await chercher(.pilotes) }        // hors ligne : le Workbench s'ouvre dans ses couleurs d'origine
                if prep.tablesManquent(t) { try? await chercher(.tables) }        // peu de jeux en ont besoin
                if !m.ppc, t == nil, Preparation.kickstart(m, r, pour: nil) == nil { for c in prep.manquants(m) { dire(L(c == .pilotes ? "pilote.cours" : "scalos.cours")); try await chercher(c) } }
                let plan = try await Task.detached(priority: .userInitiated) { try prep.plan(t, machine: m, roms: r, reglages: reg) }.value; guard partie === p else { return }; try p.demarrer(plan, etat: etat) }
            catch { if partie === p { partie = nil }; dire(error); if (error as? ErreurAmiga)?.cle == "err.programme", let t { feuille = .programme(t) } }
        }
    }
    /// Taille de l'écran du Mac en points, arrondie à ce qu'une carte graphique accepte.
    static var tailleEcran: String { let s = NSScreen.main?.frame.size ?? NSSize(width: 1920, height: 1080), k = min(1, 2560 / s.width, 1600 / s.height); return "\(Int(s.width * k) / 8 * 8)x\(Int(s.height * k) / 2 * 2)" }
    /// Dernier CD d'AROS PowerPC, environ 160 Mo, vérifié avec l'empreinte publiée à côté.
    private func chercherCdPPC() async throws {
        let prep = preparation; dire(L("ppc.cours", 0))
        guard let d = Preparation.dernierCdPPC(String(decoding: try await reseau.lire(Preparation.fluxPPC), as: UTF8.self)) else { throw ErreurAmiga("err.ppc.cd") }
        let md5 = String(decoding: try await reseau.lire(d.empreinte, max: 4096), as: UTF8.self).split(separator: " ").first.map(String.init) ?? ""
        let (f, _) = try await reseau.fichier(d.cd, dans: dossiers.temporaire) { [weak self] p, _ in let n = Int(p * 100); if n % 5 == 0 { Task { @MainActor [weak self] in if self?.partie != nil { self?.dire(L("ppc.cours", n)) } } } }
        defer { try? FileManager.default.removeItem(at: f) }; try await Task.detached { try prep.installerCdPPC(f, md5: md5) }.value
    }
    /// Pilotes Picasso96 ou Scalos : pris une seule fois, sur le site d'origine ou sur son miroir.
    func chercher(_ c: Preparation.Complement) async throws {
        let prep = preparation, (url, miroir) = c == .pilotes ? (Preparation.picasso96.url, Preparation.picasso96.miroir) : c == .scalos ? (Preparation.scalos.url, Preparation.scalos.miroir) : c == .tables ? (Preparation.relogement.url, Preparation.relogement.miroir) : Preparation.whdload
        var faute: Error = ErreurAmiga(c == .pilotes ? "err.pilote" : c == .scalos ? "err.scalos" : "err.whdload")
        for u in [url, miroir] {
            do { let (f, _) = try await reseau.fichier(URL(string: u)!, dans: dossiers.temporaire) { _, _ in }; defer { try? FileManager.default.removeItem(at: f) }; try await Task.detached { try prep.installer(c, f) }.value; return } catch { faute = error }
        }
        throw faute
    }
    // MARK: Réparation
    /// Réglages déjà tentés pour chaque titre depuis l'ouverture de l'appli.
    @ObservationIgnored private var tentes: [String: Set<ConfigAuto.Candidat>] = [:]
    @ObservationIgnored private var relance: (() -> Void)?
    private func actuel(_ p: Partie, _ t: Titre) -> ConfigAuto.Candidat {
        let k = Preparation.kickstart(p.machine, roms, pour: t).map { String($0.crc, radix: 16) } ?? "aros"
        var c = ConfigAuto.Candidat(machine: p.machine.id, kickstart: k, programme: t.programme ?? t.config?.programme, disques: t.config?.disques, large: p.machine.large); c.appui = p.machine.appui; return c
    }
    /// Ferme la partie et la relance avec le réglage suivant. Un choix fait à la main n'est changé que si l'utilisateur le demande.
    func reparer(_ p: Partie, _ motif: String, _ m: Message? = nil, demande: Bool = false) {
        guard partie === p, relance == nil, let id = p.titre?.id, let t = biblio.titre(id), t.machine == nil || demande else { return p.dire(L("cfg." + motif)) }
        relance = {}
        let c = actuel(p, t); tentes[id, default: []].insert(c); let prep = preparation, r = roms, vus = tentes[id]!
        Task {
            let programmes = await Task.detached { if t.nature == .disqueDur { return prep.sansDemarrage(t) ? ((try? Preparation.programmes(dans: prep.contenu(t), titre: t.nom).map(\.chemin)) ?? []) : [] }; return t.support != "WHDLoad" && (t.nature.archive || t.nature == .programme) ? ((try? Preparation.programmes(dans: prep.contenu(t), titre: t.nom)) ?? []).map(\.chemin) : [] }.value
            var l = ConfigAuto.candidats(t, roms: r, programmes: programmes); if let x = m.flatMap({ ConfigAuto.remede($0, apres: c, t, roms: r) }) { l.insert(x, at: 0) }
            guard partie === p else { relance = nil; return }
            guard motif != "installer", vus.count < 7, let n = l.first(where: { x in !vus.contains(x) && !vus.contains { $0.machine == x.machine && $0.kickstart == x.kickstart && $0.large == x.large && $0.programme == x.programme && $0.disques == x.disques } }) else {
                relance = nil; if !demande { retenir(t, c, .echec, motif) }
                return p.dire(L("garde.epuise", L("cfg." + motif)))
            }
            retenir(t, n, .incertain, "")
            relance = { let a = Fenetre.appli!; guard let t = a.biblio.titre(id) else { return }; a.lancer(t); a.partie?.dire(L("garde.autre", a.reglage(t))) }
            p.quitter()
        }
    }
    private func retenir(_ t: Titre, _ c: ConfigAuto.Candidat, _ e: Config.Etat, _ motif: String) {
        var k = Config(machine: c.machine, kickstart: c.kickstart, programme: c.programme, disques: c.disques, etat: e, motif: motif, signature: ConfigAuto.signature(roms)); k.large = c.large; k.appui = c.appui
        biblio.noter(t.id) { $0.config = k; $0.machine = nil }; remplacer(t.id); let b = biblio; Task.detached(priority: .utility) { b.enregistrer() }
    }
    func finPartie(_ p: Partie, normale: Bool) {
        guard partie === p else { return }
        // Le moteur s'est arrêté pendant le démarrage : c'est aussi un réglage qui ne convient pas.
        if !normale, relance == nil, p.secondes < 90, let t = p.titre.flatMap({ biblio.titre($0.id) }), t.machine == nil {
            let c = actuel(p, t); tentes[t.id, default: []].insert(c); let vus = tentes[t.id]!
            if vus.count < 7, let n = ConfigAuto.candidats(t, roms: roms, programmes: [c.programme].compactMap { $0 }).first(where: { !vus.contains($0) }) { retenir(t, n, .incertain, ""); relance = { [weak self] in guard let self, let u = biblio.titre(t.id) else { return }; lancer(u); partie?.dire(L("garde.autre", reglage(u))) } }
        }
        if normale, relance == nil, p.gardien.reussi, let t = p.titre.flatMap({ biblio.titre($0.id) }), t.machine == nil, t.config?.etat != .verifie || ConfigAuto.perime(t) { retenir(t, actuel(p, t), .verifie, "") }
        partie = nil; config.reprendre()
        if let r = relance { relance = nil; return r() }
        if let t = p.titre { biblio.modifier(t.id) { $0.lance = Date(); $0.secondes += p.secondes }; rafraichir(); titre = titres.first { $0.id == t.id }; chargerParties() }
        else { chargerPartiesMachine() }
        if !normale { dire(L("err.moteur.arrete")) }
    }
    func chargerParties() { parties = titre.map { Sauvegarde.liste(preparation.parties($0.id)) } ?? [] }
    func selectionner(_ t: Titre) { titre = t; chargerParties() }

    func ouvrirWeb(_ s: String) { guard let u = URL(string: s), u.scheme == "https" else { return }; if let w = web { w.aller(u) } else { web = Navigateur(self, u) } }
}

struct Collection: Identifiable, Sendable { var id: String { cle }; let cle: String, genre: Genre?, rubriques: [String]
    static let toutes = [Collection(cle: "col.deux", genre: .jeu, rubriques: ["game/2play"]), Collection(cle: "col.tir", genre: .jeu, rubriques: ["game/shoot"]), Collection(cle: "col.tete", genre: .jeu, rubriques: ["game/think"]),
        Collection(cle: "col.role", genre: .jeu, rubriques: ["game/role"]), Collection(cle: "col.aga", genre: .demo, rubriques: ["demo/aga", "demozoo/aga"]), Collection(cle: "col.recents", genre: .jeu, rubriques: ["itch"]),
        Collection(cle: "col.composer", genre: .musique, rubriques: ["mus/edit", "mus/misc", "mus/midi", "mus/play"]), Collection(cle: "col.coder", genre: .programme, rubriques: ["dev/amos", "dev/asm", "dev/basic", "dev/blitz", "dev/c", "dev/e", "dev/gcc", "dev/gui", "dev/lang", "dev/misc", "dev/src"]), Collection(cle: "col.internet", genre: .programme, rubriques: ["comm/tcp", "comm/www", "comm/mail", "comm/irc", "comm/net"])]
}

struct Sauvegarde: Identifiable, Equatable, Sendable {
    var id: String { fichier.path }; let fichier: URL, date: Date
    var image: URL { fichier.deletingPathExtension().appendingPathExtension("png") }
    static func liste(_ d: URL) -> [Sauvegarde] {
        ((try? FileManager.default.contentsOfDirectory(at: d, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []).filter { $0.pathExtension == "etat" }
            .map { Sauvegarde(fichier: $0, date: (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast) }.sorted { $0.date > $1.date }
    }
}

/// Surveillance du dossier (FSEvents), regroupée par seconde et demie.
final class Veille: @unchecked Sendable {
    private var flux: FSEventStreamRef?
    private let signal: @Sendable () -> Void
    init(_ u: URL, _ s: @escaping @Sendable () -> Void) {
        signal = s; var c = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil, copyDescription: nil)
        flux = FSEventStreamCreate(nil, { _, i, _, _, _, _ in if let i { Unmanaged<Veille>.fromOpaque(i).takeUnretainedValue().signal() } }, &c, [u.path] as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 1.5, FSEventStreamCreateFlags(kFSEventStreamCreateFlagNone))
        if let f = flux { FSEventStreamSetDispatchQueue(f, DispatchQueue.main); FSEventStreamStart(f) }
    }
    deinit { if let f = flux { FSEventStreamStop(f); FSEventStreamInvalidate(f); FSEventStreamRelease(f) } }
}
