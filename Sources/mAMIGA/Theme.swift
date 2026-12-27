import AppKit
import Coeur
import SwiftUI

/// Couleurs et mesures de la maquette validée (Flat Round, arrondis doux).
enum C {
    private static func d(_ s: UInt32, _ c: UInt32) -> Color { Color(nsColor: ns(s, c)) }
    static func ns(_ s: UInt32, _ c: UInt32) -> NSColor {
        func f(_ v: UInt32) -> NSColor { NSColor(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1) }
        let a = f(s), b = f(c); return NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? a : b }
    }
    static let fond = d(0x131316, 0xece3d0), creux = d(0x0c0c0e, 0xe6dcc4), surface = d(0x1c1c1f, 0xf7f1e3), haut = d(0x232327, 0xf7f1e3), flottant = d(0x2c2c31, 0xf7f1e3)
    static let survol = d(0x2c2c31, 0xe6dbc0), choisi = d(0x35353a, 0xdbcdae), controle = d(0x2c2c31, 0xe1d6bd), controleH = d(0x38383e, 0xd8cbae), filet = d(0x303035, 0xd6c9ab)
    static let titre = d(0xf3ead8, 0x1c180e), texte = d(0xe4dccb, 0x2b2619), second = d(0xa29c90, 0x5c533d), secondChoisi = d(0xb0aa9e, 0x5c533d)
    static let accent = d(0x84c2ff, 0x0369a1), surAccent = d(0x043b73, 0xffffff), lien = d(0x6cb4ff, 0x035a87), ok = d(0x30d158, 0x276038), marque = d(0xffa29c, 0x9e2c1b)
    static let attente = d(0x4a3a14, 0xf6e3ac), alerteF = d(0x492424, 0xf2d5c8), alerteT = d(0xffc4bf, 0x6e1e12)
    static let libreF = d(0x20402a, 0xbbe7b9), libreT = d(0x98e8ac, 0x165e28), requisF = d(0x49361b, 0xf9d8a2), requisT = d(0xffcf84, 0x734804), pageF = d(0x18314c, 0xb0d0eb), pageT = d(0x84c2ff, 0x043b73)
    static let voile = Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(white: 0, alpha: 0.55) : NSColor(srgbRed: 43 / 255, green: 38 / 255, blue: 25 / 255, alpha: 0.45) })
    static let nuit = Color(red: 0x0c / 255, green: 0x0c / 255, blue: 0x0e / 255)
    static func pastel(_ g: Genre) -> (Color, Color) {
        func p(_ a: UInt32, _ b: UInt32) -> (Color, Color) { (d(a, a), d(b, b)) }
        switch g { case .systeme: return p(0x84c2ff, 0x043b73); case .disque: return p(0xaeaef2, 0x2a2967); case .jeu: return p(0x98e8ac, 0x165e28); case .programme: return p(0xffcf84, 0x734804); case .demo: return p(0xdfacf8, 0x56286d); case .musique: return p(0x98d8e3, 0x164f5a); case .image, .rom: return p(0xffa29c, 0x731f1a); case .video: return p(0xf7b0d2, 0x6d1f49); case .document: return p(0xe0d5b8, 0x4d4220) }
    }
    static let neutre = (d(0xd8d2c4, 0xd8d2c4), d(0x3a3428, 0x3a3428))
}
enum M { static let panneau: CGFloat = 8, bouton: CGFloat = 9, ligne: CGFloat = 6.8, vignette: CGFloat = 4 }

extension Genre { var symbole: String { switch self { case .systeme: return "display"; case .disque: return "internaldrive"; case .jeu: return "arcade.stick"; case .programme: return "chevron.left.forwardslash.chevron.right"; case .demo: return "water.waves"; case .musique: return "music.note"; case .image: return "photo"; case .video: return "film"; case .document: return "doc.text"; case .rom: return "cpu" } } }

