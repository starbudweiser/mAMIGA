import AppKit
import Coeur
import Partage

/// Configuration automatique : chaque nouveau titre est démarré sans fenêtre ni son, l'écran est regardé,
/// et la première machine sur laquelle il tourne est retenue. Tout se passe dans un dossier à part.
@MainActor @Observable final class Configurateur {
    var etat: (fait: Int, total: Int)?
    var noms: [String] = []
    var rapport: Rapport?
    /// Vrai quand l'utilisateur a demandé l'analyse : le rapport s'ouvre à la fin.
    @ObservationIgnored var montrer = false
    /// Un rapport terminé attend d'être lu.
    var nouveau = false
    @ObservationIgnored private var tache: Task<Void, Never>?
    @ObservationIgnored private var suspendu = false
    /// Une analyse finie pendant qu'une configuration s'arrête : la suivante part aussitôt après.
    @ObservationIgnored private var suite = false
    @ObservationIgnored private var fichiers = 0
    @ObservationIgnored private var charge = false
    var actif: Bool { tache != nil }
    /// Tout le dossier est essayé, en arrière-plan ; rien n'empêche de jouer entre-temps, avec le réglage déduit du nom.
    static let lot = Int.max
    static let enMemeTemps = Essai.fils ?? min(4, max(2, ProcessInfo.processInfo.activeProcessorCount / 4))
    @ObservationIgnored private var tous = false

    // MARK: Conduite
    func lancer(_ a: Appli, fichiers n: Int) {
        fichiers = n
        if !charge { charge = true; rapport = (try? Data(contentsOf: a.dossiers.rapport)).flatMap { try? JSONDecoder().decode(Rapport.self, from: $0) } }
        guard tache == nil else { suite = tache!.isCancelled; return }        // la file en cours relit la bibliothèque à chaque tour
        let s = ConfigAuto.signature(a.roms), avant = rapport
        let l = a.reglages.autoConfig ? a.titres.filter { ConfigAuto.aFaire($0, s) } : []
        guard !l.isEmpty else {
            let r = dresser(a, interrompu: false); let change = avant.map { !$0.memeContenu(r) } ?? !a.titres.isEmpty
            if change || montrer { garder(a, r); presenter(a, nouveautes: change && avant != nil ? 1 : 0) }
            return
        }
        tache = Task { [weak self, weak a] in
            guard let self, let a else { return }
            let dossier = a.reglages.dossier, n = await conduire(a, s); tache = nil; etat = nil; noms = []
            if suite || dossier != a.reglages.dossier { suite = false; if a.analyse == nil { lancer(a, fichiers: fichiers) }; return }
            let r = dresser(a, interrompu: Task.isCancelled); garder(a, r)
            if !Task.isCancelled { presenter(a, nouveautes: n) }
            // Des ROM ou des titres arrivés pendant les essais sont traités à la suite.
            if !Task.isCancelled, a.reglages.autoConfig, ConfigAuto.signature(a.roms) != s { lancer(a, fichiers: fichiers) }
        }
    }
    func suspendre() { suspendu = true }
    func reprendre() { suspendu = false }
    func arreter() { tache?.cancel() }
    func refaire(_ a: Appli, _ l: [Titre]) {
        for t in l where t.machine == nil { a.biblio.noter(t.id) { $0.config = nil } }
        a.biblio.enregistrer(); a.rafraichir(); montrer = l.count > 1; lancer(a, fichiers: fichiers)
    }

    /// Essaie tout ce qui reste, sans limite de nombre.
    func toutVerifier(_ a: Appli) { tous = true; montrer = true; lancer(a, fichiers: fichiers) }

