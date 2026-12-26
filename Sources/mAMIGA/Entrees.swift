import AppKit
import GameController
import Partage

enum Commande: String, CaseIterable { case auto, manette, fleches, souris }

/// Clavier, souris et manettes vers l'Amiga.
@MainActor final class Entrees {
    private weak var session: Session?
    private(set) var captive = false
    var surCapture: (Bool) -> Void = { _ in }
    var port2: Commande = .auto { didSet { relacher() } }
    var rafale = false
    private var fleches: UInt32 = 0, horloge: Timer?, alterne = false, enfoncees = Set<UInt16>(), boutons: UInt32 = 0
    private var suite: () -> Void = {}, reste = CGPoint.zero
    var surRembobiner: () -> Void { get { suite } set { suite = newValue } }
    // Bits RETRO_DEVICE_ID_JOYPAD : B 0, Y 1, Select 2, Start 3, haut 4, bas 5, gauche 6, droite 7, A 8, X 9, L 10, R 11
    private static let sens: [UInt16: UInt32] = [126: 1 << 4, 125: 1 << 5, 123: 1 << 6, 124: 1 << 7]
    /// Position physique des touches Mac → codes RETROK (clavier américain, comme l'attend le moteur).
    static let codes: [UInt16: UInt32] = [
        0: 97, 11: 98, 8: 99, 2: 100, 14: 101, 3: 102, 5: 103, 4: 104, 34: 105, 38: 106, 40: 107, 37: 108, 46: 109, 45: 110, 31: 111, 35: 112, 12: 113, 15: 114, 1: 115, 17: 116, 32: 117, 9: 118, 13: 119, 7: 120, 16: 121, 6: 122,
        29: 48, 18: 49, 19: 50, 20: 51, 21: 52, 23: 53, 22: 54, 26: 55, 28: 56, 25: 57,
        36: 13, 48: 9, 49: 32, 51: 8, 53: 27, 117: 127, 27: 45, 24: 61, 33: 91, 30: 93, 42: 92, 41: 59, 39: 39, 43: 44, 47: 46, 44: 47, 50: 96, 10: 60,
        126: 273, 125: 274, 124: 275, 123: 276, 114: 277, 115: 278, 119: 279, 116: 280, 121: 281,
        122: 282, 120: 283, 99: 284, 118: 285, 96: 286, 97: 287, 98: 288, 100: 289, 101: 290, 109: 291,
        82: 256, 83: 257, 84: 258, 85: 259, 86: 260, 87: 261, 88: 262, 89: 263, 91: 264, 92: 265, 65: 266, 75: 267, 67: 268, 78: 269, 69: 270, 76: 271]
    private static let modifs: [UInt16: (UInt32, NSEvent.ModifierFlags)] = [56: (304, .shift), 60: (303, .shift), 59: (306, .control), 62: (305, .control), 58: (308, .option), 61: (307, .option), 57: (301, .capsLock)]

