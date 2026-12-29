import Foundation

/// Téléchargements : HTTPS seulement, nom provisoire, contrôle, puis renommage. Rien d'incomplet n'apparaît dans le dossier.
public final class Reseau: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    public static let agent = "mAMIGA/1.0 (Macintosh)"
    private struct Suivi { var progres: @Sendable (Double, Int64) -> Void; var fin: CheckedContinuation<(URL, URLResponse), Error>; var garde: URL }
    private var suivis: [Int: Suivi] = [:]
    private let verrou = NSLock()
    private let maxOctets: Int64
    /// Créée une seule fois dans init : une création paresseuse, appelée par deux téléchargements simultanés,
    /// donnerait deux sessions aux numéros de tâche identiques et mélangerait les fichiers.
    private var session: URLSession!
    private static func ouvrir(_ d: URLSessionDelegate) -> URLSession {
        let c = URLSessionConfiguration.ephemeral
        c.httpAdditionalHeaders = ["User-Agent": agent]; c.timeoutIntervalForRequest = 40; c.timeoutIntervalForResource = 3600
        c.httpMaximumConnectionsPerHost = 3; c.waitsForConnectivity = false; c.httpCookieAcceptPolicy = .never
        return URLSession(configuration: c, delegate: d, delegateQueue: nil)
    }
    public init(maxOctets: Int64 = 8 << 30) { self.maxOctets = maxOctets; super.init(); session = Self.ouvrir(self) }

    public func lire(_ u: URL, max: Int = 64 << 20) async throws -> Data {
        guard u.scheme == "https" else { throw ErreurAmiga("err.reseau", "HTTPS") }
        let (d, r) = try await session.data(from: u)
        guard let h = r as? HTTPURLResponse, h.statusCode == 200, d.count <= max else { throw ErreurAmiga("err.reseau", "\((r as? HTTPURLResponse)?.statusCode ?? 0)") }
        return d
    }
    /// Interroge le premier serveur ; s'il traîne plus de 6 s, le suivant part aussi et le premier arrivé l'emporte.
    public func lireAuPlusVite(_ l: [URL]) async throws -> Data {
        try await withThrowingTaskGroup(of: Data?.self) { g in
            for (i, u) in l.enumerated() { g.addTask { try await Task.sleep(for: .seconds(6 * i)); return try? await self.lire(u) } }
            while let d = try await g.next() { if let d { g.cancelAll(); return d } }
            throw ErreurAmiga("err.reseau", l.first?.host ?? "")
        }
    }
    /// Télécharge dans un fichier provisoire et rend (fichier, nom proposé par le serveur).
    public func fichier(_ u: URL, dans d: URL, progres: @escaping @Sendable (Double, Int64) -> Void) async throws -> (URL, String) {
        guard u.scheme == "https" else { throw ErreurAmiga("err.reseau", "HTTPS") }
        let garde = d.appendingPathComponent(UUID().uuidString + ".part"), t = session.downloadTask(with: u)
        let (f, r) = try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { c in
                verrou.withLock { suivis[t.taskIdentifier] = Suivi(progres: progres, fin: c, garde: garde) }
                if Task.isCancelled { t.cancel() }
                t.resume()
            }
        } onCancel: { t.cancel() }
        return (f, (r.suggestedFilename ?? u.lastPathComponent).nomSur)
    }
    public func urlSession(_ s: URLSession, downloadTask t: URLSessionDownloadTask, didWriteData n: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        if totalBytesWritten > maxOctets { t.cancel(); return }
        let f = verrou.withLock { suivis[t.taskIdentifier]?.progres }
        f?(totalBytesExpectedToWrite > 0 ? Double(totalBytesWritten) / Double(totalBytesExpectedToWrite) : -1, totalBytesWritten)
    }
    public func urlSession(_ s: URLSession, downloadTask t: URLSessionDownloadTask, didFinishDownloadingTo u: URL) {
        guard let x = verrou.withLock({ suivis.removeValue(forKey: t.taskIdentifier) }) else { return }
        guard let r = t.response as? HTTPURLResponse, r.statusCode == 200 else { x.fin.resume(throwing: ErreurAmiga("err.reseau", "\((t.response as? HTTPURLResponse)?.statusCode ?? 0)")); return }
        do { try FileManager.default.moveItem(at: u, to: x.garde); x.fin.resume(returning: (x.garde, r)) } catch { x.fin.resume(throwing: error) }
    }
    public func urlSession(_ s: URLSession, task t: URLSessionTask, didCompleteWithError e: Error?) {
        guard let x = verrou.withLock({ suivis.removeValue(forKey: t.taskIdentifier) }) else { return }
        if let e, (e as NSError).code == NSURLErrorCancelled { x.fin.resume(throwing: CancellationError()) }
        else { x.fin.resume(throwing: ErreurAmiga("err.reseau", e?.localizedDescription ?? "")) }
    }
    /// Une redirection ne peut pas quitter le HTTPS.
    public func urlSession(_ s: URLSession, task: URLSessionTask, willPerformHTTPRedirection r: HTTPURLResponse, newRequest q: URLRequest, completionHandler c: @escaping (URLRequest?) -> Void) {
        guard var k = q.url.flatMap({ URLComponents(url: $0, resolvingAgainstBaseURL: false) }) else { return c(nil) }
        if k.scheme == "http" { k.scheme = "https"; k.port = nil }
        var n = q; n.url = k.url; c(k.scheme == "https" ? n : nil)
    }
}

/// Rangement dans le dossier Amiga.
public enum Rangement {
    /// Déplace un fichier fini dans `racine/<genre>/`, sans jamais écraser : un contenu identique est réutilisé, sinon on numérote.
    public static func ranger(_ f: URL, nom: String, genre: Genre, racine: URL, parType: Bool = true) throws -> URL {
        let fm = FileManager.default
        guard (try? racine.checkResourceIsReachable()) == true else { throw ErreurAmiga("err.dossier.absent") }
        let d = parType ? sousDossier(genre, racine) : racine
        try fm.createDirectory(at: d, withIntermediateDirectories: true)
        let n = nom.nomSur, base = (n as NSString).deletingPathExtension, ext = (n as NSString).pathExtension
        var but = d.appendingPathComponent(n), i = 2
        while fm.fileExists(atPath: but.path) {
            if fm.contentsEqual(atPath: f.path, andPath: but.path) { try? fm.removeItem(at: f); return but }
            but = d.appendingPathComponent("\(base) \(i)" + (ext.isEmpty ? "" : "." + ext)); i += 1
        }
        let provisoire = d.appendingPathComponent("." + UUID().uuidString + ".part")
        do { try fm.moveItem(at: f, to: provisoire); try fm.moveItem(at: provisoire, to: but) } catch { try? fm.removeItem(at: provisoire); throw error }
        return but
    }
    /// Réutilise un sous-dossier existant du même genre, même nommé dans une autre langue.
    static func sousDossier(_ g: Genre, _ racine: URL) -> URL {
        let l = (try? FileManager.default.contentsOfDirectory(at: racine, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles)) ?? []
        let dossiers = l.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }.sorted { $0.path < $1.path }
        return dossiers.first { $0.lastPathComponent.precomposedStringWithCanonicalMapping.uppercased() == g.dossier } ?? dossiers.first { Genre.depuis(dossier: $0.lastPathComponent) == g } ?? racine.appendingPathComponent(g.dossier, isDirectory: true)
    }
}