    private func conduire(_ a: Appli, _ s: String) async -> Int {
        try? await Task.sleep(for: .milliseconds(300))
        let max = tous ? Int.max : Self.lot; tous = false
        var faits = Set<String>(), ecrit = Date()
        await withTaskGroup(of: String.self) { g in
            var cours = 0
            while !Task.isCancelled {
                var reste = a.titres.filter { ConfigAuto.aFaire($0, s) && !faits.contains($0.id) }
                // Les titres favoris ou déjà joués passent en premier.
                if reste.count > max - faits.count { reste = Array((reste.filter { $0.favori || $0.lance != nil } + reste.filter { !$0.favori && $0.lance == nil }).prefix(Swift.max(0, max - faits.count))) }
                etat = (faits.count - cours, faits.count + reste.count)
                if cours < Self.enMemeTemps, !suspendu, !a.disqueAbsent, !ProcessInfo.processInfo.isLowPowerModeEnabled, let t = Self.premier(reste, a.vitrine) {
                    faits.insert(t.id); noms.append(t.nom); cours += 1
                    let roms = a.roms; g.addTask { [weak self] in await self?.essayer(a, t, roms, s); return t.nom }
                    continue
                }
                if cours == 0 { if reste.isEmpty { break }; try? await Task.sleep(for: .milliseconds(500)); continue }
                if let n = await g.next() { cours -= 1; if let i = noms.firstIndex(of: n) { noms.remove(at: i) } }
                if Date().timeIntervalSince(ecrit) > 20 { ecrit = Date(); let b = a.biblio; await Task.detached(priority: .utility) { b.enregistrer() }.value }
            }
            g.cancelAll()
        }
        let b = a.biblio; await Task.detached(priority: .utility) { b.enregistrer() }.value
        try? FileManager.default.removeItem(at: a.dossiers.essais)
        return faits.count
    }

    /// Ordre des essais : la vitrine de l'accueil, puis les favoris et les titres déjà joués, puis le reste.
    private static func premier(_ l: [Titre], _ vitrine: [String]) -> Titre? { l.first { vitrine.contains($0.id) } ?? l.first { $0.favori || $0.lance != nil } ?? l.first }

