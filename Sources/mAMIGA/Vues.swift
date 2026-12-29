import Coeur
import SwiftUI
import UniformTypeIdentifiers

struct Racine: View {
    @Environment(Appli.self) private var a
    var body: some View {
        @Bindable var a = a
        ZStack(alignment: .top) {
            C.fond
            VStack(spacing: 0) {
                Bandeau()
                ZStack {
                    HStack(spacing: 8) { Lateral().frame(width: 232).panneau(); if a.vue == .astuces { AstucesVue() } else { Centre().frame(maxWidth: .infinity, maxHeight: .infinity).panneau(); Detail().frame(width: 300).panneau() } }.padding(8)
                    if a.accueil && a.partie == nil { Accueil() }
                    if let p = a.partie { VuePartie(p: p) }
                    if let w = a.web, a.partie == nil { VueWeb(w: w).transition(.move(edge: .trailing)).zIndex(5) }
                    if let f = a.feuille { C.voile.onTapGesture { a.feuille = nil }.transition(.opacity).zIndex(8); FeuilleVue(f: f).zIndex(9).transition(.opacity) }
                    if let m = a.message { VStack { Spacer(); Text(Socle.branded(m)).police().foregroundStyle(C.titre).multilineTextAlignment(.center).padding(.horizontal, 16).padding(.vertical, 9).background(Capsule().fill(C.flottant)).overlay(Capsule().strokeBorder(C.filet)).shadow(color: .black.opacity(0.22), radius: 12, y: 6).padding(.bottom, 24).padding(.horizontal, 40).onTapGesture { a.message = nil } }.zIndex(10).transition(.opacity) }
                }.clipped()
            }
        }
        .animation(.spring(duration: 0.32, bounce: 0), value: a.web == nil).animation(.easeOut(duration: 0.15), value: a.feuille?.id).animation(.easeOut(duration: 0.2), value: a.message)
        .environment(\.echelleTexte, a.reglages.texte).environment(\.lisible, a.reglages.lisible).foregroundStyle(C.texte)
        .dropDestination(for: URL.self) { l, _ in guard a.partie == nil, a.feuille == nil else { return false }; a.ajouter(l.filter(\.isFileURL)); return true }
        .ignoresSafeArea(.container, edges: .top)
    }
}
struct Bandeau: View {
    @Environment(Appli.self) private var a
    var body: some View {
        ZStack {
            Color.clear.contentShape(Rectangle()).background(WindowDragArea())
            if let p = a.partie {
                // Pendant une partie, le titre joué prend la place des onglets, au centre de la barre.
                VStack(spacing: 0) { Text(p.nom).lineLimit(1).truncationMode(.middle).police(13, .semibold).foregroundStyle(C.titre); Text(([p.titre == nil ? nil : p.machine.nom, p.session == nil ? L("prepare") : p.pause ? L("en.pause") : p.plan?.ppc == true ? nil : L("images.s", p.images)] as [String?]).compactMap { $0 }.joined(separator: " · ")).lineLimit(1).secondaire(11.5).monospacedDigit() }.frame(maxWidth: 460).allowsHitTesting(false).accessibilityElement(children: .combine)
            } else { Segments(choix: Vue.allCases.map { ($0, L("vue." + $0.rawValue)) }, actif: a.vue) { v in a.web = nil; a.accueil = false; a.reglages.accueilVu = true; a.vue = v } }
            HStack { Text(Socle.branded("mAMIGA")).font(.system(size: 17, weight: .bold)).foregroundStyle(C.titre).padding(.leading, 104).allowsHitTesting(false); Spacer()
                Button(L("reglages")) { a.feuille = .reglages("general") }.buttonStyle(.simple) }.padding(.trailing, 12)
        }.frame(height: 52).background(C.haut).overlay(alignment: .bottom) { Rectangle().fill(C.filet).frame(height: 1) }
    }
}
struct Lateral: View {
    @Environment(Appli.self) private var a
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 0) {
            switch a.vue {
            case .biblio: entete("sur.ce.mac"); ForEach([Section.tout, .favoris] + [Genre.jeu, .demo, .programme, .systeme, .disque, .musique, .image, .video, .document].filter { g in [.jeu, .demo, .programme, .systeme].contains(g) || a.compte(.genre(g)) > 0 }.map { .genre($0) }, id: \.self) { s in ligne(s, a.compte(s)) }
            case .cata:
                entete("telecharger"); ForEach([Section.decouvrir, .tout, .kickstart] + [Genre.systeme, .disque, .jeu, .programme, .demo, .musique, .image].map { .genre($0) }, id: \.self) { s in ligne(s, { if case .genre(let g) = s, let n = a.comptes[g], n > 20 { return n }; return nil }()) }
                entete("sources"); ForEach(Appli.sourcesConnues, id: \.self) { n in let e = a.sources.first { $0.nom == n }
                    Button { a.reglages.masquees.contains(n) ? a.reglages.masquees.removeAll { $0 == n } : a.reglages.masquees.append(n); a.chercher() } label: { HStack(spacing: 9) { Circle().fill(a.reglages.masquees.contains(n) ? C.controleH : e?.etat.isEmpty == false ? C.requisT : C.ok).frame(width: 7, height: 7); Text(n).secondaire(); Spacer(); if a.majEnCours && (e == nil || e!.nombre == 0) && n != "AROS" { ProgressView().controlSize(.mini) } else if let e, e.nombre > 0 { Text(e.nombre.formatted()).police(11, chiffres: true).foregroundStyle(C.second) } }.padding(.horizontal, 10).frame(minHeight: 26).opacity(a.reglages.masquees.contains(n) ? 0.55 : 1) }.buttonStyle(Rangee(choisi: false)).help(e?.etat.isEmpty == false ? e!.etat : L("source.aide")) }
            case .astuces: entete("ast.filtre"); ForEach([("", "tout", "square.grid.2x2", C.neutre), ("*", "ast.miens", "checkmark.circle", C.pastel(.jeu)), ("C", "ast.code", "key", C.pastel(.programme)), ("L", "ast.niveaux", "number", C.pastel(.demo)), ("H", "ast.conseil", "lightbulb", C.pastel(.systeme)), ("S", "ast.solution", "map", C.pastel(.image))], id: \.0) { x in let on = a.sorteAstuce == x.0; Button { a.sorteAstuce = x.0 } label: { HStack(spacing: 8) { Tuile(symbole: x.2, couleurs: x.3, taille: 22); Text(L(x.1)).lineLimit(1).minimumScaleFactor(0.75).police(13, on ? .semibold : .regular).foregroundStyle(on ? C.titre : C.texte); Spacer(minLength: 0) }.padding(.horizontal, 8).frame(minHeight: 32) }.buttonStyle(Rangee(choisi: on)) }
            case .mach: entete("vue.mach"); ForEach(a.machines) { m in Button { a.machine = m } label: { Text(m.nom).lineLimit(1).police(13, a.machine?.id == m.id ? .semibold : .regular).foregroundStyle(a.machine?.id == m.id ? C.titre : C.texte).frame(maxWidth: .infinity, minHeight: 32, alignment: .leading).padding(.horizontal, 10) }.buttonStyle(Rangee(choisi: a.machine?.id == m.id)) }
            }
        }.padding(.horizontal, 10).padding(.vertical, 12) }.scrollIndicators(.never)
    }
    private func entete(_ c: String) -> some View { Text(L(c)).police(11, .semibold).foregroundStyle(C.second).padding(.horizontal, 10).padding(.top, c == "sources" ? 12 : 2).padding(.bottom, 5) }
    private func ligne(_ s: Section, _ n: Int?) -> some View {
        let on = a.section == s && a.rubriques.isEmpty
        return Button { a.accueil = false; if a.section == s { a.rubriques = []; a.chercher() } else { a.section = s }; if a.vue == .biblio, let t = a.titresVisibles.first { a.selectionner(t) } } label: {
            HStack(spacing: 8) { Tuile(symbole: s.symbole, couleurs: s.couleurs, taille: 22); Text(s.nom).lineLimit(1).minimumScaleFactor(0.75).police(13, on ? .semibold : .regular).foregroundStyle(on ? C.titre : C.texte); Spacer(minLength: 4); if let n { Text(n.formatted()).secondaire(11).monospacedDigit() } }.padding(.horizontal, 8).frame(minHeight: 32)
        }.buttonStyle(Rangee(choisi: on))
    }
}
extension Section {
    var nom: String { switch self { case .tout: return L("tout"); case .favoris: return L("favoris"); case .decouvrir: return L("decouvrir"); case .kickstart: return "Kickstart"; case .genre(let g): return L("genre." + g.rawValue) } }
    var symbole: String { switch self { case .tout: return "square.grid.2x2"; case .favoris: return "star"; case .decouvrir: return "safari"; case .kickstart: return "cpu"; case .genre(let g): return g.symbole } }
    var couleurs: (Color, Color) { switch self { case .tout: return C.neutre; case .favoris, .decouvrir: return C.pastel(.programme); case .kickstart: return C.pastel(.image); case .genre(let g): return C.pastel(g) } }
}
struct Entete<A: View>: View { let titre: String, detail: String; @ViewBuilder let actions: A
    var body: some View { HStack(spacing: 10) { Text(titre).lineLimit(1).police(18, .bold).foregroundStyle(C.titre).layoutPriority(1); Text(detail).lineLimit(1).secondaire(); Spacer(minLength: 8); HStack(spacing: 8) { actions }.fixedSize() }.padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 10) } }

