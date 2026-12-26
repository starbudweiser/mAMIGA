import Coeur
import SwiftUI
import UniformTypeIdentifiers

struct FeuilleVue: View {
    @Environment(Appli.self) private var a; let f: Feuille
    var body: some View {
        VStack { Group { switch f { case .reglages(let o): ReglagesVue(onglet: o); case .ajouter: AjouterVue(); case .original(let x): OriginalVue(f: x); case .machine(let m): MachineVue(m: m); case .programme(let t): ProgrammeVue(t: t); case .media(let t): MediaVue(t: t); case .rapport: RapportVue() } }
            .padding(20).frame(width: 640).background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(C.flottant).shadow(color: .black.opacity(0.22), radius: 16, y: 8)).overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(C.filet)).padding(.top, 24); Spacer(minLength: 0) }.onExitCommand { a.feuille = nil }
    }
}
private struct Titres: View { let t: String; var d = ""; var body: some View { Text(t).police(19, .bold).foregroundStyle(C.titre).frame(maxWidth: .infinity, alignment: .leading); if !d.isEmpty { Text(Socle.branded(d)).secondaire(13).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true).padding(.top, 2) } } }
struct Groupe<V: View>: View { @ViewBuilder let v: V; var body: some View { VStack(spacing: 0) { v }.background(RoundedRectangle(cornerRadius: M.ligne, style: .continuous).fill(C.surface)).overlay(RoundedRectangle(cornerRadius: M.ligne, style: .continuous).strokeBorder(C.filet).allowsHitTesting(false)) } }
struct Ligne<V: View>: View { let t: String; var d = "", dernier = false; @ViewBuilder let v: V
    var body: some View { HStack(spacing: 12) { VStack(alignment: .leading, spacing: 1) { Text(t).police(); if !d.isEmpty { Text(d).secondaire().fixedSize(horizontal: false, vertical: true) } }.frame(maxWidth: .infinity, alignment: .leading); v }.padding(.horizontal, 14).padding(.vertical, 7).frame(minHeight: 44).overlay(alignment: .bottom) { if !dernier { Rectangle().fill(C.filet).frame(height: 1) } } } }

