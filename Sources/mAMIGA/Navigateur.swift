import Coeur
import SwiftUI
import WebKit

/// Navigateur glissant : il occupe toute la largeur, retient les téléchargements, les reconnaît et les range.
@MainActor @Observable final class Navigateur: NSObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    struct Prise: Equatable { var nom: String, part: Double, etape: String, titre: Titre? = nil, echec: String? = nil, finie = false }
    @ObservationIgnored unowned let appli: Appli
    @ObservationIgnored let vue: WKWebView
    var adresse = ""
    var titrePage = ""
    var charge = false
    var avance = 0.0
    var retour = false
    var suivant = false
    var erreur: String?
    var prise: Prise?
    @ObservationIgnored private var fichiers: [ObjectIdentifier: (URL, String)] = [:]
    @ObservationIgnored private var observations: [NSKeyValueObservation] = []
    @ObservationIgnored private var courant: WKDownload?
    static let sites: [(String, String)] = [("Aminet", "https://aminet.net/"), ("WHDLoad", "https://www.whdload.de/"), ("Demozoo", "https://demozoo.org/productions/?platform=5"), ("OS4Depot", "https://os4depot.net/"), ("scene.org", "https://files.scene.org/browse/demos/"), ("itch.io", "https://itch.io/games/tag-amiga"), ("AROS", "https://aros.sourceforge.io/"), ("Cloanto", "https://www.amigaforever.com/"), ("Hyperion", "https://www.hyperion-entertainment.com/")]
    static let extensions: Set<String> = ["lha", "lzh", "lzx", "zip", "7z", "rar", "adf", "adz", "dms", "ipf", "hdf", "hdz", "iso", "cue", "chd", "rom", "gz", "mod", "msi", "exe", "bin", "rp9"]

    init(_ a: Appli, _ u: URL) {
        appli = a; let c = WKWebViewConfiguration(); c.mediaTypesRequiringUserActionForPlayback = .all; c.preferences.isElementFullscreenEnabled = false
        vue = WKWebView(frame: .zero, configuration: c); super.init()
        vue.navigationDelegate = self; vue.uiDelegate = self; vue.allowsBackForwardNavigationGestures = true
        observations = [vue.observe(\.url) { [weak self] v, _ in MainActor.assumeIsolated { self?.adresse = v.url?.absoluteString ?? "" } }, vue.observe(\.isLoading) { [weak self] v, _ in MainActor.assumeIsolated { self?.charge = v.isLoading } },
            vue.observe(\.estimatedProgress) { [weak self] v, _ in MainActor.assumeIsolated { self?.avance = v.estimatedProgress } }, vue.observe(\.canGoBack) { [weak self] v, _ in MainActor.assumeIsolated { self?.retour = v.canGoBack } },
            vue.observe(\.canGoForward) { [weak self] v, _ in MainActor.assumeIsolated { self?.suivant = v.canGoForward } }, vue.observe(\.title) { [weak self] v, _ in MainActor.assumeIsolated { self?.titrePage = v.title ?? "" } }]
        aller(u)
    }
    func aller(_ u: URL) { erreur = nil; adresse = u.absoluteString; vue.load(URLRequest(url: u)) }
    /// Adresse tapée : une adresse s'ouvre, le reste se cherche sur Aminet.
    func aller(_ s: String) {
        let t = s.trimmingCharacters(in: .whitespaces); guard !t.isEmpty else { return }
        if !t.contains(" "), t.contains("."), let u = URL(string: t.contains("://") ? t.replacingOccurrences(of: "http://", with: "https://") : "https://" + t), u.scheme == "https", u.host != nil { aller(u) }
        else { var c = URLComponents(string: "https://aminet.net/search")!; c.queryItems = [URLQueryItem(name: "query", value: t)]; aller(c.url!) }
    }
    func site(_ s: String) -> Bool { guard let h = URL(string: s)?.host, let a = URL(string: adresse)?.host else { return false }; return a == h }
    func fermer() { courant?.cancel(); vue.stopLoading(); appli.web = nil }
    func annuler() { courant?.cancel(); prise = nil }

    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler d: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let u = a.request.url, let s = u.scheme?.lowercased() else { return d(.cancel) }
        if s == "about" || s == "blob" || s == "data" { return d(a.targetFrame?.isMainFrame == true && s == "data" ? .cancel : a.shouldPerformDownload ? .download : .allow) }
        guard s == "https" || s == "http" else { return d(.cancel) }          // jamais d'appli externe, ni de fichier local
        if a.shouldPerformDownload || (a.navigationType == .linkActivated && Self.extensions.contains(u.pathExtension.lowercased())) { return d(.download) }
        d(.allow)
    }
    func webView(_ w: WKWebView, decidePolicyFor r: WKNavigationResponse, decisionHandler d: @escaping (WKNavigationResponsePolicy) -> Void) {
        let j = ((r.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition") ?? "").lowercased().hasPrefix("attachment")
        d(!r.canShowMIMEType || j || r.isForMainFrame && Self.extensions.contains(r.response.url?.pathExtension.lowercased() ?? "") && r.response.mimeType?.hasPrefix("text/html") != true ? .download : .allow)
    }
    func webView(_ w: WKWebView, navigationAction a: WKNavigationAction, didBecome t: WKDownload) { t.delegate = self }
    func webView(_ w: WKWebView, navigationResponse r: WKNavigationResponse, didBecome t: WKDownload) { t.delegate = self }
    /// Paiement ou connexion dans une nouvelle fenêtre : elle s'ouvre ici.
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? { if a.targetFrame == nil { w.load(a.request) }; return nil }
    func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) { let c = (e as NSError).code; if c != NSURLErrorCancelled && c != 102 { erreur = e.localizedDescription } }
    func webView(_ w: WKWebView, didStartProvisionalNavigation n: WKNavigation!) { erreur = nil }
    func webViewWebContentProcessDidTerminate(_ w: WKWebView) { w.reload() }
    func webView(_ w: WKWebView, runJavaScriptAlertPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo, completionHandler c: @escaping () -> Void) { appli.dire(String(m.prefix(200))); c() }

    func download(_ t: WKDownload, decideDestinationUsing r: URLResponse, suggestedFilename n: String, completionHandler c: @escaping (URL?) -> Void) {
        let u = appli.dossiers.temporaire.appendingPathComponent(UUID().uuidString + ".part"); fichiers[ObjectIdentifier(t)] = (u, n.nomSur); courant = t
        prise = Prise(nom: n.nomSur, part: 0, etape: "etape.telecharger")
        observations.append(t.progress.observe(\.fractionCompleted) { [weak self] p, _ in let f = p.totalUnitCount > 0 ? p.fractionCompleted : -1; Task { @MainActor in if self?.prise?.etape == "etape.telecharger" { self?.prise?.part = f } } })
        c(u)
    }
    func download(_ t: WKDownload, didFailWithError e: Error, resumeData: Data?) {
        if let (u, _) = fichiers.removeValue(forKey: ObjectIdentifier(t)) { try? FileManager.default.removeItem(at: u) }; courant = nil
        if (e as NSError).code == NSURLErrorCancelled { prise = nil } else { prise?.echec = e.localizedDescription }
    }
    func downloadDidFinish(_ t: WKDownload) {
        guard let (u, n) = fichiers.removeValue(forKey: ObjectIdentifier(t)) else { return }; courant = nil; if observations.count > 7 { observations.removeLast() }
        prise?.etape = "etape.ranger"; prise?.part = -1
        Task {
            defer { try? FileManager.default.removeItem(at: u) }
            do {
                try appli.creerDossier()
                if ["msi", "exe"].contains((n as NSString).pathExtension.lowercased()) { let k = try await appli.extraireRom(u); guard k > 0 else { throw ErreurAmiga("err.sansrom") }; prise?.nom = L("roms.trouvees", k); prise?.finie = true; return }
                // La fiche du catalogue, si ce fichier en a une, donne le titre et le genre.
                let adr = t.originalRequest?.url?.absoluteString ?? "", id = adr.contains("aminet.net/") ? "aminet:" + (adr.components(separatedBy: "aminet.net/").last?.removingPercentEncoding ?? "") : ""
                prise?.titre = try await appli.recevoir(u, nom: n, fiche: appli.catalogue?.fiche(id)); prise?.finie = true
            } catch { prise?.echec = error.localizedDescription }
        }
    }
}
struct PageWeb: NSViewRepresentable { let vue: WKWebView; func makeNSView(context: Context) -> WKWebView { vue }; func updateNSView(_ v: WKWebView, context: Context) {} }

