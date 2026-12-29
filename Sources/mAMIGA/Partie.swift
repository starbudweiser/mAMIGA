import AVFoundation
import QuickLookThumbnailing
import AppKit
import Coeur
import ImageIO
import Partage
import SwiftUI

/// Une partie vue par l'interface : session, son, commandes, sauvegardes.
@MainActor @Observable final class Partie {
    @ObservationIgnored unowned let appli: Appli
    let titre: Titre?, machine: Machine
    var session: Session?
    @ObservationIgnored private let son = Son()
    private(set) var plan: Plan?
    var pause = false
    var vitesse = 1
    var options = false { didSet { if options { aide = false } } }
    var aide = false { didSet { if aide { options = false; appli.entrees.liberer(); appli.entrees.relacher() } } }
    var captive = false
    var info = ""
    var avis = ""
    var images = 0
    var disque = 0
    var nbDisques = 0
    @ObservationIgnored private var debut = Date()
    @ObservationIgnored private var horloge: Timer?
    @ObservationIgnored private var dernier: UInt32 = 0
    @ObservationIgnored private var vignette: CGImage?
    @ObservationIgnored private var fin = false
    @ObservationIgnored private(set) lazy var gardien = Gardien(self)
    /// Vrai si la partie reprend une sauvegarde : son réglage a déjà fait ses preuves.
    @ObservationIgnored private(set) var reprise = false
    @ObservationIgnored private var effacer: Task<Void, Never>?
    /// Le bureau avec carte graphique écrit sur son disque : ni sauvegarde d'état, ni rembobinage.
    var etats: Bool { plan?.ppc != true && !(plan?.arguments.contains { $0.contains("gfxcard_size=") } ?? false) }
    var nom: String { titre?.nom ?? machine.nom }
    var secondes: Int { max(0, Int(Date().timeIntervalSince(debut))) }

    init(_ a: Appli, titre: Titre?, machine: Machine) { appli = a; self.titre = titre; self.machine = machine }