struct ReglagesVue: View {
    @Environment(Appli.self) private var a; let onglet: String; @ObservedObject private var maj = UpdateEngine.shared
    static let onglets = ["general", "image", "son", "manettes", "dossier", "catalogue"]
    var body: some View {
        let r = a.reglages; @Bindable var b = a.reglages
        VStack(spacing: 0) {
            Titres(t: L("reglages")); Segments(choix: Self.onglets.map { ($0, L("ong." + $0)) }, actif: onglet, remplir: true) { a.feuille = .reglages($0) }.padding(.top, 10).padding(.bottom, 12)
            ScrollView { Groupe { switch onglet {
            case "image":
                Ligne(t: L("rendu"), d: L("rendu.d")) { Choix(actif: r.rendu, valeurs: Rendu.allCases.map { ($0, L("rendu." + $0.rawValue)) }) { r.rendu = $0 } }
                Ligne(t: L("proportions")) { Choix(actif: r.carres, valeurs: [(false, L("prop.43")), (true, L("prop.carres"))]) { r.carres = $0 } }
                inter("recadrage", b.recadrage, d: L("recadrage.d")) { r.recadrage = $0 }; inter("plein.lancer", b.pleinEcran, dernier: true) { r.pleinEcran = $0 }
            case "son":
                Ligne(t: L("stereo")) { Choix(actif: r.stereo, valeurs: [(6, L("stereo.6")), (10, L("stereo.10")), (0, L("stereo.0"))]) { r.stereo = $0 } }
                Ligne(t: L("filtre")) { Choix(actif: r.filtre, valeurs: [("emulated", L("filtre.emulated")), ("on", L("filtre.on")), ("off", L("filtre.off"))]) { r.filtre = $0 } }
                Ligne(t: L("volume")) { Slider(value: $b.volume, in: 0...1).frame(width: 210).tint(C.accent) }
                inter("lecteur", r.lecteur, d: L("lecteur.d"), dernier: true) { r.lecteur = $0 }
            case "manettes":
                Ligne(t: L("port1"), d: L("port1.d")) { Text(L("port.souris")).secondaire(13) }
                Ligne(t: L("port2"), d: L("port2.d")) { Choix(actif: r.port2, valeurs: Commande.allCases.map { ($0, L("port." + $0.rawValue)) }) { r.port2 = $0; a.entrees.port2 = $0 } }
                inter("rafale", r.rafale) { r.rafale = $0; a.entrees.rafale = $0 }; Ligne(t: L("touches"), d: L("touches.d"), dernier: true) { EmptyView() }
            case "dossier":
                Ligne(t: L("dossier"), d: r.dossier.path) { Button(L("choisir")) { a.choisirDossier() }.buttonStyle(Bouton(largeur: 150, fond: C.controleH)) }
                inter("surveiller", r.surveiller, d: L("surveiller.d")) { a.basculerSurveillance($0) }; inter("auto.config", r.autoConfig, d: L("auto.config.d")) { r.autoConfig = $0; if $0 { a.analyser() } else { a.config.arreter() } }; inter("archives", r.archives, d: L("archives.d")) { r.archives = $0; a.analyser() }; inter("ranger", r.parType, d: L("ranger.d")) { r.parType = $0 }
                Ligne(t: "Kickstart", d: L("kick.reconnu")) { let n = a.roms.filter { $0.type.hasPrefix("KICK") }.count; Text(n == 0 ? L("aros.fourni") : L("n.roms", n)).police(12, .semibold).foregroundStyle(C.ok) }
                Ligne(t: L("analyse.titre"), d: a.ecartes.isEmpty ? L("n.titres", a.titres.count) : L("n.ecartes", a.titres.count, a.ecartes.count), dernier: a.ecartes.isEmpty) { Button(L(a.analyse == nil ? "relancer" : "analyse.cours")) { a.analyser(demande: true) }.buttonStyle(Bouton(largeur: 150, fond: C.controleH)).disabled(a.analyse != nil || a.config.actif) }
                if a.config.rapport != nil { Ligne(t: L("rapport"), d: L("rapport.d")) { Button(L("voir")) { a.feuille = .rapport }.buttonStyle(Bouton(largeur: 150, fond: C.controleH)) } }
                ForEach(Array(a.ecartes.prefix(20).enumerated()), id: \.offset) { i, e in Ligne(t: Chemin.clair(e.chemin), d: L("motif." + e.motif), dernier: i == min(20, a.ecartes.count) - 1) { EmptyView() } }
            case "catalogue":
                ForEach(Appli.sourcesConnues, id: \.self) { n in let e = a.sources.first { $0.nom == n }; Ligne(t: n, d: e?.etat.isEmpty == false ? e!.etat : (e?.nombre ?? 0) > 0 ? L("source.n", e!.nombre.formatted(), quand(e!.date)) : L("src." + n), dernier: n == Appli.sourcesConnues.last) { Interrupteur(nom: n, actif: !r.masquees.contains(n)) { v in if v { r.masquees.removeAll { $0 == n } } else { r.masquees.append(n) }; a.chercher() } } }
            default:
                Ligne(t: L("theme")) { Choix(actif: r.theme, valeurs: ["sombre", "clair", "auto"].map { ($0, L("theme." + $0)) }) { r.theme = $0; Fenetre.appliquerTheme(r.theme) } }
                Ligne(t: L("langue")) { Choix(actif: r.langue, valeurs: [("", L("langue.auto")), ("fr", "Français"), ("en", "English"), ("es", "Español"), ("it", "Italiano")]) { r.langue = $0; Fenetre.relancerVues() } }
                Ligne(t: L("taille.interface"), d: L("taille.interface.d")) { Choix(actif: r.taille, valeurs: Fenetre.tailles.map { ($0, InterfaceZoom.label($0)) }) { Fenetre.zoomer($0) } }
                inter("lisible", r.lisible) { r.lisible = $0 }; Ligne(t: L("taille.texte")) { Choix(actif: r.texte, valeurs: [1.0, 1.15, 1.3, 1.5].map { ($0, InterfaceZoom.label($0)) }) { r.texte = $0 } }
                inter("maj.auto", r.majAuto, d: L("maj.auto.d")) { r.majAuto = $0 }; Ligne(t: L("maj.titre"), d: L("version", Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"), dernier: true) { Button(L("maj.chercher")) { UpdateEngine.shared.checkNow() }.buttonStyle(Bouton(largeur: 150, fond: C.controleH)) }
            } } }.frame(height: 380).scrollIndicators(.automatic)
            HStack { Spacer(); Button(L("termine")) { a.feuille = nil }.buttonStyle(.principal).keyboardShortcut(.defaultAction) }.padding(.top, 16)
        }
    }
    private func inter(_ c: String, _ v: Bool, d: String = "", dernier: Bool = false, _ f: @escaping (Bool) -> Void) -> some View { Ligne(t: L(c), d: d, dernier: dernier) { Interrupteur(nom: L(c), actif: v, poser: f) } }
}
/// Zone de dépôt qui s'éveille à l'approche d'un fichier (effet sHADEX « zone de dépôt »).
struct Zone: View {
    let titre: String, detail: String; let recevoir: ([URL]) -> Void; @State private var vise = false; @Environment(\.accessibilityReduceMotion) private var calme
    var body: some View {
        Button { let p = NSOpenPanel(); p.allowsMultipleSelection = true; p.canChooseDirectories = true; p.begin { r in if r == .OK { recevoir(p.urls) } } } label: {
            VStack(spacing: 2) { Image(systemName: "square.and.arrow.down").font(.system(size: 22)).foregroundStyle(vise ? C.accent : C.second).offset(y: vise && !calme ? -5 : 0).padding(.bottom, 4); Text(titre).police(13, .semibold).foregroundStyle(C.titre); Text(detail).secondaire() }.frame(maxWidth: .infinity, minHeight: 150)
                .background(RoundedRectangle(cornerRadius: M.ligne).fill(vise ? C.pageF : C.creux)).overlay(RoundedRectangle(cornerRadius: 4).inset(by: 8).strokeBorder(vise ? C.accent : C.controleH, style: .init(lineWidth: 1.5, dash: [4, 3]))).scaleEffect(vise && !calme ? 1.02 : 1).animation(.easeOut(duration: 0.25), value: vise).contentShape(Rectangle())
        }.buttonStyle(.plain).dropDestination(for: URL.self) { l, _ in recevoir(l.filter(\.isFileURL)); return true } isTargeted: { vise = $0 }.padding(.vertical, 12)
    }
}
struct Fin: View { let texte: String; var actif = true; let f: () -> Void; @Environment(Appli.self) private var a
    var body: some View { HStack(spacing: 8) { Spacer(); Button(L("annuler")) { a.feuille = nil }.buttonStyle(Bouton(fond: C.controleH)).keyboardShortcut(.cancelAction); Button(texte, action: f).buttonStyle(.principal).disabled(!actif).keyboardShortcut(.defaultAction) }.padding(.top, 16) } }
struct AjouterVue: View {
    @Environment(Appli.self) private var a; @State private var l: [URL] = []
    var body: some View { VStack(spacing: 0) { Titres(t: L("ajouter.titre"), d: L("ajouter.d")); Zone(titre: L("deposer"), detail: L("deposer.d")) { l += $0.filter { !l.contains($0) } }
        if !l.isEmpty { ScrollView { Groupe { ForEach(Array(l.enumerated()), id: \.element) { i, u in Ligne(t: u.lastPathComponent, d: u.deletingLastPathComponent().path, dernier: i == l.count - 1) { Button(L("enlever")) { l.removeAll { $0 == u } }.buttonStyle(Bouton(minimum: 84, hauteur: 26, fond: C.controleH)) } } } }.frame(height: min(220, CGFloat(l.count) * 54)) }
        Fin(texte: L("ajouter.ok"), actif: !l.isEmpty && !a.disqueAbsent) { a.feuille = nil; a.vue = .biblio; a.ajouter(l) } } }
}
struct OriginalVue: View {
    @Environment(Appli.self) private var a; let f: Fiche; @State private var l: [URL] = []; @State private var cours = false
    var body: some View { VStack(spacing: 0) { Titres(t: L("original.titre", f.titre), d: L("original.d")); Zone(titre: L("original.deposer"), detail: L("original.formats")) { l += $0.filter { !l.contains($0) }; l.sort { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending } }
        if !l.isEmpty { ScrollView { Groupe { ForEach(Array(l.enumerated()), id: \.element) { i, u in Ligne(t: L("disque.n", i + 1), d: u.lastPathComponent, dernier: i == l.count - 1) { Button(L("enlever")) { l.removeAll { $0 == u } }.buttonStyle(Bouton(minimum: 84, hauteur: 26, fond: C.controleH)) } } } }.frame(height: min(220, CGFloat(l.count) * 54)) }
        if cours { Attente(titre: L("installation"), detail: L("etape.ranger"), part: -1).padding(.top, 12) }
        Fin(texte: L("importer"), actif: !l.isEmpty && !cours) { cours = true; Task { if await a.original(f, l) { a.feuille = nil }; cours = false } } } }
}
/// Compte rendu d'une analyse : ce qui a été réglé, ce qui reste à faire et pourquoi.
struct RapportVue: View {
    @Environment(Appli.self) private var a
    var body: some View {
        let r = a.config.rapport ?? Rapport()
        VStack(spacing: 0) {
            Titres(t: L("rapport"), d: L(r.interrompu ? "rapport.interrompu" : "rapport.resume", r.fichiers.formatted()))
            HStack(spacing: 8) { chiffre(r.prets.count, "rap.prets", C.libreF, C.libreT); chiffre(r.incertains.count, "rap.incertains", C.pageF, C.pageT); chiffre(r.echecs.count, "rap.echecs", C.requisF, C.requisT); chiffre(r.roms, "rap.roms", C.surface, C.titre) }.fixedSize(horizontal: false, vertical: true).padding(.vertical, 14)
            ScrollView { VStack(alignment: .leading, spacing: 0) {
                bloc("rap.echecs", r.echecs, bouton: true); bloc("rap.incertains", r.incertains, bouton: true); bloc("rap.prets", r.prets); bloc("rap.machines", r.machines)
                let n = notes(r); if !n.isEmpty { entete("rap.autres"); Groupe { ForEach(Array(n.enumerated()), id: \.offset) { i, x in Ligne(t: x.0, d: x.1, dernier: i == n.count - 1) { EmptyView() } } } }
            } }.frame(height: 340)
            HStack(spacing: 8) { if !r.echecs.isEmpty || !r.incertains.isEmpty { Button(L("rap.refaire")) { a.feuille = nil; a.config.refaire(a, a.titres.filter { $0.config.map { $0.etat != .verifie } ?? false }) }.buttonStyle(Bouton(fond: C.controleH)).disabled(a.config.actif || a.disqueAbsent) }; if r.prevus > 0 { Button(L("rap.tout")) { a.feuille = nil; a.config.toutVerifier(a) }.buttonStyle(Bouton(fond: C.controleH)).disabled(a.config.actif || a.disqueAbsent) }; Spacer(); Button(L("termine")) { a.feuille = nil }.buttonStyle(.principal).keyboardShortcut(.defaultAction) }.padding(.top, 16)
        }.onAppear { a.config.nouveau = false }
    }
    private func chiffre(_ n: Int, _ c: String, _ f: Color, _ e: Color) -> some View { VStack(spacing: 1) { Text(n.formatted()).police(22, .bold, chiffres: true); Text(L(c)).police(12).multilineTextAlignment(.center) }.foregroundStyle(e).padding(.vertical, 10).padding(.horizontal, 6).frame(maxWidth: .infinity, maxHeight: .infinity).background(RoundedRectangle(cornerRadius: M.ligne, style: .continuous).fill(f)) }
    private func entete(_ c: String, _ n: Int = 0) -> some View { Text(L(c) + (n > 300 ? " (" + L("rap.premiers") + ")" : "")).police(12, .semibold).foregroundStyle(C.second).padding(.top, 4).padding(.bottom, 6) }
    @ViewBuilder private func bloc(_ c: String, _ l: [Rapport.Ligne], bouton: Bool = false) -> some View {
        if !l.isEmpty { entete(c + "", l.count); Groupe { LazyVStack(spacing: 0) { ForEach(Array(l.prefix(300).enumerated()), id: \.element.id) { i, x in
            Ligne(t: x.nom, d: x.motif.isEmpty ? x.detail : L("cfg." + x.motif) + " " + L("cfg.essaye", x.detail), dernier: i == l.count - 1) { if bouton { Button(L("rap.ouvrir")) { a.vue = .biblio; a.section = .tout; a.texte = ""; if let t = a.titres.first(where: { $0.id == x.id }) { a.selectionner(t) }; a.feuille = nil }.buttonStyle(Bouton(minimum: 84, hauteur: 26, fond: C.controleH)) } }
        } } }.padding(.bottom, 12) }
    }
    private func notes(_ r: Rapport) -> [(String, String)] {
        var l: [(String, String)] = []
        if r.prevus > 0 { l.append((L("rap.prevus", r.prevus.formatted()), L("rap.prevus.d"))) }; if r.copies > 0 { l.append((L("rap.copies", r.copies.formatted()), L("rap.copies.d"))) }
        if r.choisis > 0 { l.append((L("rap.choisis", r.choisis), L("rap.choisis.d"))) }; if r.media > 0 { l.append((L("rap.media", r.media), L("rap.media.d"))) }
        if r.romsInconnues > 0 { l.append((L("rap.inconnues", r.romsInconnues), L("rap.inconnues.d"))) }
        return l + r.ecartes.prefix(50).map { (Chemin.clair($0.chemin), L("motif." + $0.motif)) }
    }
}
struct MachineVue: View {
    @Environment(Appli.self) private var a; @State var m: Machine
    var body: some View {
        let connue = a.machines.contains { $0.id == m.id }, base = Machine.modeles.contains { $0.id == m.id }
        VStack(spacing: 0) { Titres(t: connue ? m.nom : L("mach.nouvelle"), d: connue ? m.usage : L("mach.nouvelle.d")).padding(.bottom, 0); ScrollView { Groupe {
            Ligne(t: L("nom")) { TextField("", text: $m.nom).textFieldStyle(.plain).police().padding(.horizontal, 10).frame(width: 210).frame(minHeight: 28).background(RoundedRectangle(cornerRadius: 7).fill(C.creux)) }
            Ligne(t: L("modele")) { Choix(actif: m.modele, valeurs: [("A500", "Amiga 500"), ("A600", "Amiga 600"), ("A1200", "Amiga 1200"), ("A4000", "Amiga 4000"), ("CD32", "CD32"), ("SAM460", "Sam460 (PowerPC)")]) { v in m.modele = v; if let x = Machine.modeles.first(where: { $0.modele == v }) { m.cpu = x.cpu; m.memoire = x.memoire; m.puces = x.puces; m.exacte = x.exacte; m.accelerateur = nil } } }
            if m.ppc { Ligne(t: L("memoire.vive"), d: L("ppc.d"), dernier: true) { Choix(actif: m.memoire, valeurs: [512, 1024].map { ($0, "\($0) \(Taille.unite("M"))") }) { m.memoire = $0 } } } else {
            let acc = Accelerateur.tous.filter { $0.modele == m.modele }
            Ligne(t: L("accelerateur"), d: L("accelerateur.d")) { Choix(actif: m.accelerateur ?? "", valeurs: [("", L("memoire.0"))] + acc.map { ($0.nom, $0.nom) }) { n in
                if let x = acc.first(where: { $0.nom == n }) { m.accelerateur = n; m.cpu = x.cpu; m.memoire = x.memoire; m.exacte = false }
                else { m.accelerateur = nil; if let x = Machine.modeles.first(where: { $0.modele == m.modele }) { m.cpu = x.cpu; m.memoire = x.memoire; m.exacte = x.exacte } } } }
            Ligne(t: L("processeur")) { Choix(actif: m.cpu, valeurs: [68000, 68020, 68030, 68040, 68060].map { ($0, String($0)) }) { m.cpu = $0; m.accelerateur = nil; if $0 < 68030 { m.memoire = min(8, m.memoire) } } }
            Ligne(t: L("memoire")) { Choix(actif: m.memoire, valeurs: (m.cpu >= 68030 ? [0, 2, 4, 8, 32, 64, 128] : [0, 2, 4, 8]).map { ($0, $0 == 0 ? L("memoire.0") : "\($0) \(Taille.unite("M"))") }) { m.memoire = $0 } }
            Ligne(t: L("puces")) { Choix(actif: m.puces, valeurs: [("ocs", "OCS"), ("ecs", "ECS"), ("aga", "AGA")]) { m.puces = $0 } }
            Ligne(t: L("carte"), d: L(m.carte == "PicassoII" ? "carte.picasso" : m.carte == "aucune" && m.bureau == "scalos" ? "carte.scalos" : "carte.d")) { Choix(actif: m.carte ?? "", valeurs: [("", L("auto")), ("aucune", L("memoire.0"))] + Carte.toutes.map { ($0.id, $0.pilote == nil ? L("carte.moderne") : $0.nom) }) { v in m.carte = v.isEmpty ? nil : v; if let e = m.ecran, let c = m.carteBranchee(bureauAros: true), c.pilote != nil, !c.ecrans.contains(e) { m.ecran = nil } } }
            if let c = m.carteBranchee(bureauAros: true) { let l = c.ecrans + (c.pilote == nil ? ["ecran"] : []); Ligne(t: L("ecran.bureau")) { Choix(actif: m.ecran.flatMap { l.contains($0) ? $0 : nil } ?? c.ecrans[0], valeurs: l.map { ($0, $0 == "ecran" ? L("ecran.mac") : $0.replacingOccurrences(of: "x", with: " × ")) }) { m.ecran = $0 } } }
            Ligne(t: L("bureau"), d: L("bureau.d")) { Choix(actif: m.bureau ?? "", valeurs: [("", "Magellan"), ("scalos", "Scalos"), ("wanderer", "Wanderer (AROS)")]) { m.bureau = $0.isEmpty ? nil : $0; if $0 == "scalos", m.carte == "aucune" { m.carte = nil } } }
            Ligne(t: "Kickstart") { Choix(actif: m.kickstart, valeurs: [("", L("auto")), ("aros", "AROS")] + a.roms.filter { $0.type.hasPrefix("KICK") }.map { (String($0.crc, radix: 16), $0.nom) }) { m.kickstart = $0 } }
            Ligne(t: L("vitesse.origine"), d: L("vitesse.origine.d"), dernier: true) { Interrupteur(nom: L("vitesse.origine"), actif: m.exacte) { m.exacte = $0 } }
            }
        } }.frame(height: 440).scrollIndicators(.automatic).padding(.top, 12)
            HStack { if connue && !base { Button(L("supprimer")) { a.supprimer(m); a.feuille = nil }.buttonStyle(Bouton(fond: C.alerteF)) } else if connue { Button(L("retablir")) { if let x = Machine.modeles.first(where: { $0.id == m.id }) { m = x } }.buttonStyle(Bouton(fond: C.controleH)) }; Spacer(); Button(L("annuler")) { a.feuille = nil }.buttonStyle(Bouton(fond: C.controleH)).keyboardShortcut(.cancelAction); Button(L("enregistrer")) { a.enregistrer(m); a.feuille = nil }.buttonStyle(.principal).disabled(m.nom.trimmingCharacters(in: .whitespaces).isEmpty).keyboardShortcut(.defaultAction) }.padding(.top, 16) }
    }
}
struct ProgrammeVue: View {
    @Environment(Appli.self) private var a; let t: Titre; @State private var l: [Preparation.Programme]?; @State private var choix = ""
    var body: some View { VStack(spacing: 0) { Titres(t: L("programme.titre"), d: L("programme.d", t.nom)).padding(.bottom, 0)
        if let l { if l.isEmpty { Echec(titre: L("programme.aucun"), detail: L("programme.aucun.d")).padding(.top, 12) } else { ScrollView { Groupe { ForEach(Array(l.prefix(60).enumerated()), id: \.element.id) { i, p in Button { choix = p.chemin } label: { Ligne(t: p.chemin, d: Taille.texte(p.octets), dernier: i == min(60, l.count) - 1) { if choix == p.chemin { Image(systemName: "checkmark").foregroundStyle(C.accent) } } }.buttonStyle(Rangee(choisi: choix == p.chemin)) } } }.frame(height: min(320, CGFloat(l.count) * 54)).padding(.top, 12) } } else { Attente(titre: L("prepare"), detail: t.nom, part: -1).padding(.top, 12) }
        Fin(texte: L("lancer"), actif: !choix.isEmpty) { a.poserProgramme(t, choix); a.feuille = nil; if let n = a.biblio.titre(t.id) { a.lancer(n) } } }
        .task { let p = a.preparation, t = t; l = await Task.detached { (try? Preparation.programmes(dans: p.contenu(t), titre: t.nom)) ?? [] }.value; choix = t.programme ?? l?.first?.chemin ?? "" } }
}