extension Appli {
    /// Installeur Windows d'Amiga Forever : on y cherche les ROM, sans rien exécuter.
    func extraireRom(_ u: URL) async throws -> Int {
        let d = dossiers, connues = (try? JSONDecoder().decode([RomConnue].self, from: Data(contentsOf: ressources.appendingPathComponent("roms.json")))) ?? [], racine = reglages.dossier
        let n = try await Task.detached { () -> Int in
            let t = try d.neuf(); defer { try? FileManager.default.removeItem(at: t) }
            let x = t.appendingPathComponent("x"); try Archives.cabinets(u, vers: x)
            let b = try Analyseur(racine: x, dossiers: Dossiers(donnees: t.appendingPathComponent("d")), roms: connues).analyser(); var n = 0
            for r in b.roms where r.type != "INCONNUE" && !r.chemin.contains("!") { _ = try Rangement.ranger(x.appendingPathComponent(Chemin.fichier(r.chemin)), nom: r.nom.replacingOccurrences(of: "/", with: "-") + ".rom", genre: .rom, racine: racine); n += 1 }
            if n > 0, let k = FileManager.default.enumerator(at: x, includingPropertiesForKeys: nil)?.compactMap({ $0 as? URL }).first(where: { $0.lastPathComponent.lowercased() == "rom.key" }) { _ = try Rangement.ranger(k, nom: "rom.key", genre: .rom, racine: racine) }
            return n
        }.value
        analyser(); return n
    }
}