struct Centre: View {
    @Environment(Appli.self) private var a
    var body: some View { switch a.vue { case .biblio: Biblio(); case .cata: if a.section == .decouvrir { Decouvrir() } else if a.section == .kickstart { Kickstarts() } else { Cata() }; case .astuces: EmptyView(); case .mach: Machines() } }
}
struct Bandereau: View { let fond: Color, encre: Color, titre: String, detail: String; var part: Double?; var action: (String, () -> Void)?
    var body: some View { HStack(spacing: 14) { VStack(alignment: .leading, spacing: 1) { Text(titre).police(13, .semibold); Text(detail).police(12).fixedSize(horizontal: false, vertical: true); if let part { Barre(part: part).padding(.top, 6) } }; if let action { Spacer(minLength: 0); Button(action.0, action: action.1).buttonStyle(Bouton(fond: C.surface)) } }.foregroundStyle(encre).padding(.horizontal, 14).padding(.vertical, 11).frame(maxWidth: .infinity, alignment: .leading).background(RoundedRectangle(cornerRadius: M.ligne, style: .continuous).fill(fond)).padding(.horizontal, 16).padding(.bottom, 12) } }
struct Biblio: View {
    @Environment(Appli.self) private var a
    var body: some View {
        @Bindable var a = a; let l = a.titresVisibles
        VStack(spacing: 0) {
            Entete(titre: L("vue.biblio"), detail: a.titres.isEmpty ? "" : L("n.titres", a.titres.count.formatted())) { Button(L("ajouter")) { a.feuille = .ajouter }.buttonStyle(.simple) }
            HStack(spacing: 8) {
                Champ(invite: L("chercher.mac"), texte: $a.texte)
                if !a.types.isEmpty { ChoixType() }
                Choix(actif: a.reglages.tri, valeurs: Tri.allCases.map { ($0, L("tri." + $0.rawValue)) }, largeur: 124) { a.reglages.tri = $0 }.help(L("tri"))
                HStack(spacing: 2) { ForEach(Affichage.allCases, id: \.self) { v in let on = a.reglages.affichage == v; Button { a.reglages.affichage = v } label: { Image(systemName: v.symbole).font(.system(size: 12.5, weight: .medium)).foregroundStyle(on ? C.titre : C.second).frame(width: 32, height: 26).background { if on { Capsule().fill(C.choisi) } }.contentShape(Capsule()) }.buttonStyle(.plain).help(L("aff." + v.rawValue)).accessibilityLabel(L("aff." + v.rawValue)).accessibilityAddTraits(on ? .isSelected : []) } }.padding(3).background(Capsule().fill(C.creux))
            }.padding(.horizontal, 16).padding(.bottom, 12)
            if a.disqueAbsent { Bandereau(fond: C.requisF, encre: C.requisT, titre: a.dossierPerdu ? L("dossier.perdu", a.reglages.dossier.lastPathComponent) : L("disque.absent", a.reglages.dossier.volume), detail: L(a.dossierPerdu ? "dossier.perdu.d" : "disque.absent.d"), action: (L("reessayer"), a.reessayerDisque)) }
            else if let x = a.analyse { Bandereau(fond: C.attente, encre: C.titre, titre: L("analyse"), detail: L("analyse.d", x.fait.formatted(), x.total.formatted()), part: Double(x.fait) / Double(max(1, x.total))) }
            else if let x = a.config.etat { Bandereau(fond: C.attente, encre: C.titre, titre: L("config.cours"), detail: a.config.noms.isEmpty ? L("config.pause") : L("config.cours.d", (x.fait + 1).formatted(), x.total.formatted(), a.config.noms.joined(separator: ", ")), part: Double(x.fait) / Double(max(1, x.total)), action: (L("arreter"), { a.config.arreter() })) }
            else if a.config.nouveau, let r = a.config.rapport { Bandereau(fond: C.libreF, encre: C.libreT, titre: L("config.finie"), detail: L("config.finie.d", r.prets.count, r.incertains.count + r.echecs.count), action: (L("rapport.voir"), { a.feuille = .rapport })) }
            if l.isEmpty && a.disqueAbsent { Spacer() } else if l.isEmpty { Vide(titre: L(a.titres.isEmpty ? "biblio.vide" : "rien"), detail: L(a.titres.isEmpty ? "biblio.vide.d" : "rien.d"), action: a.titres.isEmpty ? (L("decouvrir"), { a.vue = .cata }) : nil) }
            else if a.reglages.affichage == .liste { ScrollView { LazyVStack(spacing: 0) { ForEach(l) { LigneTitre(t: $0) } }.padding(.horizontal, 8).padding(.bottom, 12).opacity(a.disqueAbsent ? 0.55 : 1) } }
            else { let petit = a.reglages.affichage == .petites; ScrollView { LazyVGrid(columns: [GridItem(.adaptive(minimum: petit ? 98 : 145), spacing: petit ? 6 : 10, alignment: .top)], spacing: petit ? 6 : 10) { ForEach(Array(l.enumerated()), id: \.element.id) { i, t in CarteTitre(t: t, petit: petit).cascade(i, "\(a.section)") } }.padding(.horizontal, 16).padding(.bottom, 16).opacity(a.disqueAbsent ? 0.55 : 1) } }
        }
    }
}
struct CarteTitre: View { @Environment(Appli.self) private var a; let t: Titre; var petit = false
    var body: some View {
        Button { a.selectionner(t) } label: { VStack(alignment: .leading, spacing: 0) { Vignette(cle: t.id, genre: t.genre, titre: t); Text(t.nom).lineLimit(1).truncationMode(.tail).police(petit ? 11.5 : 13, .semibold).foregroundStyle(C.titre).padding(.top, petit ? 5 : 7).padding(.horizontal, 3); if !petit { Text([t.nomType.isEmpty ? L("un." + t.genre.rawValue) : t.nomType, t.annee.map(String.init) ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")).lineLimit(1).secondaire(11.5).padding(.horizontal, 3) } }.padding(petit ? .init(top: 5, leading: 5, bottom: 6, trailing: 5) : .init(top: 7, leading: 7, bottom: 9, trailing: 7)) }
            .buttonStyle(Rangee(choisi: a.titre?.id == t.id)).simultaneousGesture(TapGesture(count: 2).onEnded { a.lancer(t) }).help(t.nom)
            .menuTitre(t, a)
    } }
extension Titre {
    var nomType: String { type.flatMap { $0.isEmpty ? nil : L("type." + $0) } ?? "" }
    /// Description en clair : celle du catalogue, sinon une phrase bâtie sur le type, l'éditeur et l'année.
    var description_: String {
        if !resume.isEmpty { return resume.hasSuffix(".desc") ? L(resume) : resume }; guard genre == .jeu || genre == .demo else { return "" }
        let k = nomType.isEmpty ? L("un." + genre.rawValue) : genre == .jeu ? L("desc.jeu", nomType.lowercased()) : nomType
        return auteur.isEmpty && annee == nil ? "" : L("desc." + genre.rawValue + (auteur.isEmpty ? ".annee" : annee == nil ? ".auteur" : ".complet"), k, auteur, annee.map(String.init) ?? "")
    }
}
extension String { var nonVideOuNil: String? { isEmpty ? nil : self } }
extension View {
    @MainActor func menuTitre(_ t: Titre, _ a: Appli) -> some View {
            contextMenu { Button(L("lancer")) { a.lancer(t) }; Button(L(t.favori ? "favori.non" : "favori.oui")) { a.favori(t) }; Button(L("finder")) { a.montrer(t) }; Button(L("config.refaire")) { a.config.refaire(a, [t]) }.disabled(t.machine != nil || !ConfigAuto.concerne(t) || a.config.actif); Divider(); Button(L("retirer"), role: .destructive) { a.retirer(t) } }
    } }
func quand(_ d: Date) -> String { let c = Calendar.current, loc = Locale(identifier: Langue.code); if c.isDateInToday(d) { return L("aujourdhui") }; if c.isDateInYesterday(d) { return L("hier") }; if d > Date().addingTimeInterval(-6 * 86_400) { return d.formatted(.dateTime.weekday(.wide).locale(loc)).capitalized(with: loc) }; return d.formatted(.dateTime.day().month(.abbreviated).locale(loc)) }
extension URL { var volume: String { path.hasPrefix("/Volumes/") ? pathComponents.dropFirst(2).first ?? lastPathComponent : lastPathComponent } }
struct Vide: View { let titre: String, detail: String; var action: (String, () -> Void)?
    var body: some View { VStack(spacing: 6) { Text(titre).police(15, .semibold).foregroundStyle(C.titre); Text(detail).secondaire(13).multilineTextAlignment(.center); if let action { Button(action.0, action: action.1).buttonStyle(.principal).padding(.top, 10) } }.frame(maxWidth: 380, maxHeight: .infinity).padding(20) } }

struct Cata: View {
    @Environment(Appli.self) private var a; @State private var largeur: CGFloat = 800
    var body: some View {
        @Bindable var a = a
        VStack(spacing: 0) {
            Entete(titre: a.rubriques.isEmpty ? L("vue.cata") : a.nomRubrique, detail: L("cata.d")) { Button(L(a.majEnCours ? "actualise" : "actualiser")) { Task { await a.actualiser(force: true) } }.buttonStyle(.simple).disabled(a.majEnCours); Button(L("naviguer")) { a.ouvrirWeb(Navigateur.sites[0].1) }.buttonStyle(.simple) }
            let etroit = largeur < 640, filtres = HStack(spacing: 8) { if !a.types.isEmpty { ChoixType() }; Segments(choix: [(nil, L("tout")), (Droit.libre, L("droit.libre")), (.original, L("droit.requis"))], actif: a.droit, minimum: a.types.isEmpty ? 96 : 56) { a.droit = $0 }.fixedSize() }
            VStack(spacing: 8) { HStack(spacing: 8) { Champ(invite: L("chercher.titre"), texte: $a.texte); if !etroit { filtres } }; if etroit { HStack { filtres; Spacer(minLength: 0) } } }.padding(.horizontal, 16).padding(.bottom, 12)
            if a.fiches.isEmpty { if a.majEnCours && a.texte.isEmpty { VStack { Attente(titre: L("cata.charge"), detail: L("cata.charge.d"), part: -1).padding(.horizontal, 16); Spacer() } } else { Vide(titre: L("rien"), detail: L("rien.d")) } }
            else { ScrollViewReader { p in ScrollView { LazyVStack(spacing: 0) { ForEach(a.fiches) { f in LigneFiche(f: f, etroit: etroit).onAppear { if f.id == a.fiches.last?.id { a.suite() } } } }.padding(.horizontal, 8).padding(.bottom, 12) }.onChange(of: a.fiches.first?.id) { _, n in if let n { p.scrollTo(n, anchor: .top) } } } }
        }.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { largeur = $0 }
    }
}
extension Fiche {
    var origine: String { source == "mAMIGA" && !rubrique.isEmpty ? rubrique : source }
    var nomAffiche: String { titre.hasPrefix("disk.") ? L(titre) : source == "Aminet" ? Noms.propre(titre) : titre }
    var resumeAffiche: String { if resume.hasSuffix(".desc") { return L(resume) }; return resume }
    @MainActor func bouton(_ a: Appli) -> String { if id == "mamiga:disque" || a.presentes[id] != nil { return L(genre == .musique ? "ecouter" : genre == .image ? "voir" : "lancer") }; switch droit { case .page: return L("voir.page"); case .original: return L("importer"); case .libre: return url.isEmpty && id != "mamiga:disque" ? L("voir.page") : L("installer") } }
}
/// Une ligne de la bibliothèque : nom, type, éditeur, année, état.
struct LigneTitre: View { @Environment(Appli.self) private var a; let t: Titre
    var body: some View {
        Button { a.selectionner(t) } label: { HStack(spacing: 10) {
            Tuile(symbole: t.genre.symbole, couleurs: C.pastel(t.genre), taille: 24)
            Text(t.nom).lineLimit(1).police(13, .semibold).foregroundStyle(C.titre).frame(maxWidth: .infinity, alignment: .leading)
            Text(t.nomType.isEmpty ? L("un." + t.genre.rawValue) : t.nomType).lineLimit(1).secondaire().frame(width: 104, alignment: .leading)
            Text(t.auteur).lineLimit(1).secondaire().frame(width: 104, alignment: .leading)
            Text(t.annee.map(String.init) ?? "").secondaire().monospacedDigit().frame(width: 38, alignment: .trailing)
            Circle().fill(t.config.map { $0.etat == .verifie ? C.ok : $0.etat == .incertain ? C.second : C.requisT } ?? .clear).frame(width: 8, height: 8).help(t.config.map { L("cfg." + $0.etat.rawValue) } ?? "").accessibilityLabel(t.config.map { L("cfg." + $0.etat.rawValue) } ?? "")
        }.padding(.horizontal, 8).frame(minHeight: 36) }.buttonStyle(Rangee(choisi: a.titre?.id == t.id)).simultaneousGesture(TapGesture(count: 2).onEnded { a.lancer(t) }).help(t.nom).menuTitre(t, a)
    } }
/// Menu des types de la section : plates-formes, tir, dessin, musique…
struct ChoixType: View { @Environment(Appli.self) private var a
    var body: some View { Choix(actif: a.type, valeurs: [("", L("type.tous"))] + a.types.map { ($0.0, L("type." + $0.0) + " (" + $0.1.formatted() + ")") }, largeur: 136) { a.type = $0 } } }
struct LigneFiche: View {
    @Environment(Appli.self) private var a; let f: Fiche; var etroit = false
    var body: some View {
        let on = a.fiche?.id == f.id
        Button { a.choisir(f) } label: { HStack(spacing: 10) {
            Tuile(symbole: f.genre.symbole, couleurs: C.pastel(f.genre))
            VStack(alignment: .leading, spacing: 1) { Text(f.nomAffiche).lineLimit(1).police(13, .semibold).foregroundStyle(C.titre); Text([f.auteur, f.resumeAffiche].filter { !$0.isEmpty }.joined(separator: " · ")).lineLimit(1).secondaire() }.frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) { Text(f.origine).lineLimit(1).minimumScaleFactor(0.7); if f.octets > 0 { Text(Taille.texte(f.octets)).monospacedDigit() } else if f.annee > 0 { Text(String(f.annee)).monospacedDigit() } }.secondaire().frame(width: 74, alignment: .leading)
            if !etroit { Pilule(f.url.isEmpty && f.droit == .libre && f.id != "mamiga:disque" ? .page : f.droit).frame(width: 146, alignment: .leading) }
            Color.clear.frame(width: 96, height: 28)
        }.padding(.horizontal, 8).frame(minHeight: 48) }.buttonStyle(Rangee(choisi: on)).overlay(alignment: .trailing) {
            if let t = a.travaux[f.id] { Barre(part: t.part).frame(width: 96).padding(.trailing, 8) } else { Button(f.bouton(a)) { a.action(f) }.buttonStyle(Bouton(largeur: 96, hauteur: 28, fond: on ? C.surface : nil)).padding(.trailing, 8) }
        }
    }
}
struct Decouvrir: View {
    @Environment(Appli.self) private var a; @State private var choix: [Fiche] = []
    var body: some View {
        VStack(spacing: 0) {
            Entete(titre: L("decouvrir"), detail: L("decouvrir.d")) { Button(L("naviguer")) { a.ouvrirWeb(Navigateur.sites[0].1) }.buttonStyle(.simple) }
            ScrollView { VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 16) { Vignette(cle: "pack", genre: .jeu, url: choix.first?.image ?? "").frame(width: 210); VStack(alignment: .leading, spacing: 4) { Text(L("pack")).police(17, .bold).foregroundStyle(C.titre).padding(.top, 4); Text(L("pack.d")).secondaire(13).fixedSize(horizontal: false, vertical: true).padding(.bottom, 8)
                    if let p = a.pack { Attente(titre: L("pack.cours"), detail: a.packNom, part: p) } else if a.packFini || Appli.packIds.allSatisfy({ a.presentes[$0] != nil }) { HStack(spacing: 12) { Coche().foregroundStyle(C.ok); Button(L("voir.biblio")) { a.vue = .biblio }.buttonStyle(.principal) } } else { Button(L("tout.installer")) { a.installerPack() }.buttonStyle(.principal).disabled(a.disqueAbsent) } }; Spacer(minLength: 0) }.padding(12).background(RoundedRectangle(cornerRadius: M.ligne, style: .continuous).fill(C.haut)).overlay(RoundedRectangle(cornerRadius: M.ligne, style: .continuous).strokeBorder(C.filet))
                Text(L("collections")).police(12, .semibold).foregroundStyle(C.second).padding(.top, 16).padding(.bottom, 8).padding(.horizontal, 2)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) { ForEach(Array(Collection.toutes.enumerated()), id: \.offset) { i, c in Button { a.ouvrirCollection(c) } label: { HStack(spacing: 10) { Tuile(symbole: (c.genre ?? .jeu).symbole, couleurs: C.pastel(c.genre ?? .jeu)); VStack(alignment: .leading, spacing: 1) { Text(L(c.cle)).lineLimit(1).minimumScaleFactor(0.7).police(13, .semibold).foregroundStyle(C.titre); Text({ let n = a.catalogue?.compte(rubriques: c.rubriques) ?? 0; return n == 0 && a.majEnCours ? "…" : L("n.titres", n.formatted()) }()).lineLimit(1).secondaire(11.5) }; Spacer(minLength: 0) }.padding(.horizontal, 10).padding(.vertical, 9) }.buttonStyle(Rangee(choisi: false)).background(RoundedRectangle(cornerRadius: M.ligne, style: .continuous).fill(C.haut)).overlay(RoundedRectangle(cornerRadius: M.ligne, style: .continuous).strokeBorder(C.filet).allowsHitTesting(false)).cascade(i, "dec") } }
                Text(L("a.voir")).police(12, .semibold).foregroundStyle(C.second).padding(.top, 16).padding(.bottom, 4).padding(.horizontal, 2)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 10, alignment: .top)], spacing: 10) { ForEach(choix) { f in Button { a.choisir(f) } label: { VStack(alignment: .leading, spacing: 0) { Vignette(cle: f.id, genre: f.genre, url: f.image); Text(f.titre).lineLimit(1).police(13, .semibold).foregroundStyle(C.titre).padding(.top, 7).padding(.horizontal, 3); Text(f.auteur.isEmpty ? L("un." + f.genre.rawValue) : f.auteur).lineLimit(1).secondaire(11.5).padding(.horizontal, 3) }.padding(.init(top: 7, leading: 7, bottom: 9, trailing: 7)) }.buttonStyle(Rangee(choisi: a.fiche?.id == f.id)).simultaneousGesture(TapGesture(count: 2).onEnded { a.action(f) }) } }
            }.padding(.horizontal, 16).padding(.bottom, 16) }
        }.task(id: a.comptes[.demo]) { if let c = a.catalogue { choix = await Task.detached { c.chercher(.init(genre: .demo, droit: .libre), nombre: 24) }.value } }
    }
}
struct Kickstarts: View {
    @Environment(Appli.self) private var a
    var body: some View {
        VStack(spacing: 0) {
            Entete(titre: "Kickstart", detail: L("kick.d")) { Button(L("kick.ajouter")) { a.feuille = .ajouter }.buttonStyle(.simple) }
            ScrollView { VStack(spacing: 0) {
                ligne("AROS", L("kick.aros"), Pilule(L("installe"), C.libreF, C.libreT), nil, nil) {}
                ForEach(a.roms.filter { !$0.type.hasPrefix("AROS") }) { r in ligne(r.type == "INCONNUE" ? L("rom.inconnue") : r.nom, Chemin.clair(r.chemin), r.type == "INCONNUE" ? Pilule(L("rom.verifier"), C.requisF, C.requisT) : Pilule(L("reconnue"), C.libreF, C.libreT), nil, nil) {} }
                ligne("Kickstart 1.1, 1.2, 1.3", L("kick.value"), Pilule("19,95 $", C.pageF, C.pageT), nil, L("acheter")) { a.ouvrirWeb("https://www.amigaforever.com/value/") }
                ligne("Kickstart 1.0 – 3.1", L("kick.plus"), Pilule("39,95 $", C.pageF, C.pageT), nil, L("acheter")) { a.ouvrirWeb("https://www.amigaforever.com/plus/") }
                ligne("Kickstart 3.2", L("kick.32"), Pilule(L("prix.site"), C.pageF, C.pageT), nil, L("acheter")) { a.ouvrirWeb("https://www.hyperion-entertainment.com/index.php/where-to-buy/direct-downloads") }
                ligne("AmigaOS 4.1", L("kick.41"), Pilule(L("prix.site"), C.pageF, C.pageT), nil, L("acheter")) { a.ouvrirWeb("https://www.hyperion-entertainment.com/index.php/where-to-buy/direct-downloads/326-amigaos-41-final-edition-for-amigaone500-sam460") }
                ligne(L("kick.sien"), L("kick.sien.d"), Pilule(L("gratuit"), C.libreF, C.libreT), nil, L("mode.emploi")) { a.ouvrirWeb("https://aminet.net/package/util/misc/GrabKick") }
            }.padding(.horizontal, 8).padding(.bottom, 12) }
        }
    }
    private func ligne(_ t: String, _ d: String, _ p: Pilule, _ w: Travail?, _ b: String?, _ f: @escaping () -> Void) -> some View {
        HStack(spacing: 12) { Tuile(symbole: "cpu", couleurs: C.pastel(.image)); VStack(alignment: .leading, spacing: 1) { Text(t).police(13, .semibold).foregroundStyle(C.titre); Text(d).secondaire().fixedSize(horizontal: false, vertical: true) }.frame(maxWidth: .infinity, alignment: .leading); p.frame(width: 124, alignment: .leading); if let w { Barre(part: w.part).frame(width: 104) } else if let b { Button(b, action: f).buttonStyle(Bouton(largeur: 104)) } else { Color.clear.frame(width: 104, height: 30) } }.padding(.horizontal, 10).padding(.vertical, 6).frame(minHeight: 62)
    }
}
struct Machines: View {
    @Environment(Appli.self) private var a
    var body: some View { VStack(spacing: 0) {
        Entete(titre: L("vue.mach"), detail: L("mach.d")) { Button(L("mach.nouvelle")) { var m = Machine.modeles[1]; m.id = UUID().uuidString; m.nom = L("mach.mienne"); a.feuille = .machine(m) }.buttonStyle(.principal) }
        ScrollView { LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) { ForEach(Array(a.machines.enumerated()), id: \.element.id) { i, m in Button { a.machine = m } label: { VStack(alignment: .leading, spacing: 0) { VignetteMachine(machine: m); Text(m.nom).lineLimit(1).police(13, .semibold).foregroundStyle(C.titre).padding(.top, 7).padding(.horizontal, 3); Text(m.detail).lineLimit(1).secondaire(11.5).padding(.horizontal, 3) }.padding(.init(top: 7, leading: 7, bottom: 9, trailing: 7)) }.buttonStyle(Rangee(choisi: a.machine?.id == m.id)).simultaneousGesture(TapGesture(count: 2).onEnded { a.lancerMachine(m) }).cascade(i, "mach") } }.padding(.horizontal, 16).padding(.bottom, 16) }
    } }
}
struct GrilleParties: View { let l: [Sauvegarde], genre: Genre, f: (Sauvegarde) -> Void
    var body: some View { if !l.isEmpty { Text(L("parties")).police(11, .semibold).foregroundStyle(C.second).padding(.top, 14); LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible())], spacing: 8) { ForEach(l.prefix(6)) { s in Button { f(s) } label: { VStack(alignment: .leading, spacing: 3) { Capture(u: s.image, genre: genre); Text(quand(s.date) + ", " + s.date.formatted(date: .omitted, time: .shortened)).lineLimit(1).minimumScaleFactor(0.8).secondaire(11.5) }.padding(4) }.buttonStyle(Rangee(choisi: false)).help(L("reprendre")) } }.padding(.top, 6) } }
}
extension Machine {
    /// Cartes et définition du bureau, pour la fiche.
    var cartes: [(String, String)] {
        var l: [(String, String)] = []; if let accelerateur { l.append((L("accelerateur"), accelerateur)) }
        if let c = carteBranchee(bureauAros: true) { l += [(L("carte"), c.pilote == nil ? L("carte.moderne") : c.nom)] }
        return l
    }
    var detail: String { ppc ? "PowerPC 460EX, \(memoire) \(Taille.unite("M"))" : "\(cpu), " + "\(max(puces == "aga" ? 2 : 1, memoire)) \(Taille.unite("M"))" + ", " + puces.uppercased() } 
    var usage: String { ["a500", "a1200", "a1200x", "a4000", "cd32", "cd32x", "cdtv", "a600", "sam460"].contains(id) ? L("mach." + id) : L("mach.perso") } }