private struct TexteCle: EnvironmentKey { static let defaultValue: CGFloat = 1 }
private struct LisibleCle: EnvironmentKey { static let defaultValue = false }
private struct ChoisiCle: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var echelleTexte: CGFloat { get { self[TexteCle.self] } set { self[TexteCle.self] = newValue } }
    var lisible: Bool { get { self[LisibleCle.self] } set { self[LisibleCle.self] = newValue } }
    var ligneChoisie: Bool { get { self[ChoisiCle.self] } set { self[ChoisiCle.self] = newValue } }
}
private struct Police: ViewModifier {
    @Environment(\.echelleTexte) private var e
    @Environment(\.lisible) private var l
    let taille: CGFloat, graisse: Font.Weight, chiffres: Bool
    func body(content: Content) -> some View {
        let f = l ? Font.custom("Atkinson Hyperlegible Next", fixedSize: taille * e).weight(graisse) : .system(size: taille * e, weight: graisse)
        content.font(chiffres ? f.monospacedDigit() : f)
    }
}
extension View {
    func police(_ t: CGFloat = 13, _ g: Font.Weight = .regular, chiffres: Bool = false) -> some View { modifier(Police(taille: t, graisse: g, chiffres: chiffres)) }
    func secondaire(_ t: CGFloat = 12) -> some View { modifier(Secondaire(taille: t)) }
    func panneau() -> some View { background(C.surface).clipShape(RoundedRectangle(cornerRadius: M.panneau, style: .continuous)).overlay(RoundedRectangle(cornerRadius: M.panneau, style: .continuous).strokeBorder(C.filet, lineWidth: 1).allowsHitTesting(false)) }
    /// Effet sHADEX « entrée en cascade ».
    func cascade(_ i: Int, _ page: String) -> some View { modifier(Cascade(i: i, page: page)) }
}
private struct Secondaire: ViewModifier { @Environment(\.ligneChoisie) var c; let taille: CGFloat; func body(content: Content) -> some View { content.police(taille).foregroundStyle(c ? C.secondChoisi : C.second) } }
private struct Cascade: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var calme
    let i: Int, page: String; @State private var vu = ""
    func body(content: Content) -> some View { content.opacity(calme || vu == page ? 1 : 0).offset(y: calme || vu == page ? 0 : 10).animation(calme ? nil : .timingCurve(0.2, 0.9, 0.25, 1, duration: 0.46).delay(Double(min(i, 4)) * 0.04), value: vu).onAppear { vu = page } .onChange(of: page) { _, n in var t = Transaction(); t.disablesAnimations = true; withTransaction(t) { vu = "" }; DispatchQueue.main.async { vu = n } } }
}

