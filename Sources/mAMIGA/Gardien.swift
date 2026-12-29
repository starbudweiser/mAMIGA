import Coeur
import Foundation
import Partage

/// Veille sur une partie : change la disquette que le jeu réclame, et essaie un autre réglage quand un titre ne démarre pas.
@MainActor final class Gardien {
    private unowned let p: Partie
    private var dernier: Regard?, lu: Regard?, figes = 0, sombre = 0, occupe = false, dites = Set<String>(), volumes: [String]?
    /// Images différentes vues depuis le lancement : au-delà d'une douzaine, le titre vit.
    private(set) var changements = 0
    init(_ p: Partie) { self.p = p }
    /// Après trois minutes, ou une fois le jeu en route, un écran noir n'est plus un échec de démarrage.
    private var debut: Bool { p.secondes < 180 && !p.reprise }
    var reussi: Bool { changements >= 12 && p.secondes >= 40 }

    func tour() {
        guard let s = p.session, let t = p.titre, !p.pause, p.plan?.ppc != true, let r = s.regard() else { return }
        sombre = r.vide ? sombre + 1 : 0
        // Un texte qui clignote ou un curseur ne compte pas comme un mouvement.
        if let d = dernier, d.ecart(r) < 0.015 { figes += 1 } else { figes = 0; if !r.vide, !r.invite, !r.erreur { changements += 1 } }
        dernier = r
        if debut, sombre >= 45, changements < 4, !s.sonore() { return p.echouer("noir") }
        if debut, t.nature.archive || t.nature == .programme, r.invite, figes >= 15, changements < 6 { return p.echouer("invite") }
        // Un écran presque noir est relu toutes les quatre secondes s'il porte un texte ; un écran dessiné, seulement quand il change.
        let neuf = r.vide ? sombre % 4 == 3 && s.trace() : lu.map { $0.ecart(r) > 0.004 } ?? true
        guard figes >= 2, neuf, !occupe, p.nbDisques > 1 || debut, let i = s.image() else { return }
        occupe = true; lu = r
        Task { [weak self] in let m = await Lecteur.message(i); self?.occupe = false; if let m { self?.traiter(m) } }
    }
    private func traiter(_ m: Message) {
        guard p.session != nil, let t = p.titre else { return }
        if volumes == nil { volumes = p.appli.preparation.volumes(t) }
        if let n = Configurateur.numero(m, volumes ?? [], Preparation.numeros(t)) {
            if n >= 1, n <= p.nbDisques { if n - 1 != p.disque { p.changerDisque(n - 1); lu = nil } } else if p.nbDisques > 0 { une("garde.manque", n) }
            return
        }
        switch m {
        case .disque, .volume: break
        case .protection: une("garde.protection")
        case .bureau: une("garde.icone")
        default: if debut, m != .repos || figes >= 4 { p.echouer(m.motif, m) } else if m == .repos { lu = nil } else { une("cfg." + m.motif) }
        }
    }
    private func une(_ c: String, _ n: Int? = nil) { if dites.insert(c + "\(n ?? 0)").inserted { p.dire(n.map { L(c, $0) } ?? L(c)) } }
}