/// Définition et bureau, réglables sans ouvrir la feuille.
struct ReglagesBureau: View {
    @Environment(Appli.self) private var a; let m: Machine
    var body: some View { VStack(spacing: 6) {
        let choix = ChoixDepart.valeurs(m, a), bureau = m.departChoisi(a.roms, disques: a.disquesSysteme(m).map(\.id)) == "bureau"
        if choix.count > 1 { HStack { Text(L("depart")).secondaire(); Spacer(); ChoixDepart(m: m, largeur: 176) { a.enregistrer($0) } } }
        if bureau { HStack { Text(L("ecran.court")).secondaire(); Spacer(); ChoixDefinition(m: m, largeur: 176) { a.enregistrer($0) } } }
        if bureau, !m.ppc { HStack { Text(L("bureau")).secondaire(); Spacer(); ChoixBureau(m: m, largeur: 176) { a.enregistrer($0) } } }
    } }
}
/// Ce qu'ouvre « Démarrer » : le bureau fourni, le Kickstart seul, ou un Workbench du dossier.
struct ChoixDepart: View { @Environment(Appli.self) private var a; let m: Machine; var largeur: CGFloat = 210; let poser: (Machine) -> Void
    static func valeurs(_ m: Machine, _ a: Appli) -> [(String, String)] {
        if m.ppc { return [] }
        return [("bureau", L("depart.bureau"))] + (Preparation.kickstart(m, a.roms).map { [("kickstart", "Kickstart " + $0.version)] } ?? []) + a.disquesSysteme(m).prefix(30).map { ($0.id, $0.nom) }
    }
    var body: some View { Choix(actif: m.departChoisi(a.roms, disques: a.disquesSysteme(m).map(\.id)), valeurs: Self.valeurs(m, a), largeur: largeur) { var n = m; n.depart = $0; poser(n) } } }