    func brancher(_ s: Session) {
        session = s; relacher(); horloge?.invalidate()
        let t = Timer(timeInterval: 1 / 100, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.manettes() } }
        t.tolerance = 0.001; RunLoop.main.add(t, forMode: .common); horloge = t
        GCController.shouldMonitorBackgroundEvents = false
    }
    func debrancher() { horloge?.invalidate(); horloge = nil; liberer(); relacher(); session = nil }
    func relacher() { fleches = 0; boutons = 0; enfoncees = []; if let p = session?.partage { partage_relacher(p) } }

    private var joue: Bool { port2 == .fleches || port2 == .auto && GCController.controllers().isEmpty }
    func touche(_ c: UInt16, _ bas: Bool) {
        guard let p = session?.partage else { return }
        if bas { enfoncees.insert(c) } else { enfoncees.remove(c) }
        if joue, let b = Self.sens[c] { if bas { fleches |= b } else { fleches &= ~b }; return }
        if let k = Self.codes[c] { partage_touche(p, k, bas) }
    }
    func modificateurs(_ e: NSEvent) {
        if captive, e.modifierFlags.contains([.control, .option]) { liberer(); relacher(); return }     // ⌃⌥ rend la souris au Mac
        guard let p = session?.partage else { return }
        if e.keyCode == 54 || e.keyCode == 55 { return }                   // ⌘ reste au Mac
        guard let (k, f) = Self.modifs[e.keyCode] else { return }
        let bas = e.keyCode == 57 ? true : e.modifierFlags.contains(f) && !enfoncees.contains(e.keyCode)
        if bas { enfoncees.insert(e.keyCode) } else { enfoncees.remove(e.keyCode) }
        if joue, [59, 62, 58, 61].contains(e.keyCode) { let b: UInt32 = [59, 62].contains(e.keyCode) ? 1 : 1 << 8; if bas { fleches |= b } else { fleches &= ~b }; return }  // ⌃ et ⌥ : boutons 1 et 2
        partage_touche(p, k, bas)
        if e.keyCode == 57 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in if let p = self?.session?.partage { partage_touche(p, k, false) } } }
    }
    func capturer(_ v: NSView) {
        guard !captive, session != nil, let w = v.window else { return }
        captive = true; let r = w.convertToScreen(v.convert(v.bounds, to: nil)), h = NSScreen.screens.first?.frame.height ?? 0
        CGWarpMouseCursorPosition(CGPoint(x: r.midX, y: h - r.midY)); CGAssociateMouseAndMouseCursorPosition(0); NSCursor.hide(); surCapture(true)
    }
    func liberer() { guard captive else { return }; captive = false; CGAssociateMouseAndMouseCursorPosition(1); NSCursor.unhide(); bouton(1, false); bouton(2, false); surCapture(false) }
    func bouger(_ e: NSEvent) { if captive { glisser(e.deltaX, e.deltaY) } }
    /// Les fractions de point s'ajoutent d'un événement au suivant : un geste lent n'est plus perdu.
    func glisser(_ x: CGFloat, _ y: CGFloat) {
        guard let p = session?.partage else { return }
        reste.x += x; reste.y += y; let dx = reste.x.rounded(.towardZero), dy = reste.y.rounded(.towardZero); reste.x -= dx; reste.y -= dy
        if dx != 0 || dy != 0 { partage_souris(p, Int32(clamping: Int(dx)), Int32(clamping: Int(dy))) }
    }
    func bouton(_ b: UInt32, _ bas: Bool) { if bas { boutons |= b } else { boutons &= ~b }; if let p = session?.partage { partage_poser_souris_boutons(p, boutons) } }

    private func manettes() {
        guard let p = session?.partage else { return }
        var ports: [UInt32] = [0, 0]
        if port2 != .fleches && port2 != .souris {
            for (i, c) in GCController.controllers().prefix(2).enumerated() {
                guard let g = c.extendedGamepad else { continue }
                var b: UInt32 = 0
                func m(_ x: GCControllerButtonInput?, _ k: UInt32) { if x?.isPressed == true { b |= 1 << k } }
                m(g.buttonA, 0); m(g.buttonB, 8); m(g.buttonX, 1); m(g.buttonY, 9); m(g.rightShoulder, 11); m(g.buttonMenu, 3); m(g.buttonOptions, 2)
                m(g.dpad.up, 4); m(g.dpad.down, 5); m(g.dpad.left, 6); m(g.dpad.right, 7)
                let x = g.leftThumbstick.xAxis.value, y = g.leftThumbstick.yAxis.value
                if y > 0.45 { b |= 1 << 4 }; if y < -0.45 { b |= 1 << 5 }; if x < -0.45 { b |= 1 << 6 }; if x > 0.45 { b |= 1 << 7 }
                if g.leftShoulder.isPressed { if !appui { appui = true; surRembobiner() } } else if i == 0 { appui = false }
                ports[i == 0 ? 1 : 0] |= b
            }
        }
        ports[1] |= fleches
        if rafale, ports[1] & 1 != 0 { compte += 1; if compte / 5 % 2 == 1 { ports[1] &= ~1 } } else { compte = 0 }
        for i in 0..<2 where ports[i] != dernier[i] { dernier[i] = ports[i]; partage_manette(p, UInt32(i), ports[i]) }
    }
    private var appui = false, compte = 0, dernier: [UInt32] = [0, 0]
}
