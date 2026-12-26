import AppKit
import Coeur
import SwiftUI

enum Vue: String, CaseIterable { case biblio, cata, mach }
enum Section: Hashable { case tout, favoris, decouvrir, kickstart, genre(Genre) }
enum Feuille: Identifiable, Equatable {
    case reglages(String), ajouter, original(Fiche), machine(Machine), programme(Titre), media(Titre)
    var id: String { switch self { case .reglages: return "r"; case .ajouter: return "a"; case .original(let f): return "o" + f.id; case .machine(let m): return "m" + m.id; case .programme(let t): return "p" + t.id; case .media(let t): return "v" + t.id } }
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
    var section: Section = .tout { didSet { if oldValue != section { rubriques = []; chercher() } } }
    var rubriques: [String] = []
    var nomRubrique = ""
    var texte = "" { didSet { if oldValue != texte { chercher() } } }
    var droit: Droit? { didSet { chercher() } }
    var titres: [Titre] = []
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
    var accueil = false
    var message: String?
    var partie: Partie?
    var web: Navigateur?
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
        catalogue = try? Catalogue(dossiers.catalogue)
        if let d = try? Data(contentsOf: dossiers.machines), let m = try? JSONDecoder().decode([Machine].self, from: d), !m.isEmpty { machines = m }
        rafraichir(); accueil = !reglages.accueilVu; selectionInitiale()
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
    var preparation: Preparation { Preparation(dossiers: dossiers, racine: reglages.dossier, ressources: ressources) }
    func creerDossier() throws { if !FileManager.default.fileExists(atPath: reglages.dossier.path) {
        guard !reglages.dossier.path.hasPrefix("/Volumes/") || FileManager.default.fileExists(atPath: reglages.dossier.deletingLastPathComponent().path) else { throw ErreurAmiga("err.dossier.absent") }
        try FileManager.default.createDirectory(at: reglages.dossier, withIntermediateDirectories: true) } }
    func choisirDossier() {
        let p = NSOpenPanel(); p.canChooseDirectories = true; p.canChooseFiles = false; p.canCreateDirectories = true; p.directoryURL = reglages.dossier; p.prompt = L("choisir"); p.message = L("dossier.message")
        p.begin { [weak self] r in guard r == .OK, let u = p.url else { return }; MainActor.assumeIsolated { self?.poserDossier(u) } }
    }
    func poserDossier(_ u: URL) { reglages.choisir(u); titres = []; surveiller(); analyser() }
    private func surveiller() {
        veille = nil; guard reglages.surveiller, !disqueAbsent, FileManager.default.fileExists(atPath: reglages.dossier.path) else { return }
        veille = Veille(reglages.dossier) { [weak self] in Task { @MainActor in self?.analyser() } }
    }
    func basculerSurveillance(_ v: Bool) { reglages.surveiller = v; surveiller() }
    private func verifierDisque() {
        let absent = !((try? reglages.dossier.checkResourceIsReachable()) ?? false) && (reglages.accueilVu || !titres.isEmpty)
        if absent != disqueAbsent { disqueAbsent = absent; if absent { veille = nil; analyseur?.annuler() } else { surveiller(); analyser() } }
    }
    func reessayerDisque() { verifierDisque(); if disqueAbsent { dire(L("disque.toujours")) } }
    /// Une seule analyse à la fois ; une demande arrivée entre-temps en relance une à la fin.
    func analyser() {
        if tacheAnalyse != nil { encore = true; return }
        guard (try? reglages.dossier.checkResourceIsReachable()) == true else { disqueAbsent = reglages.accueilVu || !titres.isEmpty; return }
        disqueAbsent = false
        let a = Analyseur(racine: reglages.dossier, dossiers: dossiers, roms: romsConnues, archives: reglages.archives); analyseur = a
        tacheAnalyse = Task { [biblio, weak self] in
            guard let self else { return }
            let r = await Task.detached(priority: .utility) { [weak self] () -> Result<Analyseur.Bilan, Error> in
                Result { let b = try a.analyser { [weak self] f, t in Task { @MainActor [weak self] in if self?.tacheAnalyse != nil, t > 40 { self?.analyse = (f, t) } } }; biblio.recevoir(b.titres); return b }
            }.value
            tacheAnalyse = nil; analyse = nil; analyseur = nil
            switch r { case .success(let b): roms = b.roms; ecartes = b.ecartes; rafraichir()
            case .failure(let e): if (e as? ErreurAmiga)?.cle == "err.dossier.absent" { verifierDisque() } else { dire(e) } }
            if encore { encore = false; analyser() }
        }
    }
    func attendreAnalyse() async { while let t = tacheAnalyse { await t.value } }
    func rafraichir() {
        titres = biblio.titres; presentes = biblio.fichesPresentes()
        if let t = titre { titre = titres.first { $0.id == t.id } ?? (vue == .biblio ? titresVisibles.first : nil) }
    }