struct ChoixDefinition: View { let m: Machine; var largeur: CGFloat = 210; let poser: (Machine) -> Void
    var body: some View { Choix(actif: m.definitionChoisie, valeurs: m.definitions.map { ($0, $0.isEmpty ? L("ecran.origine") : $0 == "ecran" ? L("ecran.mac") : $0.replacingOccurrences(of: "x", with: " × ")) }, largeur: largeur) { var n = m; n.poserDefinition($0); poser(n) } } }
struct ChoixBureau: View { let m: Machine; var largeur: CGFloat = 210; let poser: (Machine) -> Void
    var body: some View { Choix(actif: m.bureau ?? "", valeurs: [("", "Magellan"), ("beos", L("bureau.beos")), ("scalos", "Scalos"), ("wanderer", "Wanderer (AROS)")], largeur: largeur) { var n = m; n.bureau = $0.isEmpty ? nil : $0; if n.bureauColore, n.carte == "aucune" { n.carte = nil }; poser(n) } } }

struct Detail: View {
    @Environment(Appli.self) private var a
    var body: some View {
        switch a.vue {
        case .biblio: if let t = a.titre { DetailTitre(t: t) } else { Vide(titre: L("choix.vide"), detail: L("choix.vide.d")) }
        case .cata: if let f = a.fiche { DetailFiche(f: f) } else { Vide(titre: L("choix.vide"), detail: L("choix.vide.d")) }
        case .astuces: EmptyView()
        case .mach: if let m = a.machine { Fichier { VignetteMachine(machine: m); titres(m.nom, m.detail); Text(m.usage).fixedSize(horizontal: false, vertical: true).police().padding(.top, 10); infos(m.ppc ? [(L("systeme"), L(a.preparation.disqueInstalle(m) ? "ppc.disque" : "ppc.cd"))] : [("Kickstart", Preparation.kickstart(m, a.roms)?.nom ?? "AROS"), (L("vitesse"), L(m.exacte ? "vitesse.origine" : "vitesse.max"))] + m.cartes); ReglagesBureau(m: m).padding(.top, 12); GrilleParties(l: a.partiesMachine, genre: .systeme) { a.lancerMachine(m, etat: $0) } } pied: { Button { a.lancerMachine(m) } label: { Label(L("demarrer"), systemImage: "play.fill") }.buttonStyle(.large); Button(L("modifier")) { a.feuille = .machine(m) }.buttonStyle(Bouton(genre: .simple, minimum: 270)).frame(maxWidth: .infinity) } }
        }
    }
}
@ViewBuilder private func titres(_ t: String, _ s: String) -> some View { Text(t).police(17, .bold).foregroundStyle(C.titre).fixedSize(horizontal: false, vertical: true).padding(.top, 12); Text(s).secondaire().fixedSize(horizontal: false, vertical: true).padding(.top, 2) }
@ViewBuilder private func infos(_ l: [(String, String)]) -> some View {
    Rectangle().fill(C.filet).frame(height: 1).padding(.vertical, 12)
    Grid(alignment: .topLeading, horizontalSpacing: 10, verticalSpacing: 6) { ForEach(Array(l.filter { !$0.1.isEmpty }.enumerated()), id: \.offset) { _, x in GridRow { Text(x.0).lineLimit(1).minimumScaleFactor(0.6).secondaire().frame(width: 88, alignment: .leading); Text(x.1).police(12.5).fixedSize(horizontal: false, vertical: true).textSelection(.enabled) } } }
}
struct Fichier<A: View, B: View>: View { @ViewBuilder let contenu: A; @ViewBuilder let pied: B
    var body: some View { VStack(spacing: 0) { ScrollView { VStack(alignment: .leading, spacing: 0) { contenu }.padding(14).frame(maxWidth: .infinity, alignment: .leading) }; VStack(spacing: 8) { pied }.padding(.init(top: 12, leading: 14, bottom: 14, trailing: 14)).overlay(alignment: .top) { Rectangle().fill(C.filet).frame(height: 1) } } } }