    func demarrer(_ p: Plan, etat: Sauvegarde?) throws {
        plan = p; reprise = etat != nil
        let m = Bundle.main.bundleURL.appendingPathComponent(p.ppc ? "Contents/Helpers/mamiga-ppc" : "Contents/Helpers/mamiga-moteur")
        let s = try Session(plan: p, moteur: m, dossiers: appli.dossiers)
        s.surFin = { [weak self] ok in Task { @MainActor in self?.terminer(ok) } }
        session = s; debut = Date(); son.volume = Float(appli.reglages.volume); son.demarrer(s.partage)
        appli.entrees.surCapture = { [weak self] v in self?.captive = v; if v { self?.dire(L("souris.liberer")) } }
        appli.entrees.brancher(s)
        horloge = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.seconde() } }; horloge?.tolerance = 0.1
        if appli.reglages.pleinEcran, let w = Fenetre.principale, !w.styleMask.contains(.fullScreen) { w.toggleFullScreen(nil) }
        if let e = etat { Task { for _ in 0..<300 where (session.map { partage_images_total($0.partage) } ?? 999) < 60 { try? await Task.sleep(for: .milliseconds(20)) }; if await session?.ordre(2, 0, e.fichier.path) != true { dire(L("partie.illisible")) } } }
        if p.aros, titre != nil, titre?.nature == .disquette { dire(L("aros.avis")) }
        if !p.aros, !p.ppc, titre == nil, etat == nil, !machine.console { dire(L("depart.avis")) }
    }
    private func seconde() {
        guard let s = session else { return }; let n = partage_images_total(s.partage); images = Int(n &- dernier); dernier = n
        nbDisques = Int(partage_nb_disques(s.partage)); disque = Int(partage_disque(s.partage))
        gardien.tour()
        if n > 400, n / 50 % 10 == 0, let i = s.image(), Session.parlante(i) { vignette = i }        // la dernière image parlante servira de vignette
    }
    /// Le titre n'a pas démarré avec ce réglage : mAMIGA en essaie un autre.
    func echouer(_ motif: String, _ m: Message? = nil) { appli.reparer(self, motif, m) }
    func dire(_ t: String) { avis = t; effacer?.cancel(); effacer = Task { try? await Task.sleep(for: .seconds(max(4, t.count / 13))); if !Task.isCancelled { avis = "" } } }
    var trous: Int { son.trous }
    func crete() -> Int { guard let p = session?.partage, let s = partage_son(p) else { return 0 }; var m = 0; for i in 0..<65_536 { m = max(m, abs(Int(s[i]))) }; return m }
    func basculerPause(_ v: Bool? = nil) { pause = v ?? !pause; session?.pause(pause); if pause { appli.entrees.liberer(); appli.entrees.relacher() } }
    func poserVitesse(_ v: Int) { vitesse = v; session?.vitesse(v) }
    func volume(_ v: Double) { appli.reglages.volume = v; son.volume = Float(v) }
    func rembobiner() { guard let s = session else { return }; Task { let ok = await s.ordre(3, 10); dire(L(ok ? "rembobine" : "rembobine.non")); if pause { basculerPause(false) } } }
    func redemarrer() { guard let s = session else { return }; Task { _ = await s.ordre(5) } }
    func changerDisque(_ i: Int) { guard let s = session else { return }; Task { if await s.ordre(4, i) { disque = i; dire(L("disque.insere", i + 1)) } } }
    func sauvegarder() {
        guard let s = session else { return }; let d = appli.preparation.parties(titre?.id ?? "machine:" + machine.id)
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH.mm.ss"; let u = d.appendingPathComponent(f.string(from: Date()) + ".etat"), im = s.image()
        Task {
            try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
            guard await s.ordre(1, 0, u.path) else { return dire(L("sauve.non")) }
            if let im { Images.ecrire(im, u.deletingPathExtension().appendingPathExtension("png")) }
            for v in Sauvegarde.liste(d).dropFirst(30) { try? FileManager.default.removeItem(at: v.fichier); try? FileManager.default.removeItem(at: v.image) }
            dire(L("sauve"))
        }
    }
    func capturer() {
        guard let i = session?.image(), let d = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first else { return }
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH.mm.ss"; let u = d.appendingPathComponent("mAMIGA", isDirectory: true); try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        dire(L(Images.ecrire(i, u.appendingPathComponent("\(nom.nomSur) \(f.string(from: Date())).png")) ? "capture" : "err.ecrire"))
    }
    func quitter() {
        guard let s = session else { appli.partie = nil; return }
        if let i = s.image(), Session.parlante(i) { vignette = i }
        appli.entrees.debrancher(); son.arreter(); Task { await s.arreter(); terminer(true) }
    }
    private func terminer(_ ok: Bool) {
        guard !fin else { return }; fin = true; horloge?.invalidate(); son.arreter(); appli.entrees.debrancher()
        if let t = titre, let v = vignette { appli.images.poser(v, titre: t.id) }
        session = nil; appli.finPartie(self, normale: ok)
    }
}

/// Vignettes : captures des sources et dernières images des parties. Réduites, gardées sur disque, plafonnées en mémoire.
@MainActor final class Images {
    private let dossier: URL, cache = NSCache<NSString, NSImage>()
    private var cours: [String: Task<NSImage?, Never>] = [:]
    private static let session: URLSession = { let c = URLSessionConfiguration.ephemeral; c.httpMaximumConnectionsPerHost = 4; c.timeoutIntervalForRequest = 20; c.httpAdditionalHeaders = ["User-Agent": Reseau.agent]; c.urlCache = nil; return URLSession(configuration: c) }()
    init(_ d: URL) { dossier = d; cache.totalCostLimit = 60 << 20 }
    private func fichier(_ k: String) -> URL { dossier.appendingPathComponent(Preparation.cle(k) + ".jpg") }
    func poser(_ i: CGImage, titre: String) { let u = fichier("titre:" + titre); Images.ecrire(i, u, type: "public.jpeg"); cache.removeObject(forKey: ("titre:" + titre) as NSString) }
    func enMemoire(_ k: String) -> NSImage? { cache.object(forKey: k as NSString) }