    // MARK: Listes
    var titresVisibles: [Titre] {
        let m = texte.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).split(separator: " ")
        return titres.filter { t in
            switch section { case .favoris: if !t.favori { return false }; case .genre(let g): if t.genre != g { return false }; default: break }
            guard !m.isEmpty else { return true }
            let s = (t.nom + " " + t.auteur + " " + t.resume).folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil); return m.allSatisfy { s.contains($0) }
        }
    }
    func compte(_ s: Section) -> Int { switch s { case .favoris: return titres.lazy.filter(\.favori).count; case .genre(let g): return titres.lazy.filter { $0.genre == g }.count; default: return titres.count } }
    private var filtre: Catalogue.Filtre { var g: Genre?; if case .genre(let x) = section { g = x }; return .init(genre: rubriques.isEmpty ? g : nil, rubriques: rubriques, droit: droit, texte: texte, masquees: reglages.masquees) }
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
        switch vue { case .biblio: titre = titresVisibles.first; chargerParties(); case .cata: fiche = catalogue?.fiche("mamiga:disque"); chercher(); case .mach: machine = machine ?? machines.first { $0.id == "a1200" } }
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
        if f.id == "mamiga:disque" { lancerMachine(machines.first { $0.id == "a4000" } ?? Machine.modeles[3]); return }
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
        let genre = f?.genre ?? { switch nature { case .rom: return .rom; case .disqueDur: return .disque; case .musique: return .musique; case .image: return .image; case .disquette, .cd: return .jeu; default: return Reconnaissance.nature(Data(), octets: 0, nom: nom) == nil ? .programme : .jeu } }()
        let but = try await Task.detached { try Rangement.ranger(tmp, nom: nom, genre: genre, racine: racine, parType: parType) }.value
        analyser(); await attendreAnalyse(); _ = connues
        let base = but.path.hasPrefix(racine.path + "/") ? String(but.path.dropFirst(racine.path.count + 1)) : but.lastPathComponent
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
                return connus.first { t in let f = racine.appendingPathComponent(t.disques.first ?? t.id); return (try? f.resourceValues(forKeys: [.fileSizeKey]))?.fileSize == n && FileManager.default.contentsEqual(atPath: f.path, andPath: u.path) }?.id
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
        guard let c = t.id.components(separatedBy: "!").first else { return }
        do { for x in Set(t.disques.map { $0.components(separatedBy: "!").first! } + [c]) { try FileManager.default.trashItem(at: reglages.dossier.appendingPathComponent(x), resultingItemURL: nil) }; try? preparation.remettreANeuf(t); titre = nil; analyser(); dire(L("corbeille", t.nom)) } catch { dire(error) }
    }
    func montrer(_ t: Titre) { NSWorkspace.shared.activateFileViewerSelecting([reglages.dossier.appendingPathComponent(t.id.components(separatedBy: "!").first!)]) }
    func favori(_ t: Titre) { biblio.modifier(t.id) { $0.favori.toggle() }; rafraichir() }
    func poserMachine(_ t: Titre, _ m: String?) { biblio.modifier(t.id) { $0.machine = m }; rafraichir() }
    func poserProgramme(_ t: Titre, _ p: String?) { biblio.modifier(t.id) { $0.programme = p }; rafraichir() }

    // MARK: Machines
    func machine(pour t: Titre) -> Machine { let id = t.machine ?? Preparation.machine(t); return machines.first { $0.id == id } ?? Machine.modeles.first { $0.id == id } ?? Machine.modeles[1] }
    func enregistrer(_ m: Machine) { if let i = machines.firstIndex(where: { $0.id == m.id }) { machines[i] = m } else { machines.append(m) }; machine = m; ecrireMachines() }
    func supprimer(_ m: Machine) { machines.removeAll { $0.id == m.id }; machine = machines.first; ecrireMachines() }
    private func ecrireMachines() { if let d = try? JSONEncoder().encode(machines) { try? d.write(to: dossiers.machines, options: .atomic) } }

    // MARK: Lancer
    func lancer(_ t: Titre, etat: Sauvegarde? = nil) {
        if disqueAbsent { dire(L("err.dossier.absent")); return }
        if t.nature == .musique || t.nature == .image || t.genre == .musique || t.genre == .image { feuille = .media(t); return }
        // Le CD d'AROS 68k ne démarre pas dans le moteur : on ouvre le même système, déjà installé.
        if t.genre == .systeme || t.nature == .cd, t.id.range(of: #"(?i)aros[^!]*m68k"#, options: .regularExpression) != nil { lancerMachine(machines.first { $0.id == "a4000" } ?? Machine.modeles[3]); return }
        demarrerPartie(titre: t, machine: machine(pour: t), etat: etat)
    }
    func lancerMachine(_ m: Machine, etat: Sauvegarde? = nil) { demarrerPartie(titre: nil, machine: m, etat: etat) }
    func chargerPartiesMachine() { partiesMachine = machine.map { Sauvegarde.liste(preparation.parties("machine:" + $0.id)) } ?? [] }
    private func demarrerPartie(titre t: Titre?, machine m: Machine, etat: Sauvegarde?) {
        guard partie == nil else { return }; feuille = nil; accueil = false; reglages.accueilVu = true
        let p = Partie(self, titre: t, machine: m); partie = p; let prep = preparation, r = roms, reg = reglages.coeur
        Task {
            do { let plan = try await Task.detached(priority: .userInitiated) { try prep.plan(t, machine: m, roms: r, reglages: reg) }.value; guard partie === p else { return }; try p.demarrer(plan, etat: etat) }
            catch { if partie === p { partie = nil }; dire(error); if (error as? ErreurAmiga)?.cle == "err.programme", let t { feuille = .programme(t) } }
        }
    }
    func finPartie(_ p: Partie, normale: Bool) {
        guard partie === p else { return }; partie = nil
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