struct DetailTitre: View {
    @Environment(Appli.self) private var a; let t: Titre
    var body: some View {
        Fichier {
            Vignette(cle: t.id, genre: t.genre, titre: t)
            HStack(alignment: .top) { VStack(alignment: .leading, spacing: 0) { titres(t.nom, [L("un." + t.genre.rawValue), t.auteur].filter { !$0.isEmpty }.joined(separator: " · ")) }; Spacer(minLength: 4); Button { a.favori(t) } label: { Image(systemName: t.favori ? "star.fill" : "star").font(.system(size: 15)).foregroundStyle(t.favori ? C.requisT : C.second).frame(width: 30, height: 30).contentShape(Rectangle()) }.buttonStyle(Rangee(choisi: false)).padding(.top, 8).accessibilityLabel(L(t.favori ? "favori.non" : "favori.oui")).help(L(t.favori ? "favori.non" : "favori.oui")) }
            if !t.description_.isEmpty { Text(t.description_).police().fixedSize(horizontal: false, vertical: true).padding(.top, 10) }
            infos([(L("type"), t.nomType), (L("annee"), t.annee.map(String.init) ?? ""), (L("source"), t.source), (L("taille"), Taille.texte(t.octets)), (L("disquettes"), t.nature == .disquette && t.disques.count > 1 ? "\(t.disques.count)" : ""), (L("copies"), t.copies.map { "\($0.count + 1)" } ?? ""), (L("derniere"), t.lance.map(quand) ?? ""), (L("temps"), t.secondes > 59 ? duree(t.secondes) : ""), (L("fichier"), Chemin.fichier(t.id))])
            if !t.genre.media {
                HStack { Text(L("machine")).secondaire(); Spacer(); Choix(actif: t.machine ?? "", valeurs: [("", L("auto") + " (" + a.machine(pour: { var x = t; x.machine = nil; return x }()).nom + ")")] + a.machines.map { ($0.id, $0.nom) }, largeur: 176) { a.poserMachine(t, $0.isEmpty ? nil : $0) } }.padding(.top, 12)
                if t.machine == nil, let c = t.config { HStack(alignment: .top) { Text(L("config")).secondaire(); Spacer(); VStack(alignment: .trailing, spacing: 3) { Pilule(L("cfg." + c.etat.rawValue), c.etat == .verifie ? C.libreF : c.etat == .incertain ? C.pageF : C.requisF, c.etat == .verifie ? C.libreT : c.etat == .incertain ? C.pageT : C.requisT); Text(c.motif.isEmpty ? a.reglage(t) : L("cfg." + c.motif)).secondaire(11.5).multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true) }.frame(maxWidth: 176, alignment: .trailing) }.padding(.top, 10) }
                if t.nature.archive { Button(L("programme.choisir")) { a.feuille = .programme(t) }.buttonStyle(Bouton(minimum: 272)).padding(.top, 8) }
            }
            if t.genre == .jeu, let x = a.astuces.pour(t.nom) { Button { a.sorteAstuce = ""; a.texteAstuce = ""; a.astuce = x; a.vue = .astuces } label: { Label(L("ast.voir"), systemImage: "lightbulb") }.buttonStyle(Bouton(minimum: 272)).padding(.top, 8) }
            GrilleParties(l: a.parties, genre: t.genre) { a.lancer(t, etat: $0) }
        } pied: { Button { a.lancer(t) } label: { Label(L(t.genre == .musique ? "ecouter" : t.genre == .video ? "regarder" : t.genre.media ? "voir" : "lancer"), systemImage: t.genre == .image || t.genre == .document ? "eye.fill" : "play.fill") }.buttonStyle(.large).disabled(a.disqueAbsent) }
    }
}
struct Capture: View { @Environment(Appli.self) private var a; let u: URL, genre: Genre; @State private var i: NSImage?
    var body: some View { Rectangle().fill(C.nuit).aspectRatio(4 / 3, contentMode: .fit).overlay { if let i { Image(nsImage: i).resizable().aspectRatio(4 / 3, contentMode: .fit) } }.clipShape(RoundedRectangle(cornerRadius: M.vignette)).task(id: u) { i = await a.images.locale(u.path, u) } } }