    /// Aperçu d'une vidéo ou d'un PDF, fait par macOS la première fois qu'on le voit.
    private func apercu(_ t: Titre, _ racine: URL) async -> NSImage? {
        guard t.nature == .video || t.nature == .document, !t.id.contains("!"), !sansApercu.contains(t.id) else { return nil }
        let u = racine.appendingPathComponent(Chemin.fichier(t.id))
        // Le début d'une vidéo est souvent noir : l'image est prise au dixième de sa durée.
        if t.nature == .video {
            let v = AVURLAsset(url: u), g = AVAssetImageGenerator(asset: v); g.maximumSize = CGSize(width: 640, height: 480); g.appliesPreferredTrackTransform = true
            if let d = try? await v.load(.duration), let (i, _) = try? await g.image(at: CMTimeMultiplyByFloat64(d, multiplier: 0.1)) { poser(i, titre: t.id); return garder(i, "titre:" + t.id) }
        }
        let r = QLThumbnailGenerator.Request(fileAt: u, size: CGSize(width: 640, height: 480), scale: 1, representationTypes: .thumbnail)
        guard let i = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: r).cgImage else { sansApercu.insert(t.id); return nil }
        poser(i, titre: t.id); return garder(i, "titre:" + t.id)
    }
    private var sansApercu = Set<String>()
    func titre(_ t: Titre, racine: URL? = nil) async -> NSImage? { if let racine, enMemoire("titre:" + t.id) == nil, !FileManager.default.fileExists(atPath: fichier("titre:" + t.id).path), let i = await apercu(t, racine) { return i }; if let i = await locale("titre:" + t.id, fichier("titre:" + t.id)) { return i }; return t.image.isEmpty ? nil : await distante(t.image) }
    func locale(_ k: String, _ u: URL) async -> NSImage? {
        if let i = enMemoire(k) { return i }
        guard let i = await Task.detached(priority: .utility, operation: { Images.reduire(CGImageSourceCreateWithURL(u as CFURL, nil)) }).value else { return nil }
        return garder(i, k)
    }
    func distante(_ s: String) async -> NSImage? {
        if let i = enMemoire(s) { return i }
        guard let u = URL(string: s), u.scheme == "https" else { return nil }
        if let t = cours[s] { return await t.value }
        let f = fichier(s)
        let t = Task { () -> NSImage? in
            if let i = await locale(s, f) { return i }
            guard let (d, r) = try? await Images.session.data(from: u), (r as? HTTPURLResponse)?.statusCode == 200, d.count < 12 << 20 else { return nil }
            guard let i = await Task.detached(priority: .utility, operation: { () -> CGImage? in let i = Images.reduire(CGImageSourceCreateWithData(d as CFData, nil)); if let i { Images.ecrire(i, f, type: "public.jpeg") }; return i }).value else { return nil }
            return garder(i, s)
        }
        cours[s] = t; let i = await t.value; cours[s] = nil; return i
    }
    private func garder(_ i: CGImage, _ k: String) -> NSImage { let n = NSImage(cgImage: i, size: NSSize(width: i.width, height: i.height)); cache.setObject(n, forKey: k as NSString, cost: i.width * i.height * 4); return n }
    nonisolated static func reduire(_ s: CGImageSource?) -> CGImage? {
        guard let s, let p = CGImageSourceCopyPropertiesAtIndex(s, 0, nil) as? [CFString: Any], let l = p[kCGImagePropertyPixelWidth] as? Int, let h = p[kCGImagePropertyPixelHeight] as? Int, l > 0, h > 0, l * h < 60_000_000 else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(s, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 640, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceShouldCacheImmediately: true] as [CFString: Any] as CFDictionary)
    }
    @discardableResult nonisolated static func ecrire(_ i: CGImage, _ u: URL, type: String = "public.png") -> Bool {
        guard let d = CGImageDestinationCreateWithURL(u as CFURL, type as CFString, 1, nil) else { return false }
        CGImageDestinationAddImage(d, i, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary); return CGImageDestinationFinalize(d)
    }
    /// Garde les 3 000 vignettes les plus récentes.
    func elaguer() {
        let d = dossier; Task.detached(priority: .background) {
            let l = ((try? FileManager.default.contentsOfDirectory(at: d, includingPropertiesForKeys: [.contentAccessDateKey])) ?? []); guard l.count > 3_000 else { return }
            let t = l.map { ($0, (try? $0.resourceValues(forKeys: [.contentAccessDateKey]).contentAccessDate) ?? .distantPast) }.sorted { $0.1 < $1.1 }
            for (u, _) in t.prefix(l.count - 2_500) { try? FileManager.default.removeItem(at: u) }
        }
    }
}
