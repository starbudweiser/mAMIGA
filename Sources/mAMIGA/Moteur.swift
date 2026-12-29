import AppKit
import Coeur
import Darwin
import Partage

/// Une partie en cours : un processus moteur et la mémoire partagée avec lui.
/// Si l'émulation plante, seule la partie s'arrête ; l'appli reste debout.
final class Session: @unchecked Sendable {
    let partage: UnsafeMutablePointer<Partage>
    private let fichier: URL
    private let processus = Process()
    private let journal: URL
    private let fini = DispatchSemaphore(value: 0)
    private(set) var arretDemande = false
    var surFin: (@Sendable (Bool) -> Void)?

    init(plan: Plan, moteur: URL, dossiers: Dossiers, fond: Bool = false) throws {
        fichier = dossiers.moteur.appendingPathComponent("partage-" + UUID().uuidString)
        journal = dossiers.moteur.appendingPathComponent("journal.txt")
        let taille = partage_taille()
        let fd = open(fichier.path, O_RDWR | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
        guard fd >= 0 else { throw ErreurAmiga("err.moteur") }
        defer { close(fd) }
        guard ftruncate(fd, off_t(taille)) == 0, let m = mmap(nil, taille, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0), m != MAP_FAILED else { unlink(fichier.path); throw ErreurAmiga("err.moteur") }
        partage = m.bindMemory(to: Partage.self, capacity: 1)
        partage_preparer(partage)
        processus.executableURL = moteur
        processus.arguments = [fichier.path, plan.roms.path, plan.sauvegardes.path] + plan.options + ["--"] + plan.arguments
        processus.environment = ["HOME": NSHomeDirectory(), "TMPDIR": NSTemporaryDirectory(), "PATH": "/usr/bin:/bin"]
        if let b = ProcessInfo.processInfo.environment["MAMIGA_BAVARD"] { processus.environment?["MAMIGA_BAVARD"] = b }
        processus.currentDirectoryURL = plan.sauvegardes
        FileManager.default.createFile(atPath: journal.path, contents: nil)
        let h = try? FileHandle(forWritingTo: journal)
        processus.standardOutput = h ?? FileHandle.nullDevice; processus.standardError = h ?? FileHandle.nullDevice; processus.standardInput = FileHandle.nullDevice
        processus.qualityOfService = fond ? .utility : .userInteractive
        processus.terminationHandler = { [weak self] p in
            guard let self else { return }
            if !self.arretDemande { NSLog("mAMIGA : moteur terminé, %@ %d", p.terminationReason == .uncaughtSignal ? "signal" : "code", p.terminationStatus) }
            self.fini.signal(); self.surFin?(self.arretDemande || p.terminationStatus == 0)
        }
        do { try processus.run() } catch { munmap(partage, taille); unlink(fichier.path); throw ErreurAmiga("err.moteur", error.localizedDescription) }
        unlinkQuandOuvert()
    }
    /// Le fichier disparaît dès que le moteur l'a ouvert : rien ne traîne après un plantage.
    private func unlinkQuandOuvert() {
        DispatchQueue.global().async { [self] in
            for _ in 0..<500 where processus.isRunning && partage_etat(partage) == 0 { usleep(10_000) }
            unlink(fichier.path)
        }
    }
    deinit { if processus.isRunning { processus.terminate() }; munmap(partage, partage_taille()); unlink(fichier.path) }

    var enMarche: Bool { processus.isRunning }
    func pause(_ v: Bool) { partage_poser_pause(partage, v ? 1 : 0) }
    func vitesse(_ v: Int) { partage_poser_vitesse(partage, UInt32(v)) }
    /// Envoie un ordre et attend sa réponse, hors du fil principal.
    func ordre(_ type: Int, _ valeur: Int = 0, _ chemin: String = "") async -> Bool {
        guard enMarche else { return false }
        let n = partage_ordre(partage, UInt32(type), Int32(valeur), chemin)
        for _ in 0..<400 { if partage_ordre_fait(partage) == n { return partage_ordre_ok(partage) == 1 }; if !enMarche { return false }; try? await Task.sleep(for: .milliseconds(10)) }
        return false
    }
    func arreter() async {
        arretDemande = true; partage_poser_quitter(partage, 1)
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            DispatchQueue.global().async { [self] in
                if processus.isRunning, fini.wait(timeout: .now() + 3) == .timedOut { kill(processus.processIdentifier, SIGKILL) }
                c.resume()
            }
        }
    }
    func tuer() { kill(processus.processIdentifier, SIGKILL) }
    /// Image affichée en ce moment, pour la vignette et les captures.
    func image() -> CGImage? {
        let n = partage_image_prete(partage), l = Int(partage_largeur(partage, n)), h = Int(partage_hauteur(partage, n))
        guard n > 0, l > 0, h > 0, let p = partage_image(partage, n) else { return nil }
        let d = Data(bytes: p, count: l * h * 4)
        guard let f = CGDataProvider(data: d as CFData), let s = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: l, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: l * 4, space: s,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), provider: f, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
    /// L'écran réduit à une petite grille, sans copier l'image entière.
    func regard() -> Regard? {
        let n = partage_image_prete(partage), l = Int(partage_largeur(partage, n)), h = Int(partage_hauteur(partage, n))
        guard n > 0, l > 0, h > 0, let p = partage_image(partage, n) else { return nil }
        let q = UnsafeRawPointer(p); return Regard(largeur: l, hauteur: h) { x, y in q.loadUnaligned(fromByteOffset: (y * l + x) * 4, as: UInt32.self) }
    }
    /// Écran presque uni, mais où quelque chose est écrit : quelques mots sur fond noir échappent au relevé grossier.
    func trace() -> Bool {
        let n = partage_image_prete(partage), l = Int(partage_largeur(partage, n)), h = Int(partage_hauteur(partage, n))
        guard n > 0, l > 0, h > 0, let p = partage_image(partage, n) else { return false }
        let q = UnsafeRawPointer(p); func c(_ k: Int) -> UInt32 { q.loadUnaligned(fromByteOffset: k * 4, as: UInt32.self) & 0xf0f0f0 }
        let fond = c(l * (h / 2) + 2); var autres = 0
        for k in stride(from: 0, to: l * h, by: 3) where c(k) != fond { autres += 1; if autres > 120 { return true } }
        return false
    }
    func sonore() -> Bool { guard let q = partage_son(partage) else { return false }; for k in stride(from: 0, to: 65_536, by: 7) where abs(Int(q[k])) > 300 { return true }; return false }
    /// Vrai quand l'image est assez variée pour servir de vignette.
    static func parlante(_ i: CGImage) -> Bool { couleurs(i) > 6 }
    /// Intérêt d'une image comme vignette : ses couleurs, pondérées par la part de l'écran qui n'est pas du fond.
    static func richesse(_ i: CGImage) -> Int {
        guard let d = i.dataProvider?.data, let p = CFDataGetBytePtr(d) else { return 0 }
        var n: [UInt32: Int] = [:], t = 0; p.withMemoryRebound(to: UInt32.self, capacity: i.width * i.height) { q in for k in stride(from: 0, to: i.width * i.height, by: 97) { n[q[k] & 0xf0f0f0, default: 0] += 1; t += 1 } }
        return n.count < 3 ? 0 : min(48, n.count) * (t - (n.values.max() ?? 0)) * 100 / max(1, t)
    }
    static func couleurs(_ i: CGImage) -> Int {
        guard let d = i.dataProvider?.data, let p = CFDataGetBytePtr(d) else { return 0 }
        var vus = Set<UInt32>(); let n = i.width * i.height
        p.withMemoryRebound(to: UInt32.self, capacity: n) { q in for k in stride(from: 0, to: n, by: 97) { vus.insert(q[k] & 0xf0f0f0) } }
        return vus.count
    }
}
