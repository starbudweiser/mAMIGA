import AppKit
import Coeur
import SwiftUI

/// Fenêtre principale : bandeau de 52 px, taille de l'interface, thème, centrage au lancement.
@MainActor enum Fenetre {
    static var principale: NSWindow?; static var appli: Appli!
    static let base = NSSize(width: 1280, height: 800), minimum = NSSize(width: 1040, height: 680)
    static var tailles: [Double] { let z = (principale?.screen ?? NSScreen.main)?.visibleFrame.size ?? base; return InterfaceZoom.available(in: z, base: minimum) }
    static func appliquerTheme(_ t: String) { NSApp.appearance = t == "auto" ? nil : NSAppearance(named: t == "clair" ? .aqua : .darkAqua) }
    static func contenu() -> NSViewController { let h = NSHostingController(rootView: ZoomedContent(zoom: WindowChrome.scale) { Racine().environment(appli) }); h.sizingOptions = []; return h }
    static func relancerVues() { guard let w = principale else { return }; let f = w.frame; w.contentViewController = contenu(); w.setFrame(f, display: true); WindowChrome.placeButtons(w); Menus.poser() }
    static func zoomer(_ v: Double) { guard let w = principale else { return }; appli.reglages.taille = v; InterfaceZoom.resize(w, to: v, base: minimum); relancerVues() }
    static func ouvrir(devant: Bool) {
        let e = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main, z = e?.visibleFrame ?? NSRect(origin: .zero, size: base)
        let k = InterfaceZoom.fitting(appli.reglages.taille, in: z.size, base: minimum); WindowChrome.scale = k
        var t = NSSize(width: base.width * k, height: base.height * k); if let s = UserDefaults.standard.string(forKey: "fenetre").map(NSSizeFromString), s.width >= minimum.width * k, s.height >= minimum.height * k { t = s }
        t.width = min(t.width, z.width); t.height = min(t.height, z.height)
        let w = ZoomableWindow(contentRect: NSRect(origin: .zero, size: t), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        w.title = "mAMIGA"; w.isReleasedWhenClosed = false; w.backgroundColor = C.ns(0x131316, 0xece3d0); w.contentViewController = contenu(); w.contentMinSize = NSSize(width: minimum.width * k, height: minimum.height * k); w.setContentSize(t); w.collectionBehavior = [.fullScreenPrimary]; w.tabbingMode = .disallowed
        WindowChrome.apply(w); w.setFrameOrigin(NSPoint(x: (z.midX - t.width / 2).rounded(), y: (z.midY - t.height / 2).rounded())); w.delegate = Delegue.commun; principale = w
        if devant { NSApp.activate(); w.makeKeyAndOrderFront(nil) } else { w.orderBack(nil) }
        DispatchQueue.main.async { WindowChrome.placeButtons(w) }
    }
}
@MainActor final class Delegue: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuItemValidation {
    static let commun = Delegue(); private var clavier: Any?
    func applicationDidFinishLaunching(_ n: Notification) {
        Socle.brand("mAMIGA", color: C.marque); if let u = Bundle.main.url(forResource: "AtkinsonHyperlegibleNext", withExtension: "ttf") { CTFontManagerRegisterFontsForURL(u as CFURL, .process, nil) }
        Fenetre.appli = Appli(); Fenetre.appliquerTheme(Fenetre.appli.reglages.theme); Menus.poser()
        Fenetre.ouvrir(devant: !CommandLine.arguments.contains("--silent")); Fenetre.appli.demarrer(); Fenetre.appli.images.elaguer()
        clavier = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in guard Fenetre.appli.partie == nil, let p = InterfaceZoom.shortcut(e) else { return e }; Fenetre.zoomer(InterfaceZoom.next(from: Fenetre.appli.reglages.taille, step: p, in: Fenetre.tailles)); return nil }
        let u = UpdateEngine.shared; u.autoCheck = { true }; u.autoInstall = { Fenetre.appli.reglages.majAuto && Fenetre.appli.partie == nil && Fenetre.appli.travaux.isEmpty }; u.configure(repo: "mAMIGA", lang: { Langue.code }); if Bundle.main.bundleIdentifier == "fr.stephan.mamiga" { u.start() }
        Essai.demarrer()
    }
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows v: Bool) -> Bool { if !v { Fenetre.principale?.makeKeyAndOrderFront(nil) }; return true }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }
    func applicationSupportsSecureRestorableState(_ a: NSApplication) -> Bool { true }
    func application(_ a: NSApplication, open l: [URL]) { Fenetre.appli?.ajouter(l.filter(\.isFileURL)) }
    func applicationShouldTerminate(_ s: NSApplication) -> NSApplication.TerminateReply { guard let p = Fenetre.appli?.partie, let x = p.session else { return .terminateNow }; Fenetre.appli.entrees.debrancher(); Task { await x.arreter(); s.reply(toApplicationShouldTerminate: true) }; return .terminateLater }
    func windowDidResize(_ n: Notification) { if let w = n.object as? NSWindow { WindowChrome.placeButtons(w); if !w.styleMask.contains(.fullScreen) { UserDefaults.standard.set(NSStringFromSize(w.contentLayoutRect.union(w.contentView?.frame ?? .zero).size), forKey: "fenetre") } } }
    func windowDidBecomeKey(_ n: Notification) { if let w = n.object as? NSWindow { WindowChrome.placeButtons(w) } }
    func windowDidResignKey(_ n: Notification) { if let w = n.object as? NSWindow { WindowChrome.placeButtons(w) }; Fenetre.appli?.entrees.liberer(); Fenetre.appli?.entrees.relacher() }
    func windowDidExitFullScreen(_ n: Notification) { if let w = n.object as? NSWindow { WindowChrome.placeButtons(w) } }
    @objc func apropos() { APropos.montrer() }
    @objc func reglages() { Fenetre.appli.feuille = .reglages("general") }
    @objc func ajouter() { Fenetre.appli.feuille = .ajouter }
    @objc func analyser() { Fenetre.appli.analyser(demande: true) }
    @objc func montrerDossier() { NSWorkspace.shared.open(Fenetre.appli.reglages.dossier) }
    @objc func biblio() { aller(.biblio) }; @objc func cata() { aller(.cata) }; @objc func mach() { aller(.mach) }; @objc func astuces() { aller(.astuces) }; @objc func guide() { let a = Fenetre.appli!; a.web = nil; a.feuille = nil; a.etape = .presentation; a.accueil = true }; @objc func aide() { if let p = Fenetre.appli.partie { p.aide.toggle() } else { astuces() } }
    private func aller(_ v: Vue) { let a = Fenetre.appli!; a.accueil = false; a.web = nil; a.vue = v }
    @objc func pause() { Fenetre.appli.partie?.basculerPause() }; @objc func sauver() { Fenetre.appli.partie?.sauvegarder() }; @objc func reculer() { Fenetre.appli.partie?.rembobiner() }; @objc func capturer() { Fenetre.appli.partie?.capturer() }; @objc func quitterPartie() { Fenetre.appli.partie?.quitter() }
    @objc func agrandir() { zoom(1) }; @objc func reduire() { zoom(-1) }; @objc func reelle() { zoom(0) }
    private func zoom(_ p: Int) { Fenetre.zoomer(InterfaceZoom.next(from: Fenetre.appli.reglages.taille, step: p, in: Fenetre.tailles)) }
    @objc func majs() { UpdateEngine.shared.checkNow() }
    func validateMenuItem(_ i: NSMenuItem) -> Bool { let p = Fenetre.appli?.partie; switch i.action { case #selector(sauver), #selector(reculer): return p?.session != nil && p?.etats == true; case #selector(pause), #selector(capturer), #selector(quitterPartie): return p?.session != nil; case #selector(biblio), #selector(cata), #selector(mach), #selector(astuces), #selector(guide), #selector(ajouter), #selector(reglages): return p == nil; default: return true } }
}
@MainActor enum Menus {
    static func poser() {
        let b = NSMenu(), d = Delegue.commun
        func menu(_ t: String, _ l: [NSMenuItem]) -> NSMenu { let m = NSMenu(title: t); l.forEach(m.addItem); let i = NSMenuItem(); i.submenu = m; b.addItem(i); return m }
        func e(_ c: String, _ s: Selector?, _ k: String = "", _ mod: NSEvent.ModifierFlags = .command, cible: AnyObject? = nil) -> NSMenuItem { let i = NSMenuItem(title: L(c), action: s, keyEquivalent: k); i.keyEquivalentModifierMask = mod; i.target = cible; return i }
        _ = menu("mAMIGA", [e("menu.apropos", #selector(Delegue.apropos), cible: d), e("menu.maj", #selector(Delegue.majs), cible: d), .separator(), e("menu.reglages", #selector(Delegue.reglages), ",", cible: d), .separator(), e("menu.masquer", #selector(NSApplication.hide(_:)), "h"), e("menu.autres", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]), .separator(), e("menu.quitter", #selector(NSApplication.terminate(_:)), "q")])
        _ = menu(L("menu.fichier"), [e("ajouter", #selector(Delegue.ajouter), "o", cible: d), e("menu.dossier", #selector(Delegue.montrerDossier), cible: d), e("menu.analyser", #selector(Delegue.analyser), "r", cible: d), .separator(), e("fermer", #selector(NSWindow.performClose(_:)), "w")])
        _ = menu(L("menu.edition"), [e("menu.couper", #selector(NSText.cut(_:)), "x"), e("menu.copier", #selector(NSText.copy(_:)), "c"), e("menu.coller", #selector(NSText.paste(_:)), "v"), e("menu.tout", #selector(NSText.selectAll(_:)), "a")])
        let p = menu(L("menu.presentation"), [e("vue.biblio", #selector(Delegue.biblio), "1", cible: d), e("vue.cata", #selector(Delegue.cata), "2", cible: d), e("vue.astuces", #selector(Delegue.astuces), "3", cible: d), e("vue.mach", #selector(Delegue.mach), "4", cible: d), .separator()])
        InterfaceZoom.addMenuItems(to: p, titles: (L("menu.agrandir"), L("menu.reduire"), L("menu.reelle")), target: d, actions: (#selector(Delegue.agrandir), #selector(Delegue.reduire), #selector(Delegue.reelle))); p.addItem(.separator()); p.addItem(e("plein.ecran", #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control]))
        _ = menu(L("menu.partie"), [e("menu.pause", #selector(Delegue.pause), "p", cible: d), e("sauvegarder", #selector(Delegue.sauver), "s", cible: d), e("rembobiner", #selector(Delegue.reculer), "z", cible: d), e("capturer", #selector(Delegue.capturer), "k", cible: d), e("menu.aide", #selector(Delegue.aide), "j", cible: d), .separator(), e("menu.finpartie", #selector(Delegue.quitterPartie), ".", cible: d)])
        NSApp.windowsMenu = menu(L("menu.fenetre"), [e("menu.reduire.fenetre", #selector(NSWindow.performMiniaturize(_:)), "m"), e("menu.zoom", #selector(NSWindow.performZoom(_:)))]); NSApp.helpMenu = menu(L("menu.assistance"), [e("menu.guide", #selector(Delegue.guide), "?", cible: d)]); NSApp.mainMenu = b
    }
}
/// « À propos », selon le modèle de Socle.
@MainActor enum APropos {
    private static var f: NSWindow?
    static func montrer() {
        f?.close(); let i = Bundle.main.infoDictionary ?? [:]
        let v = VStack(spacing: 0) { C.haut.frame(height: 30).overlay(alignment: .bottom) { Rectangle().fill(C.filet).frame(height: 1) }
            VStack(spacing: 12) { Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 84, height: 84); Text(Socle.branded("mAMIGA")).font(.system(size: 17, weight: .bold)).foregroundStyle(C.titre).padding(.bottom, -6); Text(L("version", "\(i["CFBundleShortVersionString"] ?? "?") (\(i["CFBundleVersion"] ?? "?"))")).font(.system(size: 12)).foregroundStyle(C.second).padding(.bottom, 6)
                Text(L("apropos.d")); Text("Starbudweiser & Claude (Anthropic)").bold().foregroundStyle(C.titre); Text(L("apropos.licence")); Text(L("apropos.credits")).foregroundStyle(C.second); Button { NSWorkspace.shared.open(URL(string: "https://github.com/sponsors/starbudweiser")!) } label: { Text("♥ " + L("about.support")).underline().fontWeight(.medium) }.buttonStyle(.plain) }.font(.system(size: 12)).foregroundStyle(C.texte).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(width: 300).padding(28) }.frame(width: 356).background(C.fond).ignoresSafeArea()
        let h = NSHostingController(rootView: v); h.sizingOptions = .preferredContentSize; let w = NSWindow(contentViewController: h); w.styleMask = [.titled, .closable, .fullSizeContentView]; w.title = L("menu.apropos"); w.titleVisibility = .hidden; w.titlebarAppearsTransparent = true; w.isReleasedWhenClosed = false; w.standardWindowButton(.miniaturizeButton)?.isHidden = true; w.standardWindowButton(.zoomButton)?.isHidden = true; w.backgroundColor = C.ns(0x131316, 0xece3d0); w.setContentSize(h.view.fittingSize)
        if let p = Fenetre.principale?.frame { w.setFrameOrigin(NSPoint(x: p.midX - w.frame.width / 2, y: p.midY - w.frame.height / 2)) }; f = w; w.makeKeyAndOrderFront(nil)
    }
}
MainActor.assumeIsolated {
let application = NSApplication.shared
application.setActivationPolicy(.regular); application.delegate = Delegue.commun; application.run()
}