func duree(_ s: Int) -> String { s < 3600 ? "\(s / 60) min" : "\(s / 3600) h \(String(format: "%02d", s / 60 % 60))" }
struct DetailFiche: View {
    @Environment(Appli.self) private var a; let f: Fiche
    var body: some View {
        Fichier {
            Vignette(cle: f.id, genre: f.genre, url: f.image); titres(f.nomAffiche, [L("un." + f.genre.rawValue), f.auteur].filter { !$0.isEmpty }.joined(separator: " · "))
            Text(f.resumeAffiche).police().fixedSize(horizontal: false, vertical: true).textSelection(.enabled).padding(.vertical, 10)
            Pilule(f.url.isEmpty && f.droit == .libre && f.id != "mamiga:disque" ? .page : f.droit)
            infos([(L("source"), f.origine), (L("taille"), Taille.texte(f.octets)), (L("annee"), f.annee > 0 ? String(f.annee) : ""), (L("rubrique"), f.source == "Aminet" ? f.rubrique : "")])
            if let x = a.extrait[f.id], !x.isEmpty { Text(x).police(12).foregroundStyle(C.texte).fixedSize(horizontal: false, vertical: true).textSelection(.enabled).padding(.top, 12) }
            if !f.page.isEmpty, f.droit != .page { Button(L("voir.page")) { a.ouvrirWeb(f.page) }.buttonStyle(Bouton(minimum: 272)).padding(.top, 12) }
        } pied: {
            if let t = a.travaux[f.id] { Attente(titre: L("installation"), detail: L(t.etape), part: t.part) { a.annuler(f) } }
            else if let e = a.echecs[f.id] { Echec(titre: L("echec"), detail: e); HStack(spacing: 8) { if f.source == "Aminet" { Button(L("miroir")) { a.installer(f, miroir: true) }.buttonStyle(Bouton(largeur: 132, hauteur: 36)) } else { Button(L("voir.page")) { a.ouvrirWeb(f.page) }.buttonStyle(Bouton(largeur: 132, hauteur: 36)) }; Button(L("reessayer")) { a.action(f) }.buttonStyle(Bouton(genre: .principal, largeur: 132, hauteur: 36)) } }
            else { let p = a.presentes[f.id] != nil || f.id == "mamiga:disque"; Button { a.action(f) } label: { if p { Label(f.bouton(a), systemImage: "play.fill") } else { Text(f.bouton(a)) } }.buttonStyle(.large).disabled(a.disqueAbsent && f.droit != .page && f.id != "mamiga:disque") }
        }
    }
}
/// Liste déroulante native, habillée comme la maquette.
struct Choix<T: Hashable>: View { let actif: T, valeurs: [(T, String)]; var largeur: CGFloat = 210, fond = C.controle; let poser: (T) -> Void
    var body: some View { Menu { ForEach(Array(valeurs.enumerated()), id: \.offset) { _, v in Button { poser(v.0) } label: { if v.0 == actif { Label(v.1, systemImage: "checkmark") } else { Text(v.1) } } } } label: { HStack(spacing: 6) { Text(valeurs.first { $0.0 == actif }?.1 ?? "").lineLimit(1).truncationMode(.tail).police().foregroundStyle(C.texte); Spacer(minLength: 0); Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(C.second) }.padding(.horizontal, 10).frame(width: largeur).frame(minHeight: 28).background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(fond)).contentShape(Rectangle()) }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize() } }