    // MARK: Essai d'un titre
    @ObservationIgnored private var cherche = false
    private nonisolated static let verrou = NSLock()
    /// Banc d'essai : règle ces titres, quatre à la fois, et rend le verdict de chacun.
    func essayerSeuls(_ a: Appli, _ ids: [String]) async -> [String] {
        await withTaskGroup(of: String.self) { g in
            var l = ids[...], r: [String] = []
            @MainActor func suivant() { guard let id = l.popFirst() else { return }; let roms = a.roms, s = ConfigAuto.signature(roms)
                g.addTask { @MainActor in guard let t = a.titres.first(where: { $0.id == id }) else { return "absent \(id)" }; let d = Date(); a.biblio.noter(id) { $0.config = nil }; await self.essayer(a, t, roms, s); let c = a.biblio.titre(id)?.config
                    if let u = Essai.releve { Essai.noter([Preparation.cle(id), c?.etat.rawValue ?? "rien", c?.motif ?? "", (c?.machine ?? "") + (c?.large == true ? "L" : ""), c?.kickstart ?? "", String(Int(Date().timeIntervalSince(d))), id].joined(separator: "\t"), u) }
                    return "\(t.nom) : \(c.map { $0.etat.rawValue + " " + $0.motif + " " + $0.machine } ?? "rien") \(Int(Date().timeIntervalSince(d))) s" } }
            for _ in 0..<Self.enMemeTemps { suivant() }
            while let x = await g.next() { r.append(x); suivant() }; return r
        }
    }
    private func essayer(_ a: Appli, _ t: Titre, _ roms: [RomTrouvee], _ s: String) async {
        let racine = a.reglages.dossier, d = a.dossiers.pourEssais(), prep = { var p = Preparation(dossiers: d, racine: racine, ressources: a.ressources); p.bureaux = a.bureaux; p.essai = true; return p }(), reg = a.reglages.coeur
        if prep.whdloadManque(t) || prep.tablesManquent(t), !cherche { cherche = true; defer { cherche = false }; if prep.whdloadManque(t) { try? await a.chercher(.whdload) }; if prep.tablesManquent(t) { try? await a.chercher(.tables) } }
        while cherche { try? await Task.sleep(for: .milliseconds(200)) }
        let programmes: [String]
        do { programmes = try await Task.detached(priority: .utility) { if t.nature == .disqueDur { return prep.sansDemarrage(t) ? Preparation.programmes(dans: try prep.contenu(t), titre: t.nom).map(\.chemin) : [] }; return t.support != "WHDLoad" && (t.nature.archive || t.nature == .programme) ? Preparation.programmes(dans: try prep.contenu(t), titre: t.nom).map(\.chemin) : [] }.value }
        catch { if Task.isCancelled || !present(a, racine, t) { return }; return noter(a, t, Config(machine: Preparation.machine(t), kickstart: "", etat: .echec, motif: "illisible", signature: s)) }
        defer { try? prep.oublier(t); try? FileManager.default.removeItem(at: prep.parties(t.id)) }
        if t.support != "WHDLoad", (t.nature.archive || t.nature == .programme) && programmes.isEmpty && t.programme == nil { return noter(a, t, Config(machine: Preparation.machine(t), kickstart: "", etat: .echec, motif: "programme", signature: s)) }
        var meilleur: Config?
        var file = ConfigAuto.candidats(t, roms: roms, programmes: programmes), faits = 0, menus = 0, permute = false, vus = Set<ConfigAuto.Candidat>()
        var appuye = false
        while faits < 8 {
            if file.isEmpty {
                // Rien ne démarre seul : le disque est présenté à un Workbench du dossier, ou au bureau AROS sans Kickstart d'origine.
                guard !appuye, t.nature == .disquette || t.nature.archive || t.nature == .disqueDur && prep.sansDemarrage(t), t.support != "WHDLoad", !ConfigAuto.accessoire(t), let x = meilleur, x.etat == .echec, ["disque", "invite"].contains(x.motif) || t.nature == .disqueDur, a.partie == nil || !suspendu else { break }
                appuye = true; if ProcessInfo.processInfo.environment["MAMIGA_ESSAI"] != nil { print("appui", t.nom, prep.bureaux.map(\.nom), prep.ouvrable(t)) }
                guard await Task.detached(priority: .utility, operation: { prep.ouvrable(t) }).value else { break }
                if let w = prep.bureaux.first, prep.workbenchManque(w, a.machine("a1200")), !cherche { cherche = true; try? await a.chercher(.pilotes); _ = a.dossiers.pourEssais(); cherche = false }
                var c = ConfigAuto.Candidat(machine: "a1200", kickstart: "aros", programme: nil)
                if let w = prep.bureaux.first, let k = DisqueSysteme.version(w).flatMap({ Preparation.generation(a.machine("a1200"), roms, $0) }) { c.kickstart = String(k.crc, radix: 16) }
                c.appui = true; file.append(c)
            }
            let c = file.removeFirst(); guard vus.insert(c).inserted else { continue }; faits += 1
            var m = a.machine(c.machine); m.kickstart = c.kickstart; m.large = c.large; m.appui = c.appui; var u = t; u.programme = c.programme; u.config = c.disques.map { Config(machine: c.machine, kickstart: c.kickstart, disques: $0, etat: .incertain, signature: s) }
            while suspendu, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(500)) }
            guard !Task.isCancelled, !a.disqueAbsent, a.reglages.dossier == racine else { return }
            guard let (j, vivant, image) = await essai(a, prep, d, u, m, roms, reg) else { if Task.isCancelled || suspendu { return }; continue }
            var v = j.verdict(vivant: vivant, fixe: DisqueSysteme.version(t) != nil || Preparation.systemeInstalle(t), demo: t.genre == .demo)
            var k = { var k = Config(machine: c.machine, kickstart: c.kickstart, programme: c.programme, disques: c.disques, etat: v.etat, motif: v.motif, signature: s); k.large = c.large; k.appui = c.appui; return k }()
            if c.appui == true { if v.etat == .verifie || v.motif == "invite" || v.motif == "fixe" { v = (.verifie, "appui"); k.etat = v.etat; k.motif = v.motif } else { continue } }
            // Un jeu qui réclame un code de son manuel marche ; une autre copie en est peut-être dispensée.
            if v.motif == "protection", file.contains(where: { $0.disques != nil }) { file.removeAll { $0.disques == nil }; if meilleur?.etat != .verifie { meilleur = k }; continue }
            if let x = j.message, v.etat == .echec, let r = ConfigAuto.remede(x, apres: c, t, roms: roms) { file.insert(r, at: 0) }
            // Aucune machine ne démarre sur la première disquette : une autre du même jeu est peut-être faite pour ça.
            if v.motif == "disque", !permute, c.disques == nil, t.disques.count > 1 {
                permute = true
                if let i = await Task.detached(priority: .utility, operation: { prep.amorce(t) }).value, i > 0 { var n = c; n.disques = [t.disques[i]] + t.disques[..<i] + t.disques[(i + 1)...]; file.insert(n, at: 0) }
            }
            if v.motif == "installer" { meilleur = k; break }
            // Le même menu immobile sur deux consoles : il attend un choix, inutile de chercher plus loin.
            if t.nature == .cd, v.motif == "fixe" { menus += 1; if menus == 2 { break } }
            if v.etat == .verifie { if let n = Identification.parProgramme(t, c.programme, bible: Bible.commune, catalogue: a.catalogue) { a.biblio.noter(t.id) { $0.nomTrouve = n; $0.nom = n } }; if let image, c.appui != true, a.biblio.titre(t.id)?.lance == nil { a.images.poser(image, titre: t.id) }; return noter(a, t, k) }
            if meilleur == nil || (meilleur!.etat == .echec && v.etat == .incertain) { meilleur = k }
        }
        if var k = meilleur {
            // Aucune machine ne fait mieux qu'un écran fixe mais dessiné : le titre attend une action, il a démarré.
            if k.etat == .incertain, k.motif == "fixe" { k.etat = .verifie }
            if k.etat != .verifie, ConfigAuto.accessoire(t) { k.etat = .echec; k.motif = "donnees" }
            meilleur = k
        }
        // Aucun réglage n'a pu être préparé : fichier abîmé ou incomplet.
        if meilleur == nil, !Task.isCancelled, !suspendu, !a.disqueAbsent, present(a, racine, t) { meilleur = Config(machine: Preparation.machine(t), kickstart: "", etat: .echec, motif: "illisible", signature: s) }
        if let meilleur { noter(a, t, meilleur) }
    }
    /// Le titre est toujours là : sinon, un échec ne dirait rien de lui.
    private func present(_ a: Appli, _ racine: URL, _ t: Titre) -> Bool { a.reglages.dossier == racine && FileManager.default.fileExists(atPath: racine.appendingPathComponent(Chemin.fichier(t.id)).path) }
    private func noter(_ a: Appli, _ t: Titre, _ c: Config) { a.biblio.noter(t.id) { if $0.machine == nil { $0.config = c } }; a.remplacer(t.id) }

    /// Écrans de la machine sans disque, pour reconnaître un titre qui n'a pas démarré. Le recadrage évolue et AROS s'anime : plusieurs vues.
    @ObservationIgnored private var repos: [String: [Regard]] = [:]
    private func auRepos(_ a: Appli, _ p: Preparation, _ d: Dossiers, _ m: Machine, _ roms: [RomTrouvee], _ r: Preparation.Reglages) async -> [Regard] {
        let cle = m.modele + m.kickstart; if let x = repos[cle] { return x }
        guard let e = try? await Self.ouvrir(p, d, nil, m, roms, r) else { return [] }
        var l: [Regard] = []; let debut = Date()
        for palier in m.kickstart == "aros" ? stride(from: UInt32(500), through: 2_900, by: 150) : stride(from: UInt32(500), through: 2_300, by: 600) {
            while partage_images_total(e.partage) < palier, e.enMarche, !Task.isCancelled, Date().timeIntervalSince(debut) < 40 { try? await Task.sleep(for: .milliseconds(40)) }
            if let x = e.regard(), !x.vide, !l.contains(x) { l.append(x) }
        }
        let entier = e.enMarche && partage_images_total(e.partage) >= 2_300; await e.arreter(); if entier, !l.isEmpty { repos[cle] = l }; return l
    }
    private nonisolated static func ouvrir(_ p: Preparation, _ d: Dossiers, _ t: Titre?, _ m: Machine, _ roms: [RomTrouvee], _ r: Preparation.Reglages) async throws -> Session {
        try await Task.detached(priority: .utility) {
            let plan = try verrou.withLock { try p.plan(t, machine: m, roms: roms, reglages: r) }
            let e = try Session(plan: plan, moteur: Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/mamiga-moteur"), dossiers: d, fond: true); e.vitesse(0); return e
        }.value
    }
    private func essai(_ a: Appli, _ p: Preparation, _ d: Dossiers, _ t: Titre, _ m: Machine, _ roms: [RomTrouvee], _ r: Preparation.Reglages) async -> (Jugement, Bool, CGImage?)? {
        var j = Jugement(repos: t.nature == .disquette || t.nature == .cd || t.nature == .disqueDur ? await auRepos(a, p, d, m, roms, r) : [])
        let e: Session
        do { e = try await Self.ouvrir(p, d, t, m, roms, r) } catch { if ProcessInfo.processInfo.environment["MAMIGA_ESSAI"] != nil { print("essai impossible", t.nom, m.nom, m.appui == true, error.localizedDescription) }; return nil }
        // Durée comptée en temps Amiga (90 s) : le résultat ne dépend pas de la vitesse du Mac. 25 s réelles au plus.
        // Une console montre d'abord son logo animé, qui ne dit rien du disque.
        let debut = Date(); var prochain: UInt32 = m.console ? 1_100 : 250, image: CGImage?, appuis = 0, richesse = 0, lu: Regard?, disque = 0, depuis: UInt32?, lectures = 0; let volumes = p.volumes(t)
        while e.enMarche, !Task.isCancelled, !suspendu, partage_images_total(e.partage) < 4_500, Date().timeIntervalSince(debut) < (partage_images_total(e.partage) < 2_500 ? 60 : 25) {
            try? await Task.sleep(for: .milliseconds(60)); let n = partage_images_total(e.partage); guard n >= prochain else { continue }; prochain = n + 150
            if !j.son, e.sonore() { j.son = true }; partage_poser_son_lu(e.partage, partage_son_ecrit(e.partage))        // personne n'écoute : l'anneau est vidé
            if let x = e.regard() { let b = j.bonnes; j.voir(x); if j.bonnes > b, let i = e.image() { let c = Session.richesse(i); if c > richesse { image = i; richesse = c } } }
            // Écran immobile : son texte dit souvent quoi faire, ou pourquoi ça ne marche pas.
            if let m = j.message, let x = depuis, ![.protection, .repos, .bureau, .saisie].contains(m), !m.motif.isEmpty, n >= x + 700 { break }
            // Le bureau aperçu a laissé la place au jeu.
            if let m = j.message, m != .protection, let x = e.regard(), !x.vide, let y = lu, x.ecart(y) > 0.3 { j.message = nil }
            if let x = e.regard(), x.vide ? e.trace() : j.figes >= 1 && lu.map({ $0.ecart(x) > 0.004 }) ?? true, let i = e.image() {
                lu = x; let quoi = await Lecteur.message(i)
                if let k = quoi.flatMap({ Self.numero($0, volumes, Preparation.numeros(t)) }) {
                    if k >= 1, k <= Int(partage_nb_disques(e.partage)), k - 1 != disque, await e.ordre(4, k - 1) { disque = k - 1; j.demandes += 1; try? await Task.sleep(for: .milliseconds(60)); partage_manette(e.partage, 1, 1); partage_poser_souris_boutons(e.partage, 1); appuis = 1; lu = nil }
                } else if let quoi, !ConfigAuto.satisfait(quoi, m) {
                    if j.message != quoi { j.message = quoi; depuis = n }
                    // « You need 3 Meg » n'est parfois qu'une note avant le chargement : seule une panne arrête l'essai aussitôt.
                    if quoi == .panne { break }
                } else { j.message = nil }
            }
            if j.perdu { break }
            // Avant de conclure, un dernier regard au texte : une animation ne prouve rien si l'écran réclame une disquette.
            // AROS attend une disquette derrière des yeux qui bougent et ne montre son texte que par moments : trois lectures.
            if j.suffisant, n >= 2_250 {
                if let i = e.image(), let x = await Lecteur.message(i), x != .protection, !x.motif.isEmpty { j.message = x; break }
                lectures += 1; if m.kickstart != "aros" || !(t.nature == .disquette || t.nature == .cd) || lectures >= 4 { break }
            }
            // Fenêtre AmigaDOS immobile : beaucoup de disquettes attendent « Entrée » après une notice.
            if j.figes >= 2, j.figes % 3 == 2, let x = e.regard(), x.invite { partage_touche(e.partage, 13, true); try? await Task.sleep(for: .milliseconds(50)); partage_touche(e.partage, 13, false) }
            // Écran-titre immobile : un appui sur « feu » et un clic, pour voir si le jeu réagit.
            if j.immobile || appuis % 2 == 1 || n > 900 && j.vues % 3 == 0, appuis < 24 { appuis += 1; let port: UInt32 = 1; if appuis % 2 == 1 { partage_manette(e.partage, port, 1); partage_poser_souris_boutons(e.partage, 1) } else { partage_manette(e.partage, port, 0); partage_poser_souris_boutons(e.partage, 0) } }
        }
        if ProcessInfo.processInfo.environment["MAMIGA_ESSAI"] != nil { print("essai", t.nom, m.nom, m.kickstart, String(format: "%.1f s", Date().timeIntervalSince(debut)), partage_images_total(e.partage), "bonnes", j.bonnes, "bouge", j.bouge, "son", j.son, "invites", j.invites, "attentes", j.attentes, "erreurs", j.erreurs, "vues", j.vues, "demandes", j.demandes, "message", j.message.map { "\($0)" } ?? "-"); fflush(stdout) }
        if let d = Essai.planche, let i = e.image() { Images.ecrire(i, d.appendingPathComponent(Preparation.cle(t.id) + "-\(m.id)\(m.large == true ? "L" : "")\(m.appui == true ? "W" : "")-\(m.kickstart == "aros" ? "aros" : "rom").jpg"), type: "public.jpeg") }
        // Sous AROS, une disquette qui finit sur un écran nu n'a rien lancé.
        if m.kickstart == "aros", t.nature == .disquette, j.message == nil, let x = e.regard(), x.vide || x.couleurs <= 2 || x.garni < 0.05 { j.message = .repos }
        // Une question dans une fenêtre AmigaDOS : le programme attend l'utilisateur, il a démarré.
        if j.message == nil, let x = e.regard(), x.invite, let i = e.image(), case let l = await Lecteur.lire(i) {
            if Lecture.demande(l) { j.message = .saisie } else if Lecture.barre(l), x.icones { j.message = .bureau }
        }
        let vivant = e.enMarche, coupe = Task.isCancelled || suspendu; await e.arreter()
        return coupe ? nil : (j, vivant, image)
    }

    /// Numéro de la disquette demandée, par son rang ou par son nom.
    nonisolated static func numero(_ m: Message, _ volumes: [String], _ rangs: [Int] = []) -> Int? {
        switch m {
        case .disque(let k): return rangs.firstIndex(of: k).map { $0 + 1 } ?? k
        case .volume(let v):
            func net(_ s: String) -> String { s.lowercased().filter { $0.isLetter || $0.isNumber } }
            let x = net(v); return volumes.firstIndex { net($0) == x }.map { $0 + 1 } ?? (volumes.count > 1 ? (x.last?.wholeNumberValue).flatMap { (1...volumes.count).contains($0) ? $0 : nil } : nil)
        default: return nil
        }
    }

    // MARK: Rapport
    private func dresser(_ a: Appli, interrompu: Bool) -> Rapport {
        var r = Rapport(); r.fichiers = fichiers; r.interrompu = interrompu; r.ecartes = a.ecartes
        r.roms = a.roms.filter { $0.type != "INCONNUE" && !$0.type.hasPrefix("AROS") }.count; r.romsInconnues = a.roms.filter { $0.type == "INCONNUE" }.count
        r.machines = a.machines.map { .init(id: $0.id, nom: $0.nom, detail: Preparation.kickstart($0, a.roms)?.nom ?? "AROS") }
        for t in a.titres.sorted(by: { $0.nom.localizedStandardCompare($1.nom) == .orderedAscending }) {
            if !ConfigAuto.concerne(t) { if ConfigAuto.cdAros(t) { r.prets.append(.init(id: t.id, nom: t.nom, detail: a.machine("a4000").nom + " · AROS")) } else { r.media += 1 }; continue }
            if t.machine != nil { r.choisis += 1; continue }
            r.copies += t.copies?.count ?? 0
            guard let c = t.config else { r.prevus += 1; continue }
            let l = Rapport.Ligne(id: t.id, nom: t.nom, detail: a.reglage(t), motif: c.motif)
            switch c.etat { case .verifie: r.prets.append(l); case .incertain: r.incertains.append(l); case .echec: r.echecs.append(l) }
        }
        return r
    }
    private func garder(_ a: Appli, _ r: Rapport) { rapport = r; if let d = try? JSONEncoder().encode(r) { try? d.write(to: a.dossiers.rapport, options: .atomic) } }
    /// Le rapport s'ouvre après une analyse demandée ou un lot de nouveaux titres ; sinon un bandeau le signale.
    private func presenter(_ a: Appli, nouveautes n: Int) {
        let ouvrir = (montrer || n >= 3) && !a.titres.isEmpty; montrer = false
        if ouvrir, a.partie == nil, a.web == nil, a.feuille == nil || a.feuille?.id == "r", !a.accueil { nouveau = false; a.feuille = .rapport } else if n > 0 || ouvrir { nouveau = true }
    }
}