struct Bouton: ButtonStyle {
    enum Genre { case simple, principal, leger, large }
    var genre: Genre = .simple, largeur: CGFloat? = nil, minimum: CGFloat = 104, hauteur: CGFloat = 30, fond: Color? = nil
    @Environment(\.isEnabled) private var actif
    func makeBody(configuration c: Configuration) -> some View { Corps(c: c, s: self, actif: actif) }
    private struct Corps: View {
        let c: Configuration, s: Bouton, actif: Bool; @State private var dessus = false
        var body: some View {
            let plein = s.genre == .principal || s.genre == .large
            c.label.lineLimit(1).fixedSize(horizontal: s.largeur == nil, vertical: false).minimumScaleFactor(0.8)
                .police(s.genre == .large ? 14 : 13, s.genre == .large ? .semibold : .regular)
                .foregroundStyle(plein ? C.surAccent : C.texte)
                .padding(.horizontal, s.largeur == nil ? 14 : 6).frame(width: s.largeur).frame(minWidth: s.largeur == nil ? s.minimum : nil, maxWidth: s.genre == .large ? .infinity : nil).frame(minHeight: s.genre == .large ? 42 : s.hauteur)
                .background(RoundedRectangle(cornerRadius: M.bouton, style: .continuous).fill(plein ? C.accent : s.genre == .leger ? (dessus ? C.controleH : .clear) : dessus ? C.controleH : (s.fond ?? C.controle)))
                .brightness(plein && dessus ? 0.05 : 0).opacity(actif ? 1 : 0.45).scaleEffect(c.isPressed ? 0.97 : 1).animation(.easeOut(duration: 0.1), value: c.isPressed)
                .contentShape(Rectangle()).onHover { dessus = $0 }
        }
    }
}
extension ButtonStyle where Self == Bouton {
    static var simple: Bouton { Bouton() }
    static var principal: Bouton { Bouton(genre: .principal) }
    static var large: Bouton { Bouton(genre: .large) }
}
/// Ligne ou carte cliquable : fond au survol, fond plus marqué quand elle est choisie, jamais de contour.
struct Rangee: ButtonStyle {
    var choisi: Bool, rayon: CGFloat = M.ligne
    func makeBody(configuration c: Configuration) -> some View { Corps(c: c, choisi: choisi, rayon: rayon) }
    private struct Corps: View { let c: Configuration, choisi: Bool, rayon: CGFloat; @State private var dessus = false
        var body: some View { c.label.environment(\.ligneChoisie, choisi).background(RoundedRectangle(cornerRadius: rayon, style: .continuous).fill(choisi ? C.choisi : dessus ? C.survol : .clear)).contentShape(Rectangle()).onHover { dessus = $0 } } }
}
/// Choix segmenté ; la pastille glisse d'un choix à l'autre (effet sHADEX « pastille glissante »).
struct Segments<T: Hashable>: View {
    let choix: [(T, String)]; let actif: T; var minimum: CGFloat = 110, remplir = false; let poser: (T) -> Void
    @Namespace private var ns; @Environment(\.accessibilityReduceMotion) private var calme
    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(choix.enumerated()), id: \.offset) { _, c in
                Button { if calme { poser(c.0) } else { withAnimation(.spring(duration: 0.34, bounce: 0.15)) { poser(c.0) } } } label: {
                    Text(c.1).lineLimit(1).minimumScaleFactor(0.75).police(13, actif == c.0 ? .semibold : .regular).foregroundStyle(actif == c.0 ? C.titre : C.second)
                        .padding(.horizontal, remplir ? 4 : 12).frame(minWidth: remplir ? nil : minimum, maxWidth: remplir ? .infinity : nil, minHeight: 26)
                        .background { if actif == c.0 { Capsule().fill(C.choisi).matchedGeometryEffect(id: "p", in: ns) } }.contentShape(Capsule())
                }.buttonStyle(.plain).accessibilityAddTraits(actif == c.0 ? .isSelected : [])
            }
        }.padding(3).background(Capsule().fill(C.creux))
    }
}
struct Champ: View {
    let invite: String; @Binding var texte: String; var hauteur: CGFloat = 32, valider: () -> Void = {}
    @FocusState private var actif: Bool
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(C.second)
            TextField("", text: $texte, prompt: Text(invite).foregroundStyle(C.second)).textFieldStyle(.plain).police().foregroundStyle(C.titre).focused($actif).onSubmit(valider).accessibilityLabel(invite)
            if !texte.isEmpty { Button { texte = "" } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 12)).foregroundStyle(C.second) }.buttonStyle(.plain).accessibilityLabel(L("effacer")) }
        }.padding(.horizontal, 12).frame(minHeight: hauteur).background(Capsule().fill(C.creux)).overlay(Capsule().strokeBorder(C.lien, lineWidth: actif ? 2 : 0)).contentShape(Capsule()).onTapGesture { actif = true }
    }
}
struct Interrupteur: View { let nom: String; let actif: Bool; let poser: (Bool) -> Void
    var body: some View { Button { poser(!actif) } label: { Capsule().fill(actif ? Color(red: 0x2f / 255, green: 0x9e / 255, blue: 0x4b / 255) : C.controleH).frame(width: 38, height: 22).overlay(alignment: actif ? .trailing : .leading) { Circle().fill(Color(red: 0xf3 / 255, green: 0xea / 255, blue: 0xd8 / 255)).frame(width: 18, height: 18).padding(2) }.animation(.easeOut(duration: 0.15), value: actif) }.buttonStyle(.plain).accessibilityLabel(nom).accessibilityValue(actif ? "1" : "0").accessibilityAddTraits(.isToggle) } }
struct Barre: View { let part: Double; var couleur = C.accent; @State private var va = false; @Environment(\.accessibilityReduceMotion) private var calme
    var body: some View { GeometryReader { g in Capsule().fill(couleur).frame(width: part < 0 ? (calme ? g.size.width : g.size.width * 0.4) : max(4, g.size.width * min(1, part))).opacity(part < 0 && calme ? 0.5 : 1).offset(x: part < 0 && !calme ? (va ? g.size.width : -g.size.width * 0.4) : 0).animation(part < 0 && !calme ? .easeInOut(duration: 1.3).repeatForever(autoreverses: false) : .linear(duration: 0.15), value: part < 0 ? (va ? 1.0 : 0.0) : part) }.frame(height: 6).background(C.creux).clipShape(Capsule()).onAppear { va = true } } }