struct Accueil: View {
    @Environment(Appli.self) private var a
    var body: some View {
        VStack(spacing: 10) {
            Text(Socle.branded(L("bienvenue"))).police(24, .bold).foregroundStyle(C.titre); Text(L("bienvenue.d")).secondaire(13).multilineTextAlignment(.center).frame(maxWidth: 460).padding(.bottom, 14)
            HStack(alignment: .top, spacing: 12) { carte(.jeu, "acc.jeu") { a.vue = .cata; a.section = .decouvrir; a.installerPack() }; carte(.systeme, "acc.aros") { a.lancerBureau() }; carte(.programme, "acc.fichiers") { a.feuille = .ajouter } }.fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 12) { VStack(alignment: .leading, spacing: 1) { Text(L("dossier")).police(); Text(a.reglages.dossier.path == Reglages.propose.path ? L("dossier.propose") : a.reglages.dossier.path).secondaire().lineLimit(2) }; Spacer(); Button(L("choisir")) { a.choisirDossier() }.buttonStyle(.simple) }.padding(.horizontal, 14).padding(.vertical, 10).frame(width: 714).panneau().padding(.top, 6)
        }.frame(maxWidth: .infinity, maxHeight: .infinity).background(C.fond)
    }
    private func carte(_ g: Genre, _ c: String, _ f: @escaping () -> Void) -> some View { Button { a.accueil = false; a.reglages.accueilVu = true; f() } label: { VStack(alignment: .leading, spacing: 2) { RoundedRectangle(cornerRadius: M.vignette).fill(C.nuit).aspectRatio(4 / 3, contentMode: .fit).overlay(Tuile(symbole: g.symbole, couleurs: C.pastel(g), taille: 64)).padding(.bottom, 8); Text(L(c)).police(13, .semibold).foregroundStyle(C.titre); Text(L(c + ".d")).secondaire().fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading) }.padding(14).frame(width: 230).frame(maxHeight: .infinity, alignment: .top) }.buttonStyle(Rangee(choisi: false, rayon: M.panneau)).panneau() }
}
struct VuePartie: View {
    static let largeurAide: CGFloat = 380
    @Bindable var p: Partie; @Environment(Appli.self) private var a; @State private var visible = true; @State private var cache: Task<Void, Never>?
    var body: some View {
        ZStack(alignment: .bottom) {
            C.nuit
            if let s = p.session { Ecran(session: s, entrees: a.entrees, rendu: a.reglages.rendu, carres: a.reglages.carres, fluide: a.reglages.fluide).padding(.top, 10).padding(.bottom, 74).padding(.trailing, p.aide ? Self.largeurAide : 0) } else { Attente(titre: L("prepare"), detail: p.nom, part: -1).frame(width: 320).frame(maxHeight: .infinity) }
            if !p.avis.isEmpty { Text(p.avis).police(12.5).foregroundStyle(C.titre).multilineTextAlignment(.center).padding(.horizontal, 14).padding(.vertical, 7).background(Capsule().fill(C.flottant)).padding(.bottom, 82) }
            HStack(spacing: 4) {
                b(L(p.pause ? "reprendre" : "pause"), p.pause) { p.basculerPause() }; if p.etats { b(L("sauvegarder"), false) { p.sauvegarder() }; b(L("rembobiner"), false) { p.rembobiner() } }; b(L("aide"), p.aide) { p.aide.toggle() }.help(L("aide.d")); b(L("reglages"), p.options) { p.options.toggle() }; b(L("quitter"), false) { p.quitter() }
            }.padding(6).background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(C.flottant).shadow(color: .black.opacity(0.35), radius: 16, y: 8)).overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(C.filet)).padding(.bottom, 14).padding(.trailing, p.aide ? Self.largeurAide : 0).disabled(p.session == nil)
            if p.aide { HStack(spacing: 0) { Spacer(); PanneauAide(p: p).frame(width: Self.largeurAide).overlay(alignment: .leading) { Rectangle().fill(C.filet).frame(width: 1) } }.transition(.move(edge: .trailing)) }
            if p.options { VStack { HStack { Spacer(); OptionsPartie(p: p) }; Spacer() }.padding(.top, 14).padding(.trailing, 16) }
        }.animation(.spring(duration: 0.3, bounce: 0), value: p.aide)
    }
    private func b(_ t: String, _ on: Bool, _ f: @escaping () -> Void) -> some View { Button(t, action: f).buttonStyle(Bouton(genre: .leger, minimum: 96)).background(RoundedRectangle(cornerRadius: M.bouton).fill(on ? C.choisi : .clear)).focusable(false) }
}
struct OptionsPartie: View {
    let p: Partie; @Environment(Appli.self) private var a
    var body: some View {
        VStack(spacing: 0) {
            l("image") { Choix(actif: a.reglages.rendu, valeurs: Rendu.allCases.map { ($0, L("rendu." + $0.rawValue)) }, largeur: 150, fond: C.controleH) { a.reglages.rendu = $0 } }
            l("plein.ecran") { Interrupteur(nom: L("plein.ecran"), actif: Fenetre.principale?.styleMask.contains(.fullScreen) == true) { _ in Fenetre.principale?.toggleFullScreen(nil) } }
            l("volume") { Slider(value: Binding(get: { a.reglages.volume }, set: { p.volume($0) }), in: 0...1).frame(width: 150).tint(C.accent) }
            l("port2") { Choix(actif: a.reglages.port2, valeurs: Commande.allCases.map { ($0, L("port." + $0.rawValue)) }, largeur: 150, fond: C.controleH) { a.reglages.port2 = $0; a.entrees.port2 = $0 } }
            if p.nbDisques > 1 { l("disquette") { Choix(actif: p.disque, valeurs: (0..<p.nbDisques).map { ($0, L("disque.n", $0 + 1)) }, largeur: 150, fond: C.controleH) { p.changerDisque($0) } } }
            if p.plan?.ppc != true { l("vitesse") { Choix(actif: p.vitesse, valeurs: [(1, L("vit.1")), (2, L("vit.2")), (4, L("vit.4")), (0, L("vit.0"))], largeur: 150, fond: C.controleH) { p.poserVitesse($0) } } }
            HStack(spacing: 8) { Button(L("capturer")) { p.capturer() }.buttonStyle(Bouton(largeur: 132, fond: C.controleH)); Button(L("redemarrer")) { p.redemarrer() }.buttonStyle(Bouton(largeur: 132, fond: C.controleH)) }.padding(.top, 10)
        }.padding(.horizontal, 14).padding(.top, 6).padding(.bottom, 14).frame(width: 300).background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(C.flottant).shadow(color: .black.opacity(0.35), radius: 16, y: 8)).overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(C.filet))
    }
    private func l<V: View>(_ c: String, @ViewBuilder _ v: () -> V) -> some View { HStack { Text(L(c)).lineLimit(1).minimumScaleFactor(0.8).police(); Spacer(); v() }.frame(minHeight: 44).overlay(alignment: .bottom) { Rectangle().fill(C.filet).frame(height: 1) } }
}
struct VueWeb: View {
    @Bindable var w: Navigateur; @Environment(Appli.self) private var a
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                rond("chevron.left", "web.retour", !w.retour) { w.vue.goBack() }; rond("chevron.right", "web.suivant", !w.suivant) { w.vue.goForward() }; rond(w.charge ? "xmark" : "arrow.clockwise", "web.recharger", false) { w.charge ? w.vue.stopLoading() : { _ = w.vue.reload() }() }
                Champ(invite: L("web.adresse"), texte: $w.adresse, hauteur: 30) { w.aller(w.adresse) }; Button(L("fermer")) { w.fermer() }.buttonStyle(.principal)
            }.padding(.horizontal, 12).padding(.vertical, 10)
            HStack(spacing: 4) { ForEach(Navigateur.sites, id: \.0) { s in let on = w.site(s.1); Button { w.aller(URL(string: s.1)!) } label: { Text(s.0).police(13, on ? .semibold : .regular).foregroundStyle(on ? C.titre : C.second).padding(.horizontal, 12).frame(minHeight: 26) }.buttonStyle(Rangee(choisi: on, rayon: 13)) }; Spacer() }.padding(.horizontal, 12).padding(.bottom, 10)
            ZStack(alignment: .top) { PageWeb(vue: w.vue).background(.white); if w.charge { GeometryReader { g in Rectangle().fill(C.accent).frame(width: g.size.width * w.avance, height: 2.5) } }; if let e = w.erreur { ZStack { C.surface; Vide(titre: L("web.erreur"), detail: e, action: (L("reessayer"), { w.aller(w.adresse) })) } } }.clipShape(RoundedRectangle(cornerRadius: M.ligne, style: .continuous)).padding(.horizontal, 12).padding(.bottom, 12)
            if let p = w.prise { Group {
                if let e = p.echec { HStack { Echec(titre: p.nom, detail: e); Button(L("fermer")) { w.prise = nil }.buttonStyle(.simple) } }
                else if p.finie { HStack(spacing: 12) { Coche(); VStack(alignment: .leading, spacing: 1) { Text(L("web.pret", p.titre?.nom ?? p.nom)).lineLimit(1).police(13, .semibold); Text(L("web.range", p.titre.map { Chemin.fichier($0.id) } ?? L("dossier"))).lineLimit(1).police(12) }; Spacer(); if let t = p.titre { Button(L("lancer")) { a.web = nil; a.vue = .biblio; a.selectionner(t); a.lancer(t) }.buttonStyle(.principal) } else { Button(L("termine")) { w.prise = nil }.buttonStyle(.principal) } }.foregroundStyle(C.libreT).padding(.horizontal, 14).padding(.vertical, 12).background(RoundedRectangle(cornerRadius: M.ligne).fill(C.libreF)) }
                else { Attente(titre: p.nom, detail: L(p.etape), part: p.part) { w.annuler() } }
            }.padding(.horizontal, 12).padding(.bottom, 12) }
        }.background(C.haut)
    }
    private func rond(_ i: String, _ n: String, _ off: Bool, _ f: @escaping () -> Void) -> some View { Button(action: f) { Image(systemName: i).font(.system(size: 12, weight: .semibold)) }.buttonStyle(Bouton(largeur: 30)).disabled(off).accessibilityLabel(L(n)).help(L(n)) }
}
