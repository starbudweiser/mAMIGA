import AppKit
import Coeur
import Partage
import SwiftUI

/// Banc d'essai de l'édition de développement : exécute les ordres d'un fichier et écrit les réponses à côté.
/// Absent des éditions diffusées (le paquet doit finir par « .dev »).
@MainActor enum Essai {
    private static var horloge: Timer?, lu = 0
    // Stress test : nombre d'essais en parallèle, dossier des captures et relevé, un titre par ligne.
    private nonisolated static func reglage(_ n: String) -> String? { Bundle.main.bundleIdentifier?.hasSuffix(".dev") == true ? ProcessInfo.processInfo.environment[n] : nil }
    nonisolated static var fils: Int? { reglage("MAMIGA_FILS").flatMap(Int.init) }
    nonisolated static var planche: URL? { reglage("MAMIGA_PLANCHE").map { URL(fileURLWithPath: $0) } }
    nonisolated static var releve: URL? { reglage("MAMIGA_RELEVE").map { URL(fileURLWithPath: $0) } }
    static func noter(_ l: String, _ u: URL) { if !FileManager.default.fileExists(atPath: u.path) { FileManager.default.createFile(atPath: u.path, contents: nil) }; if let h = try? FileHandle(forWritingTo: u) { h.seekToEndOfFile(); h.write(Data((l + "\n").utf8)); try? h.close() } }
    static func demarrer() {
        guard Bundle.main.bundleIdentifier?.hasSuffix(".dev") == true, let c = ProcessInfo.processInfo.environment["MAMIGA_ESSAI"] else { return }
        let entree = URL(fileURLWithPath: c), sortie = entree.appendingPathExtension("sortie"); FileManager.default.createFile(atPath: sortie.path, contents: nil); var occupe = false
        horloge = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in MainActor.assumeIsolated {
            guard !occupe, let s = try? String(contentsOf: entree, encoding: .utf8) else { return }; let l = s.split(separator: "\n").map(String.init); guard l.count > lu, s.hasSuffix("\n") || l.count > lu + 1 else { return }
            let o = l[lu]; lu += 1; occupe = true; Task { let r = await executer(o.components(separatedBy: "\t")); if let h = try? FileHandle(forWritingTo: sortie) { h.seekToEndOfFile(); h.write(Data((r.replacingOccurrences(of: "\n", with: " ⏎ ") + "\n").utf8)); try? h.close() }; occupe = false } } }
    }
    private static func executer(_ o: [String]) async -> String {
        let a = Fenetre.appli!, x = o.count > 1 ? o[1] : "", y = o.count > 2 ? o[2] : ""
        switch o[0] {
        case "attendre": try? await Task.sleep(for: .milliseconds(Int(x) ?? 100)); return "ok"
        case "dossier": a.reglages.accueilVu = true; a.accueil = false; a.poserDossier(URL(fileURLWithPath: x)); await a.attendreAnalyse(); return "\(a.titres.count) titres, \(a.roms.count) roms, \(a.ecartes.count) écartés"
        case "vue": a.accueil = false; a.web = nil; a.vue = Vue(rawValue: x) ?? .biblio; return "ok"
        case "section": a.section = x == "tout" ? .tout : x == "decouvrir" ? .decouvrir : x == "kickstart" ? .kickstart : x == "favoris" ? .favoris : .genre(Genre(rawValue: x)!); return "ok"
        case "texte": a.texte = x; try? await Task.sleep(for: .milliseconds(200)); return "\(a.vue == .cata ? a.fiches.count : a.titresVisibles.count)"
        case "droit": a.droit = Droit(rawValue: x); return "ok"
        case "feuille": a.feuille = x == "ajouter" ? .ajouter : x == "machine" ? .machine(a.machines[1]) : x == "original" ? a.catalogue?.chercher(.init(droit: .original), nombre: 1).first.map { .original($0) } : x.isEmpty ? nil : .reglages(x); return "\(a.feuille != nil)"
        case "accueil": a.reglages.accueilVu = x == "connu"; a.etape = .presentation; a.accueil = true; return "ok"
        case "guider": a.guider(x.isEmpty ? nil : URL(fileURLWithPath: x), pack: y == "pack"); for _ in 0..<1200 where a.etape == .analyse || a.pack != nil { try? await Task.sleep(for: .milliseconds(100)) }; return "\(a.etape) \(a.titres.count) titres \(a.roms.count) roms vitrine=\(a.vitrine.count)"
        case "propositions": let d = Date(); while a.propositions.count < (Int(x) ?? 3), Date().timeIntervalSince(d) < 90, a.config.actif || a.propositions.isEmpty { try? await Task.sleep(for: .milliseconds(200)) }; return "\(Int(Date().timeIntervalSince(d))) s : " + a.propositions.map { "\($0.nom)|\($0.config?.machine ?? "")" }.joined(separator: " ; ")
        case "reparer": if let p = a.partie { a.reparer(p, "manuel", demande: true) }; return "ok"
        case "gardien": let p = a.partie; return "machine=\(p?.machine.nom ?? "-") kick=\(p?.machine.kickstart ?? "-") disque=\(p?.disque ?? -1) avis=\(p?.avis ?? "") message=\(a.message ?? "")"
        case "catalogue": await a.actualiser(force: x == "force"); return a.sources.map { "\($0.nom)=\($0.nombre)\($0.etat)" }.joined(separator: " ")
        case "installer": guard let f = a.catalogue?.fiche(x) else { return "fiche absente" }; a.installer(f); while a.travaux[x] != nil { try? await Task.sleep(for: .milliseconds(50)) }; return a.echecs[x] ?? (a.presentes[x] ?? "rangé")
        case "annuler": guard let f = a.catalogue?.fiche(x) else { return "fiche absente" }; a.installer(f); try? await Task.sleep(for: .milliseconds(Int(y) ?? 50)); a.annuler(f); while a.travaux[x] != nil { try? await Task.sleep(for: .milliseconds(20)) }; return a.echecs[x] ?? "annulé"
        case "pack": a.installerPack(); while a.pack != nil { try? await Task.sleep(for: .milliseconds(100)) }; return "\(a.packFini) \(a.titres.count)"
        case "titres": return a.titres.map { "\($0.nom)|\($0.genre.rawValue)|\($0.nature.rawValue)|\($0.id)" }.joined(separator: " ; ")
        case "choisir": if let t = a.titres.first(where: { $0.nom == x }) { a.selectionner(t); return "ok" }; return "absent"
        case "lancer": guard let t = a.titres.first(where: { $0.nom == x || $0.id == x }) else { return "absent" }; if !y.isEmpty { a.poserMachine(t, y) }; a.lancer(a.biblio.titre(t.id)!); return await partie(a)
        case "configurer": for _ in 0..<(Int(x) ?? 60) * 10 { if a.config.etat == nil && !a.config.actif && a.analyse == nil { break }; try? await Task.sleep(for: .milliseconds(100)) }; let r = a.config.rapport ?? Rapport(); return "actif=\(a.config.actif) roms=\(r.roms)/\(r.romsInconnues) prets=\(r.prets.map { $0.nom + "→" + $0.detail }) incertains=\(r.incertains.map { $0.nom + "→" + $0.motif }) echecs=\(r.echecs.map { $0.nom + "→" + $0.motif }) machines=\(r.machines.map(\.detail)) feuille=\(a.feuille?.id ?? "") bandeau=\(a.config.nouveau)"
        case "auto": a.reglages.autoConfig = x == "1"; return "ok"
        case "essayer": return await a.config.essayerSeuls(a, Array(o.dropFirst())).joined(separator: " ; ")
        case "essayerListe": // « * » : tout le dossier, moins ce que le relevé contient déjà, pour reprendre un essai interrompu
            let faits = Set(((try? String(contentsOf: releve ?? URL(fileURLWithPath: "/dev/null"), encoding: .utf8)) ?? "").split(separator: "\n").compactMap { $0.components(separatedBy: "\t").last })
            let l = (x == "*" ? a.titres.filter { ConfigAuto.concerne($0) }.map(\.id) : ((try? String(contentsOfFile: x, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)).filter { !faits.contains($0) }; return "\(await a.config.essayerSeuls(a, l).count)"
        case "vignettes": var n = 0; for (i, id) in o.dropFirst(2).enumerated() { if let t = a.titres.first(where: { $0.id == id }), let m = await a.images.titre(t, racine: a.reglages.dossier), let c = m.cgImage(forProposedRect: nil, context: nil, hints: nil), Images.ecrire(c, URL(fileURLWithPath: x + "/v\(String(format: "%02d", i)).png")) { n += 1 } }; return "\(n)"
        case "rapport": a.feuille = .rapport; return "ok"
        case "fermer": a.feuille = nil; return "ok"
        case "aide": a.partie?.aide = x != "0"; return a.partie?.titre.flatMap { a.astuces.pour($0.nom)?.nom } ?? "aucune"
        case "astuce": a.vue = .astuces; a.sorteAstuce = y; a.texteAstuce = x; try? await Task.sleep(for: .milliseconds(700)); return "\(a.astuces.toutes.count) → \(a.astuce?.nom ?? "rien")"
        case "affichage": a.reglages.affichage = Affichage(rawValue: x) ?? .grandes; a.reglages.tri = Tri(rawValue: y) ?? .recents; return "ok"
        case "type": a.type = x; return "\(a.types) \(a.titresVisibles.count)"
        case "fiches": return a.titres.map { "\($0.nom)|\($0.type ?? "")|\($0.annee ?? 0)|\($0.auteur)|\($0.description_)" }.joined(separator: " ; ")
        case "chrono": let d = Date(); for _ in 0..<20 { _ = a.titresVisibles.count }; let v = Date().timeIntervalSince(d) / 20; let e = Date(); a.rafraichir(); let r = Date().timeIntervalSince(e); let g = Date(); a.biblio.enregistrer(); return String(format: "liste %.1f ms, rafraichir %.1f ms, écrire %.0f ms", v * 1000, r * 1000, Date().timeIntervalSince(g) * 1000)
        case "echantillon": let l = a.titres; return stride(from: 0, to: l.count, by: max(1, l.count / (Int(x) ?? 40))).map { "\(l[$0].nom)|\(l[$0].type ?? "")|\(l[$0].annee ?? 0)|\(l[$0].auteur)|d\(l[$0].disques.count)|c\((l[$0].copies?.count ?? 0) + 1)" }.joined(separator: "\n   ") + "\ntypes=\(a.titres.reduce(into: [String: Int]()) { $0[$1.type ?? "", default: 0] += 1 }) refs=\(a.titres.filter { $0.reference != nil }.count) astuces=\(a.titres.filter { a.astuces.pour($0.nom) != nil }.count)"
        case "bureau": a.lancerBureau(); return await partie(a)
        case "carte": if var m = a.machines.first(where: { $0.id == x }) { m.carte = y.isEmpty ? nil : y; m.ecran = o.count > 3 && !o[3].isEmpty ? o[3] : nil; m.bureau = o.count > 4 ? o[4] : nil; a.enregistrer(m); return "ok" }; return "absente"
        case "depart": if var m = a.machines.first(where: { $0.id == x }) { m.depart = y.isEmpty ? nil : y; a.enregistrer(m); return m.departChoisi(a.roms, disques: a.disquesSysteme(m).map(\.id)) }; return "absente"
        case "kickstart": if var m = a.machines.first(where: { $0.id == x }) { m.kickstart = y; a.enregistrer(m); return "ok" }; return "absente"
        case "machine": a.lancerMachine(a.machines.first { $0.id == x } ?? a.machines[0]); return await partie(a)
        case "reprendre": guard let t = a.partie?.titre ?? a.titre, let s = a.parties.first else { return "aucune" }; a.lancer(t, etat: s); return await partie(a)
        case "etat": guard let p = a.partie, let s = p.session else { return "aucune partie" }; let n = partage_images_total(s.partage), sp = partage_son_ecrit(s.partage); try? await Task.sleep(for: .seconds(1)); return "images/s=\(partage_images_total(s.partage) &- n) son/s=\(partage_son_ecrit(s.partage) &- sp) trous=\(p.trous) perdu=\(partage_son_perdu(s.partage)) retour=\(partage_points_retour(s.partage)) crete=\(p.crete()) avis=\(p.avis) dessinees=\(ecran()?.dessinees ?? -1) visible=\(Fenetre.principale?.occlusionState.contains(.visible) == true)"
        case "capture": guard let i = a.partie?.session?.image() else { return "rien" }; return "\(Images.ecrire(i, URL(fileURLWithPath: x))) \(i.width)x\(i.height) variee=\(Session.parlante(i))"
        case "pause": a.partie?.basculerPause(); return "\(a.partie?.pause ?? false)"
        case "vitesse": a.partie?.poserVitesse(Int(x) ?? 1); return "ok"
        case "sauver": a.partie?.sauvegarder(); try? await Task.sleep(for: .milliseconds(900)); return a.partie?.avis ?? ""
        case "rembobiner": a.partie?.rembobiner(); try? await Task.sleep(for: .milliseconds(700)); return a.partie?.avis ?? ""
        case "disque": a.partie?.changerDisque(Int(x) ?? 0); try? await Task.sleep(for: .milliseconds(500)); return a.partie?.avis ?? ""
        case "redemarrer": a.partie?.redemarrer(); return "ok"
        case "options": a.partie?.options.toggle(); return "ok"
        case "touche": a.entrees.touche(UInt16(x) ?? 0, true); try? await Task.sleep(for: .milliseconds(Int(y) ?? 120)); a.entrees.touche(UInt16(x) ?? 0, false); return "ok"
        case "ctrl":
            func e(_ f: NSEvent.ModifierFlags) { if let v = NSEvent.keyEvent(with: .flagsChanged, location: .zero, modifierFlags: f, timestamp: 0, windowNumber: 0, context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: 59) { a.entrees.modificateurs(v) } }
            e(.control); try? await Task.sleep(for: .milliseconds(Int(x) ?? 150)); e([]); return "ok"
        case "manette": if let p = a.partie?.session?.partage { partage_manette(p, 1, UInt32(x) ?? 0); try? await Task.sleep(for: .milliseconds(Int(y) ?? 120)); partage_manette(p, 1, 0) }; return "ok"
        case "souris": if let p = a.partie?.session?.partage { if x == "clic" { partage_poser_souris_boutons(p, UInt32(y) ?? 1); try? await Task.sleep(for: .milliseconds(120)); partage_poser_souris_boutons(p, 0) } else { partage_souris(p, Int32(x) ?? 0, Int32(y) ?? 0) } }; return "ok"
        case "fluide": // secondes, pas en points (fractions comprises) : trous d'affichage et du fil principal pendant un mouvement continu
            guard let s = a.partie?.session else { return "aucune partie" }; let duree = Double(x) ?? 5, pas = Double(y) ?? 3.4
            let mesure = Task.detached { () -> [Double] in
                var d: [Double] = [], vu: UInt32 = 0, avant = Data(), t0 = DispatchTime.now().uptimeNanoseconds; let fin = t0 + UInt64(duree * 1e9)
                while DispatchTime.now().uptimeNanoseconds < fin {
                    let n = partage_image_prete(s.partage); if n != vu, let q = partage_image(s.partage, n) { vu = n; let k = Data(bytes: q, count: Int(partage_largeur(s.partage, n) * partage_hauteur(s.partage, n)) * 4); if k != avant { avant = k; let t = DispatchTime.now().uptimeNanoseconds; d.append(Double(t - t0) / 1e6); t0 = t } }
                    usleep(1000)
                }
                return d.sorted()
            }
            var principal = 0.0, dernier = DispatchTime.now().uptimeNanoseconds, i = 0
            let h = Timer(timeInterval: 0.008, repeats: true) { _ in MainActor.assumeIsolated { let t = DispatchTime.now().uptimeNanoseconds; principal = max(principal, Double(t - dernier) / 1e6); dernier = t; let v = (i / 60) % 2 == 0 ? pas : -pas; i += 1; a.entrees.glisser(v, v / 2) } }; RunLoop.main.add(h, forMode: .common)
            let d = await mesure.value; h.invalidate(); guard !d.isEmpty else { return "AUCUN MOUVEMENT" }
            return String(format: "%d images, médiane %.0f ms, 95 %% %.0f, maximum %.0f ; fil principal au pire %.0f ms", d.count, d[d.count / 2], d[d.count * 95 / 100], d.last!, principal)
        case "voir": // rendu réel dans un panneau minuscule et presque transparent, sans prendre la main : images affichées par seconde, par rendu
            guard let s = a.partie?.session, let v = EcranMetal(session: s, entrees: Entrees()), let e = NSScreen.main else { return "aucune partie" }
            let w = NSPanel(contentRect: NSRect(x: e.frame.minX + 4, y: e.frame.minY + 4, width: 40, height: 30), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            w.alphaValue = 0.03; w.ignoresMouseEvents = true; w.level = .floating; w.contentView = v; w.orderFrontRegardless(); defer { w.orderOut(nil); w.contentView = nil }
            var r = ""; for f in [false, true] { v.fluide = f; try? await Task.sleep(for: .milliseconds(400)); let n = v.dessinees; try? await Task.sleep(for: .seconds(3)); r += "fluide=\(f) : \((v.dessinees - n) / 3) images/s ; " }
            return r + "\(e.maximumFramesPerSecond) Hz"
        case "bouton": if let p = a.partie?.session?.partage { partage_poser_souris_boutons(p, UInt32(x) ?? 0) }; return "ok"
        case "rendu": a.reglages.rendu = Rendu(rawValue: x) ?? .net; return "ok"
        case "quitter": a.partie?.quitter(); for _ in 0..<100 where a.partie != nil { try? await Task.sleep(for: .milliseconds(50)) }; return "\(a.partie == nil)"
        case "web": a.vue = .cata; a.ouvrirWeb(x); try? await Task.sleep(for: .seconds(4)); return (a.web?.titrePage ?? "") + " " + (a.web?.erreur ?? "")
        case "webjs": return (try? await a.web?.vue.evaluateJavaScript(x)).map { "\($0)" } ?? "erreur"
        case "prise": for _ in 0..<200 { if let p = a.web?.prise, p.finie || p.echec != nil { return "finie=\(p.finie) titre=\(p.titre?.nom ?? "") echec=\(p.echec ?? "")" }; try? await Task.sleep(for: .milliseconds(100)) }; return "délai \(String(describing: a.web?.prise))"
        case "fermerweb": a.web?.fermer(); return "ok"
        case "ajouter": a.ajouter(o.dropFirst().map { URL(fileURLWithPath: $0) }); try? await Task.sleep(for: .seconds(2)); await a.attendreAnalyse(); return a.message ?? ""
        case "original": guard let f = a.catalogue?.chercher(.init(droit: .original, texte: x), nombre: 1).first else { return "absente" }; let r = await a.original(f, o.dropFirst(2).map { URL(fileURLWithPath: $0) }); return "\(r) \(a.presentes[f.id] ?? "") \(a.message ?? "")"
        case "langue": a.reglages.langue = x; Fenetre.relancerVues(); return Langue.code
        case "theme": a.reglages.theme = x; Fenetre.appliquerTheme(x); return "ok"
        case "police": a.reglages.lisible = x == "1"; a.reglages.texte = Double(y) ?? 1; return "ok"
        case "zoom": Fenetre.zoomer(Double(x) ?? 1); return "\(WindowChrome.scale)"
        case "fenetre": Fenetre.principale?.setContentSize(NSSize(width: Double(x) ?? 1280, height: Double(y) ?? 800)); return "ok"
        case "image": guard let v = Fenetre.principale?.contentView, let r = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return "rien" }; v.cacheDisplay(in: v.bounds, to: r); try? r.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: x)); return "\(r.pixelsWide)x\(r.pixelsHigh)"
        case "cribler": // dossier de sortie, durée en s, puis identifiants : lance 4 titres à la fois à vitesse maximale
            let l = Array(o.dropFirst(3)); var r: [String] = []
            for k in stride(from: 0, to: l.count, by: 6) { await withTaskGroup(of: String.self) { g in for id in l[k..<min(l.count, k + 6)] { g.addTask { @MainActor in await cribler(a, id, x, Double(y) ?? 10) } }; for await v in g { r.append(v) } } }
            return r.joined(separator: " ; ")
        case "image2": // rendu à 2x, pour la documentation
            guard let v = Fenetre.principale?.contentView?.superview, let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(v.bounds.width * 2), pixelsHigh: Int(v.bounds.height * 2), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return "rien" }
            r.size = v.bounds.size; v.cacheDisplay(in: v.bounds, to: r); try? r.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: x)); return "\(r.pixelsWide)x\(r.pixelsHigh)"
        case "photo": guard let w = Fenetre.principale else { return "rien" }; let t = Process(); t.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture"); t.arguments = ["-x", "-o", "-l\(w.windowNumber)", x]; try? t.run(); while t.isRunning { try? await Task.sleep(for: .milliseconds(30)) }; return "\(w.frame) \(t.terminationStatus)"
        case "tuer": if let s = a.partie?.session { s.tuer(); try? await Task.sleep(for: .milliseconds(800)); return "partie=\(a.partie != nil) message=\(a.message ?? "")" }; return "aucune"
        case "message": return a.message ?? ""
        case "memoire": var i = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / 4); _ = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }; return "\(i.phys_footprint >> 20) Mo"
        case "fin": NSApp.terminate(nil); return "ok"
        default: return "ordre inconnu"
        }
    }
    private static func ecran() -> EcranMetal? { func c(_ v: NSView) -> EcranMetal? { (v as? EcranMetal) ?? v.subviews.lazy.compactMap(c).first }; return Fenetre.principale?.contentView.flatMap(c) }
    private static func cribler(_ a: Appli, _ id: String, _ d: String, _ s: Double) async -> String {
        guard let f = a.catalogue?.fiche(id) else { return "\(id): fiche absente" }
        if a.presentes[id] == nil { a.installer(f); while a.travaux[id] != nil { try? await Task.sleep(for: .milliseconds(50)) } }
        guard let t = a.presentes[id].flatMap({ a.biblio.titre($0) }) else { return "\(id): \(a.echecs[id] ?? "pas rangé")" }
        do {
            let m = a.machine(pour: t), p = a.preparation, r = a.roms, reg = a.reglages.coeur, plan = try await Task.detached { try p.plan(t, machine: m, roms: r, reglages: reg) }.value
            let e = try Session(plan: plan, moteur: Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/mamiga-moteur"), dossiers: a.dossiers); e.vitesse(0)
            let n = URL(fileURLWithPath: d).appendingPathComponent(id.replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: ":", with: "_")); var v = 0, crete = 0
            for i in 1...3 { try? await Task.sleep(for: .seconds(s / 3)); if let g = e.image() { Images.ecrire(g, n.appendingPathExtension("\(i).png")); if Session.parlante(g) { v += 1 } }; if let q = partage_son(e.partage) { for k in 0..<65_536 { crete = max(crete, abs(Int(q[k]))) } } }
            if let g = e.image(), Session.parlante(g) { a.images.poser(g, titre: t.id) }; let im = partage_images_total(e.partage), vit = e.enMarche; await e.arreter(); return "\(id): \(m.nom) images=\(im) variees=\(v) crete=\(crete) vivant=\(vit)"
        } catch { return "\(id): \(error.localizedDescription)" }
    }
    private static func partie(_ a: Appli) async -> String { for _ in 0..<600 { if a.partie?.session != nil { return "démarrée sur \(a.partie!.machine.nom)" }; if a.partie == nil { return "refusée : \(a.message ?? "") feuille=\(a.feuille?.id ?? "")" }; try? await Task.sleep(for: .milliseconds(100)) }; return "délai" }
}
