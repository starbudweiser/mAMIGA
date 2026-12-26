import AppKit
import Coeur
import SwiftUI

extension Astuce {
    static let familles = [("C", "ast.code"), ("L", "ast.niveaux"), ("H", "ast.conseil"), ("S", "ast.solution")]
    var etiquettes: String { Self.familles.filter { sortes.contains($0.0) }.map { L($0.1) }.joined(separator: " · ") }
}
/// Page « Astuces » : recherche à gauche, lecture à droite.
struct AstucesVue: View {
    @Environment(Appli.self) private var a; @State private var l: [Astuce] = []
    var body: some View {
        @Bindable var a = a
        HStack(spacing: 8) {
            VStack(spacing: 0) {
                Entete(titre: L("vue.astuces"), detail: L("n.jeux", l.count.formatted())) { EmptyView() }
                Champ(invite: L("ast.chercher"), texte: $a.texteAstuce).padding(.horizontal, 16).padding(.bottom, 10)
                if l.isEmpty { Vide(titre: L("rien"), detail: L("ast.rien.d")) } else { ScrollViewReader { p in ScrollView { LazyVStack(spacing: 2) { ForEach(l) { x in Button { a.astuce = x } label: {
                    HStack { VStack(alignment: .leading, spacing: 1) { Text(x.nom).lineLimit(1).police(13, .semibold).foregroundStyle(C.titre); Text(x.etiquettes).lineLimit(1).secondaire(11.5) }; Spacer(minLength: 0) }.padding(.horizontal, 10).frame(minHeight: 46)
                }.buttonStyle(Rangee(choisi: a.astuce?.id == x.id)) } }.padding(.horizontal, 8).padding(.bottom, 12) }.onChange(of: l.first?.id) { _, n in if let n { p.scrollTo(n, anchor: .top) } } } }
            }.frame(width: 330).panneau()
            Group { if let x = a.astuce { LectureAstuce(x: x, large: true) } else { Vide(titre: L("ast.choisir"), detail: L("ast.choisir.d")) } }.frame(maxWidth: .infinity, maxHeight: .infinity).panneau()
        }
        .task(id: a.texteAstuce + "|" + a.sorteAstuce + "|\(a.titres.count)") {
            let t = a.texteAstuce, s = a.sorteAstuce, b = a.astuces, noms = s == "*" ? a.titres.filter { $0.genre == .jeu }.map(\.nom) : []
            if !t.isEmpty { try? await Task.sleep(for: .milliseconds(120)) }; if Task.isCancelled { return }
            let r = await Task.detached(priority: .userInitiated) { () -> [Astuce] in let x = b.chercher(t, sorte: s == "*" ? "" : s); if s != "*" { return x }; let ids = Set(noms.compactMap { b.pour($0)?.id }); return x.filter { ids.contains($0.id) } }.value
            if Task.isCancelled { return }; l = r; if a.astuce == nil || !r.contains(where: { $0.id == a.astuce?.id }) { a.astuce = r.first }
        }
    }
}
/// Texte d'une astuce, en français ou en anglais.
struct LectureAstuce: View {
    @Environment(Appli.self) private var a; let x: Astuce; var large = false
    var body: some View {
        let fr = a.reglages.astucesFr && !x.fr.isEmpty
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) { Text(x.nom).police(large ? 18 : 16, .bold).foregroundStyle(C.titre).fixedSize(horizontal: false, vertical: true); Text(x.etiquettes).secondaire() }
                Spacer(minLength: 0)
                if !x.fr.isEmpty { Segments(choix: [(true, "FR"), (false, "EN")], actif: fr, minimum: 40) { a.reglages.astucesChoix = $0 }.fixedSize() }
            }.padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 10)
            Rectangle().fill(C.filet).frame(height: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array((fr ? x.fr : x.en).components(separatedBy: "\n\n").enumerated()), id: \.offset) { _, p in paragraphe(p) }
                    Text(L(fr ? "ast.source.fr" : "ast.source")).secondaire(11.5).padding(.top, 8)
                }.frame(maxWidth: large ? 720 : .infinity, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading).padding(16)
            }.id("\(x.id)\(fr)")
        }
    }
    /// Les listes alignées et les plans gardent leurs colonnes ; le reste coule selon la largeur.
    private func paragraphe(_ p: String) -> some View {
        let l = p.components(separatedBy: "\n"), colonnes = l.count > 1 && l.contains { $0.range(of: #"\S {3,}\S|^ {6,}\S|[|+]--|--[|+]"#, options: .regularExpression) != nil }
        let courtes = l.count > 1 && l.filter { $0.count < 46 }.count > l.count / 2 || l.contains { $0.range(of: #"^\s*([*\-•]\s|\d+[.):]\s|<[^>]{1,24}>|\w+\s*=\s)"#, options: .regularExpression) != nil }
        return Group {
            if colonnes { ScrollView(.horizontal, showsIndicators: false) { Text(p).font(.system(size: 12.5 * a.reglages.texte, design: .monospaced)) } }
            else { Text(courtes ? p : l.map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: " ")).police(large ? 14 : 13.5).lineSpacing(3).fixedSize(horizontal: false, vertical: true) }
        }.foregroundStyle(C.texte).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
    }
}
/// Aide pendant une partie : l'astuce du jeu en cours s'ouvre seule, une recherche mène aux autres.
struct PanneauAide: View {
    let p: Partie; @Environment(Appli.self) private var a; @State private var texte = ""; @State private var choix: Astuce?; @State private var l: [Astuce] = []
    var body: some View {
        let propre = p.titre.flatMap { a.astuces.pour($0.nom) }, x = choix ?? propre
        VStack(spacing: 0) {
            HStack(spacing: 8) { Champ(invite: L("ast.chercher"), texte: $texte); Button { p.aide = false } label: { Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(C.second).frame(width: 30, height: 30).contentShape(Rectangle()) }.buttonStyle(Rangee(choisi: false)).accessibilityLabel(L("fermer")).help(L("fermer")) }.padding(12)
            if texte.isEmpty {
                if let x { if choix != nil, let propre, propre.id != x.id { Button(L("ast.retour", propre.nom)) { choix = nil }.buttonStyle(Bouton(minimum: 200)).padding(.bottom, 4) }; LectureAstuce(x: x) } else { Vide(titre: L("ast.aucune"), detail: L("ast.aucune.d", p.nom)) }
            } else if l.isEmpty { Vide(titre: L("rien"), detail: L("ast.rien.d")) } else {
                ScrollView { LazyVStack(spacing: 2) { ForEach(l.prefix(200)) { x in Button { choix = x; texte = "" } label: { HStack { VStack(alignment: .leading, spacing: 1) { Text(x.nom).lineLimit(1).police(13, .semibold).foregroundStyle(C.titre); Text(x.etiquettes).lineLimit(1).secondaire(11.5) }; Spacer(minLength: 0) }.padding(.horizontal, 10).frame(minHeight: 44) }.buttonStyle(Rangee(choisi: false)) } }.padding(.horizontal, 8).padding(.bottom, 12) }
            }
        }.background(C.surface).task(id: texte) { let t = texte, b = a.astuces; guard !t.isEmpty else { return }; try? await Task.sleep(for: .milliseconds(120)); if Task.isCancelled { return }; let r = await Task.detached { b.chercher(t) }.value; if !Task.isCancelled { l = r } }
    }
}