struct Attente: View { let titre: String, detail: String, part: Double; var annuler: (() -> Void)?
    var body: some View { VStack(alignment: .leading, spacing: 2) { HStack { VStack(alignment: .leading, spacing: 1) { Text(titre).police(13, .semibold).foregroundStyle(C.titre); Text(detail).police(12).foregroundStyle(C.texte) }; Spacer(minLength: 8); if let annuler { Button(L("annuler"), action: annuler).buttonStyle(Bouton(minimum: 84, hauteur: 26, fond: C.surface)) } }; Barre(part: part).padding(.top, 6) }.padding(.horizontal, 12).padding(.vertical, 10).background(RoundedRectangle(cornerRadius: M.ligne, style: .continuous).fill(C.attente)) } }
struct Echec: View { let titre: String, detail: String; var body: some View { VStack(alignment: .leading, spacing: 1) { Text(titre).police(13, .semibold); Text(detail).police(12).fixedSize(horizontal: false, vertical: true) }.foregroundStyle(C.alerteT).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 10).background(RoundedRectangle(cornerRadius: M.ligne, style: .continuous).fill(C.alerteF)) } }
struct Pilule: View { let texte: String, fond: Color, encre: Color
    init(_ d: Droit) { switch d { case .libre: texte = L("droit.libre"); fond = C.libreF; encre = C.libreT; case .original: texte = L("droit.original"); fond = C.requisF; encre = C.requisT; case .page: texte = L("droit.page"); fond = C.pageF; encre = C.pageT } }
    init(_ t: String, _ f: Color, _ e: Color) { texte = t; fond = f; encre = e }
    var body: some View { Text(texte).lineLimit(1).minimumScaleFactor(0.7).police(11.5, .semibold).foregroundStyle(encre).padding(.horizontal, 9).frame(minHeight: 22).background(Capsule().fill(fond)) } }
struct Tuile: View { let symbole: String, couleurs: (Color, Color); var taille: CGFloat = 32
    var body: some View { RoundedRectangle(cornerRadius: taille * 0.27, style: .continuous).fill(couleurs.0).frame(width: taille, height: taille).overlay(Image(systemName: symbole).font(.system(size: taille * 0.45, weight: .medium)).foregroundStyle(couleurs.1)) } }
/// Coche qui se dessine une fois (effet sHADEX « coche dessinée »).
struct Coche: View { @State private var a = 0.0; @Environment(\.accessibilityReduceMotion) private var calme
    struct Trait: Shape { func path(in r: CGRect) -> Path { var p = Path(); p.move(to: CGPoint(x: r.width * 0.31, y: r.height * 0.52)); p.addLine(to: CGPoint(x: r.width * 0.44, y: r.height * 0.65)); p.addLine(to: CGPoint(x: r.width * 0.69, y: r.height * 0.36)); return p } }
    var body: some View { ZStack { Circle().inset(by: 2).trim(to: min(1, a * 2)).stroke(style: .init(lineWidth: 2, lineCap: .round)).rotationEffect(.degrees(-90)).opacity(0.5); Trait().trim(to: max(0, a * 2 - 1)).stroke(style: .init(lineWidth: 2.2, lineCap: .round, lineJoin: .round)) }.frame(width: 26, height: 26).onAppear { if calme { a = 1 } else { withAnimation(.easeOut(duration: 0.65)) { a = 1 } } }.accessibilityHidden(true) } }
/// Vignette au format 4:3 : image réelle si elle existe, sinon pastille du genre.
struct Vignette: View {
    @Environment(Appli.self) private var a
    let cle: String, genre: Genre; var titre: Titre?; var url = ""; @State private var image: NSImage?
    var body: some View {
        Rectangle().fill(C.nuit).aspectRatio(4 / 3, contentMode: .fit)
            .overlay { if let i = image { Image(nsImage: i).resizable().interpolation(.high).aspectRatio(contentMode: .fit) } else { GeometryReader { g in Tuile(symbole: genre.symbole, couleurs: C.pastel(genre), taille: min(56, g.size.height * 0.42)).position(x: g.size.width / 2, y: g.size.height / 2) } } }
            .clipShape(RoundedRectangle(cornerRadius: M.vignette, style: .continuous))
            .task(id: cle + url + "\(titre?.secondes ?? 0)") { let i: NSImage?; if let t = titre { i = await a.images.titre(t, racine: a.reglages.dossier) } else { i = url.isEmpty ? nil : await a.images.distante(url) }; if !Task.isCancelled { image = i } }.accessibilityHidden(true)
    }
}
