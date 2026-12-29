import Coeur
import SwiftUI

/// Premier écran : comment marche mAMIGA, le choix du dossier, l'analyse, puis de quoi jouer.
struct Accueil: View {
    @Environment(Appli.self) private var a
    @Environment(\.echelleTexte) private var echelle
    private var largeur: CGFloat { 820 }
    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { g in ScrollView { Group { switch a.etape { case .presentation: presentation; case .analyse: analyse; case .pret: pret } }.frame(maxWidth: largeur).padding(.horizontal, 24).padding(.vertical, 20).frame(maxWidth: .infinity, minHeight: g.size.height) }.scrollBounceBehavior(.basedOnSize) }
            pied
        }.frame(maxWidth: .infinity, maxHeight: .infinity).background(C.fond).animation(.easeOut(duration: 0.2), value: a.etape)
    }

    // MARK: Présentation
    private static let atouts: [(String, String, Genre)] = [("wand.and.stars", "regle", .jeu), ("checkmark.circle", "essai", .systeme), ("cpu", "rom", .programme), ("square.and.arrow.down", "cata", .demo), ("lightbulb", "astuces", .image), ("display", "machines", .disque)]
    private var presentation: some View {
        VStack(spacing: 18) {
            titres("bienvenue", L("bienvenue.d"))
            HStack(alignment: .top, spacing: 12) { ForEach(1...3, id: \.self) { i in etape(i) } }.fixedSize(horizontal: false, vertical: true)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0, alignment: .top), count: echelle > 1.2 ? 2 : 3), spacing: 0) {
                ForEach(Array(Self.atouts.enumerated()), id: \.offset) { i, x in
                    HStack(alignment: .top, spacing: 11) { Tuile(symbole: x.0, couleurs: C.pastel(x.2), taille: 32); VStack(alignment: .leading, spacing: 2) { Text(L("atout." + x.1)).police(13, .semibold).foregroundStyle(C.titre); Text(L("atout." + x.1 + ".d")).secondaire() }.fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0) }.padding(14).cascade(i, "accueil")
                }
            }.panneau()
        }
    }
    private func etape(_ i: Int) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Text("\(i)").police(15, .bold).foregroundStyle(C.surAccent).frame(width: 28, height: 28).background(Circle().fill(C.accent))
            VStack(alignment: .leading, spacing: 2) { Text(L("etape.\(i)")).police(14, .semibold).foregroundStyle(C.titre); Text(L("etape.\(i).d")).secondaire() }.fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0)
        }.padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).panneau()
    }

    // MARK: Analyse
    private var analyse: some View {
        VStack(spacing: 18) {
            titres("guide.analyse", L("guide.analyse.d"))
            Group {
                if let p = a.pack { Attente(titre: L("pack.cours"), detail: a.packNom, part: p) }
                else if let (f, t) = a.analyse { Attente(titre: L("analyse"), detail: L("analyse.d", f.formatted(), t.formatted()), part: Double(f) / Double(max(1, t))) }
                else { Attente(titre: L("analyse"), detail: a.reglages.dossier.lastPathComponent, part: -1) }
            }.frame(maxWidth: 520)
        }
    }

    // MARK: Résultat
    private var pret: some View {
        VStack(spacing: 18) {
            if a.titres.isEmpty { titres("guide.vide", L("guide.vide.d")) }
            else {
                titres("guide.pret", L("guide.pret.d", a.titres.count.formatted()))
                HStack(spacing: 8) { ForEach([Genre.jeu, .demo, .programme, .systeme].filter { a.compte(.genre($0)) > 0 }, id: \.self) { g in chiffre(a.compte(.genre(g)), L("genre." + g.rawValue), C.pastel(g)).frame(maxWidth: (largeur - 24) / 4) } }
                let l = a.propositions
                VStack(alignment: .leading, spacing: 10) {
                    Text(L("guide.essaie")).police(13, .semibold).foregroundStyle(C.titre)
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(l) { t in carte(t) }
                        if l.count < 3, a.config.actif { Attente(titre: L("guide.cherche"), detail: L("guide.cherche.d"), part: -1).frame(maxWidth: .infinity) }
                    }
                    if l.isEmpty, !a.config.actif { Text(L("guide.rien")).secondaire(13) }
                }.frame(maxWidth: .infinity, alignment: .leading)
                if a.config.actif { note(C.pageF, C.pageT, L("guide.fond"), L("guide.fond.d")) }
                if kickstarts == 0 { note(C.requisF, C.requisT, L("guide.aros"), L("guide.aros.d"), (L("guide.kickstart"), { a.accueil = false; a.vue = .cata; a.section = .kickstart })) }
            }
        }
    }
    private var kickstarts: Int { a.roms.filter { $0.type != "INCONNUE" && !$0.type.hasPrefix("AROS") }.count }
    private func chiffre(_ n: Int, _ t: String, _ c: (Color, Color)) -> some View { VStack(spacing: 1) { Text(n.formatted()).police(20, .bold, chiffres: true); Text(t).police(12) }.foregroundStyle(c.1).padding(.vertical, 9).frame(maxWidth: .infinity).background(RoundedRectangle(cornerRadius: M.ligne, style: .continuous).fill(c.0)) }
    private func note(_ f: Color, _ e: Color, _ t: String, _ d: String, _ b: (String, () -> Void)? = nil) -> some View {
        HStack(spacing: 14) { VStack(alignment: .leading, spacing: 1) { Text(t).police(13, .semibold); Text(d).police(12).fixedSize(horizontal: false, vertical: true) }; Spacer(minLength: 0); if let b { Button(b.0, action: b.1).buttonStyle(Bouton(fond: C.surface)) } }.foregroundStyle(e).padding(.horizontal, 14).padding(.vertical, 11).background(RoundedRectangle(cornerRadius: M.ligne, style: .continuous).fill(f))
    }
    private func carte(_ t: Titre) -> some View {
        Button { a.accueil = false; a.selectionner(t); a.lancer(t) } label: {
            VStack(alignment: .leading, spacing: 2) { Vignette(cle: t.id, genre: t.genre, titre: t).padding(.bottom, 6); Text(t.nom).lineLimit(1).police(13, .semibold).foregroundStyle(C.titre); Text([t.auteur, t.annee.map(String.init) ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")).lineLimit(1).secondaire() }.padding(10).frame(maxWidth: .infinity, alignment: .leading)
        }.buttonStyle(Rangee(choisi: false, rayon: M.panneau)).panneau().frame(maxWidth: (largeur - 24) / 3).help(L("etape.3"))
    }

    // MARK: Boutons
    private var connu: Bool { a.reglages.accueilVu && !a.disqueAbsent && FileManager.default.fileExists(atPath: a.reglages.dossier.path) }
    private var pied: some View {
        HStack(spacing: 10) {
            switch a.etape {
            case .presentation:
                Text(connu ? L("guide.dossier", a.reglages.dossier.lastPathComponent) : L("guide.sansrisque")).secondaire().lineLimit(2)
                Spacer(minLength: 8)
                if connu { Button(L("guide.autre")) { a.choisirDossierGuide() }.buttonStyle(.simple); Button(L("guide.lancer")) { a.guider(nil) }.buttonStyle(.principal).keyboardShortcut(.defaultAction) }
                else { Button(L("guide.sans")) { a.guider(nil, pack: true) }.buttonStyle(.simple); Button(L("guide.choisir")) { a.choisirDossierGuide() }.buttonStyle(.principal).keyboardShortcut(.defaultAction) }
            case .analyse: Text(L("guide.sansrisque")).secondaire(); Spacer(minLength: 8)
            case .pret:
                Spacer(minLength: 8)
                if a.titres.isEmpty { Button(L("guide.autre")) { a.choisirDossierGuide() }.buttonStyle(.simple); Button(L("guide.pack")) { a.guider(nil, pack: true) }.buttonStyle(.principal).keyboardShortcut(.defaultAction) }
                else { Button(L("guide.biblio")) { a.accueil = false; a.vue = .biblio; a.section = .tout }.buttonStyle(.principal).keyboardShortcut(.defaultAction) }
            }
        }.padding(.horizontal, 24).frame(maxWidth: largeur + 48).frame(minHeight: 60).frame(maxWidth: .infinity).background(C.haut).overlay(alignment: .top) { Rectangle().fill(C.filet).frame(height: 1) }
    }
    private func titres(_ c: String, _ d: String) -> some View { VStack(spacing: 4) { Text(Socle.branded(L(c))).police(24, .bold).foregroundStyle(C.titre); Text(d).secondaire(13) }.multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 600) }
}
