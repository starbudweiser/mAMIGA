import Coeur
import SwiftUI

/// Dessin vectoriel d'une machine, dans un cadre de 400 x 300 mis à l'échelle.
struct DessinMachine: View {
    let machine: Machine
    var body: some View {
        Canvas { g, t in
            let k = min(t.width / 400, t.height / 300)
            g.translateBy(x: (t.width - 400 * k) / 2, y: (t.height - 300 * k) / 2); g.scaleBy(x: k, y: k)
            var p = Pinceau(g: g); p.machine(machine.modele, rapide: machine.cpu >= 68030)
        }.accessibilityHidden(true)
    }
}

/// Cadre 4:3 des machines, au même format que les vignettes de la bibliothèque.
struct VignetteMachine: View { let machine: Machine
    var body: some View { Rectangle().fill(LinearGradient(colors: [Color(red: 0.17, green: 0.17, blue: 0.2), C.nuit], startPoint: .top, endPoint: .bottom)).aspectRatio(4 / 3, contentMode: .fit).overlay { DessinMachine(machine: machine).padding(.horizontal, 6) }.clipShape(RoundedRectangle(cornerRadius: M.vignette, style: .continuous)) } }

private struct Pinceau {
    var g: GraphicsContext
    // Teintes de plastique : un beige plus ou moins jauni selon le modèle.
    struct Coque { let haut: Color, bas: Color, face: Color, touche: Color, grise: Color }
    static let beige = Coque(haut: c(0xe3dac4), bas: c(0xcfc5ac), face: c(0xa59b83), touche: c(0xf6f0df), grise: c(0xb1a78f))
    static let blanche = Coque(haut: c(0xece9e0), bas: c(0xd8d4c8), face: c(0xaaa598), touche: c(0xfbf9f2), grise: c(0xb9b4a7))
    static func c(_ v: UInt32, _ a: Double = 1) -> Color { Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255, opacity: a) }
    func c(_ v: UInt32, _ a: Double = 1) -> Color { Self.c(v, a) }

    // MARK: formes
    func rr(_ x: Double, _ y: Double, _ l: Double, _ h: Double, _ r: Double) -> Path { Path(roundedRect: CGRect(x: x, y: y, width: l, height: h), cornerRadius: r, style: .continuous) }
    func degrade(_ a: Color, _ b: Color, _ y0: Double, _ y1: Double) -> GraphicsContext.Shading { .linearGradient(Gradient(colors: [a, b]), startPoint: CGPoint(x: 0, y: y0), endPoint: CGPoint(x: 0, y: y1)) }
    func ombre(_ x: Double, _ y: Double, _ l: Double, _ h: Double) { var o = g; o.addFilter(.blur(radius: 6)); o.fill(Path(ellipseIn: CGRect(x: x, y: y, width: l, height: h)), with: .color(.black.opacity(0.55))) }
    /// Plan incliné vu de face : (0,0) en haut à gauche, (1,1) en bas à droite.
    struct Plan { let xh: Double, lh: Double, yh: Double, xb: Double, lb: Double, yb: Double
        func p(_ u: Double, _ v: Double) -> CGPoint { let x0 = xh + (xb - xh) * v, l = lh + (lb - lh) * v; return CGPoint(x: x0 + l * u, y: yh + (yb - yh) * v) } }
    func quad(_ q: Plan, _ u0: Double, _ v0: Double, _ u1: Double, _ v1: Double) -> Path { var p = Path(); p.move(to: q.p(u0, v0)); p.addLine(to: q.p(u1, v0)); p.addLine(to: q.p(u1, v1)); p.addLine(to: q.p(u0, v1)); p.closeSubpath(); return p }
    /// Quadrilatère aux coins adoucis : le trait arrondi déborde d'autant qu'on a rentré la forme.
    func doux(_ p: Path, _ s: GraphicsContext.Shading, _ r: Double) { g.fill(p, with: s); g.stroke(p, with: s, style: StrokeStyle(lineWidth: r, lineJoin: .round)) }

    // MARK: machines
    mutating func machine(_ modele: String, rapide: Bool) {
        switch modele {
        case "A600": ecran(118, 40, 164, .barres); clavierIntegre(Self.blanche, demi: 118, pave: false, rapide: rapide)
        case "A1200": ecran(108, 14, 184, rapide ? .cube : .plasma); clavierIntegre(Self.blanche, demi: 168, pave: true, rapide: rapide)
        case "A4000": a4000(rapide)
        case "CDTV": cdtv()
        case "CD32": cd32()
        case "SAM460": tour()
        default: ecran(108, 14, 184, .balle); clavierIntegre(Self.beige, demi: 170, pave: true, rapide: rapide)
        }
    }

    enum Image { case balle, barres, plasma, cube, bureau }
    /// Moniteur à tube : coque, cadre sombre, dalle bombée, image.
    func ecran(_ x: Double, _ y: Double, _ l: Double, _ i: Image, pied: Bool = true) {
        let h = l * 0.8, m = Self.beige
        if pied { g.fill(rr(x + l * 0.24, y + h - 4, l * 0.52, 14, 5), with: degrade(m.face, c(0x7d745f), y + h, y + h + 10)) }
        g.fill(rr(x, y, l, h, 12), with: degrade(m.haut, m.bas, y, y + h)); g.stroke(rr(x + 0.5, y + 0.5, l - 1, h - 1, 11.5), with: .color(.white.opacity(0.35)), lineWidth: 1)
        let d = CGRect(x: x + l * 0.075, y: y + h * 0.08, width: l * 0.85, height: h * 0.74)
        g.fill(rr(d.minX - 4, d.minY - 4, d.width + 8, d.height + 8, 12), with: .color(c(0x3a362d)))
        let vitre = rr(d.minX, d.minY, d.width, d.height, 10); var e = g; e.clip(to: vitre); e.fill(vitre, with: .color(c(0x0b0f1c))); dessiner(i, d, e)
        var y1 = d.minY; while y1 < d.maxY { e.fill(Path(CGRect(x: d.minX, y: y1, width: d.width, height: 0.8)), with: .color(.black.opacity(0.16))); y1 += 2.4 }
        var r = Path(); r.move(to: CGPoint(x: d.minX, y: d.minY)); r.addLine(to: CGPoint(x: d.minX + d.width * 0.55, y: d.minY)); r.addLine(to: CGPoint(x: d.minX + d.width * 0.2, y: d.maxY)); r.addLine(to: CGPoint(x: d.minX, y: d.maxY)); r.closeSubpath()
        e.fill(r, with: .color(.white.opacity(0.05)))
        let yb = y + h * 0.91; for k in 0..<4 { g.fill(rr(x + l * 0.58 + Double(k) * 11, yb - 2, 7, 4, 1.5), with: .color(m.face)) }
        g.fill(Path(ellipseIn: CGRect(x: x + l * 0.9, y: yb - 2.5, width: 5, height: 5)), with: .color(c(0x5fe07a))); g.fill(rr(x + l * 0.08, yb - 1.5, 26, 3, 1.5), with: .color(m.face))
    }
    private func dessiner(_ i: Image, _ d: CGRect, _ e: GraphicsContext) {
        switch i {
        case .balle:
            e.fill(Path(d), with: .color(c(0xa9a6b4))); var q = Path(); for k in 1..<12 { let x = d.minX + d.width * Double(k) / 12; q.move(to: CGPoint(x: x, y: d.minY)); q.addLine(to: CGPoint(x: x, y: d.maxY)) }; for k in 1..<9 { let y = d.minY + d.height * Double(k) / 9; q.move(to: CGPoint(x: d.minX, y: y)); q.addLine(to: CGPoint(x: d.maxX, y: y)) }
            e.stroke(q, with: .color(c(0x9a3aa8, 0.65)), lineWidth: 0.9)
            let r = d.height * 0.34, o = CGPoint(x: d.midX + 6, y: d.midY - 2); e.fill(Path(ellipseIn: CGRect(x: o.x - r + 9, y: o.y - r + 5, width: 2 * r, height: 2 * r)), with: .color(.black.opacity(0.28)))
            let n = 8, m = 8, a = 0.28                                  // méridiens et parallèles, sphère penchée
            func s(_ i: Int, _ j: Int) -> CGPoint { let la = Double.pi * (Double(j) / Double(m) - 0.5), lo = Double.pi * (Double(i) / Double(n) - 0.5); let x = cos(la) * sin(lo) * r, y = sin(la) * r; return CGPoint(x: o.x + x * cos(a) - y * sin(a), y: o.y + x * sin(a) + y * cos(a)) }
            for i in 0..<n { for j in 0..<m { var p = Path(); p.move(to: s(i, j)); p.addLine(to: s(i + 1, j)); p.addLine(to: s(i + 1, j + 1)); p.addLine(to: s(i, j + 1)); p.closeSubpath(); let f = c((i + j) % 2 == 0 ? 0xe23b2e : 0xf7f4f0); e.fill(p, with: .color(f)); e.stroke(p, with: .color(f), lineWidth: 0.4) } }
        case .barres:
            let t: [UInt32] = [0x2f6bff, 0x8a4dff, 0xff4d9a, 0xff8a3c, 0xffd23c, 0x4fe07a]; for (k, v) in t.enumerated() { let y = d.minY + d.height * (0.1 + 0.095 * Double(k)); e.fill(Path(CGRect(x: d.minX, y: y, width: d.width, height: d.height * 0.085)), with: .linearGradient(Gradient(colors: [c(v, 0.15), c(v), .white.opacity(0.85), c(v), c(v, 0.15)]), startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: 0, y: y + d.height * 0.085))) }
            var o = Path(); for k in 0...60 { let u = Double(k) / 60, p = CGPoint(x: d.minX + d.width * u, y: d.minY + d.height * (0.84 + 0.06 * sin(u * 12))); if k == 0 { o.move(to: p) } else { o.addLine(to: p) } }; e.stroke(o, with: .color(c(0x84c2ff)), lineWidth: 2)
        case .plasma:
            e.fill(Path(d), with: .linearGradient(Gradient(colors: [c(0x1b1147), c(0x7a2b8c), c(0xff7a59), c(0xffd27a)]), startPoint: CGPoint(x: 0, y: d.minY), endPoint: CGPoint(x: 0, y: d.minY + d.height * 0.68)))
            e.fill(Path(ellipseIn: CGRect(x: d.midX - 22, y: d.minY + d.height * 0.34, width: 44, height: 44)), with: .color(c(0xfff0c2)))
            for (b, v, a, f) in [(0.6, UInt32(0x51246f), 0.1, 5.0), (0.72, 0x32164f, 0.08, 8.0), (0.84, 0x170a2b, 0.06, 6.5)] { var p = Path(); p.move(to: CGPoint(x: d.minX, y: d.maxY)); for k in 0...40 { let u = Double(k) / 40; p.addLine(to: CGPoint(x: d.minX + d.width * u, y: d.minY + d.height * (b + a * sin(u * f + b * 20) * abs(cos(u * 3 + b * 9))))) }; p.addLine(to: CGPoint(x: d.maxX, y: d.maxY)); p.closeSubpath(); e.fill(p, with: .color(c(v))) }
        case .cube:
            for k in 0..<46 { let x = Double((k * 7919) % 997) / 997, y = Double((k * 6101) % 983) / 983, s = k % 5 == 0 ? 1.8 : 1.0; e.fill(Path(ellipseIn: CGRect(x: d.minX + d.width * x, y: d.minY + d.height * y, width: s, height: s)), with: .color(.white.opacity(k % 3 == 0 ? 0.9 : 0.45))) }
            func tourne(_ v: [Double]) -> [Double] { let a = 0.65, b = 0.5, x = v[0] * cos(a) + v[2] * sin(a), z = v[2] * cos(a) - v[0] * sin(a); return [x, v[1] * cos(b) - z * sin(b), v[1] * sin(b) + z * cos(b)] }
            func p(_ v: [Double]) -> CGPoint { let r = tourne(v), f = d.height * 0.25 * 4 / (4 + r[2]); return CGPoint(x: d.midX + r[0] * f, y: d.midY + r[1] * f) }
            // Une face par sens et par axe ; seules celles tournées vers l'œil sont peintes.
            for axe in 0..<3 { for sens in [-1.0, 1.0] {
                var n = [0.0, 0, 0]; n[axe] = sens; let t = tourne(n); guard t[2] * 4 + 1 < 0 else { continue }
                let l = [(-1.0, -1.0), (1, -1), (1, 1), (-1, 1)].map { u, v -> CGPoint in var s = [0.0, 0, 0]; s[axe] = sens; s[(axe + 1) % 3] = u; s[(axe + 2) % 3] = v; return p(s) }
                var q = Path(); q.addLines(l); q.closeSubpath(); e.fill(q, with: .color(c([0x2a66c8, 0xa8d3ff, 0x3f8cff][axe]))); e.stroke(q, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: 1, lineJoin: .round)) } }
        case .bureau:
            e.fill(Path(d), with: .color(c(0x8f98a8))); e.fill(Path(CGRect(x: d.minX, y: d.minY, width: d.width, height: 9)), with: .color(c(0xf2f2f2))); e.fill(rr(d.minX + 7, d.minY + 3, 34, 3, 1), with: .color(c(0x20242c)))
            for k in 0..<3 { let y = d.minY + 17 + Double(k) * 23; e.fill(rr(d.minX + 9, y, 14, 11, 2), with: .color(c([0xffcf84, 0x98e8ac, 0x84c2ff][k]))); e.fill(rr(d.minX + 8, y + 13, 16, 2, 1), with: .color(.white.opacity(0.8))) }
            func f(_ x: Double, _ y: Double, _ l: Double, _ h: Double) { e.fill(rr(x + 2, y + 2, l, h, 2), with: .color(.black.opacity(0.25))); e.fill(rr(x, y, l, h, 2), with: .color(c(0xe9eaee))); e.fill(rr(x, y, l, 8, 2), with: .color(c(0x4b77c4))) }
            let x = d.minX + d.width * 0.26, y = d.minY + d.height * 0.2; f(x, y, d.width * 0.42, d.height * 0.55); for k in 0..<6 { e.fill(rr(x + 5, y + 14 + Double(k) * 7, d.width * (k % 2 == 0 ? 0.3 : 0.22), 2.6, 1), with: .color(c(0x5b6474))) }
            let x2 = d.minX + d.width * 0.58, y2 = d.minY + d.height * 0.42; f(x2, y2, d.width * 0.36, d.height * 0.46); for k in 0..<5 { let h = [12.0, 22, 16, 28, 20][k]; e.fill(rr(x2 + 7 + Double(k) * 9, y2 + d.height * 0.46 - 5 - h, 6, h, 1), with: .color(c([0xe2604f, 0xffb04d, 0x56b870, 0x4b77c4, 0x9a6fd0][k]))) }
        }
    }

    /// A500, A600 et A1200 : l'ordinateur est dans le clavier.
    func clavierIntegre(_ m: Coque, demi w: Double, pave: Bool, rapide: Bool) {
        let q = Plan(xh: 200 - w * 0.9, lh: w * 1.8, yh: 184, xb: 200 - w, lb: w * 2, yb: 270)
        ombre(200 - w - 6, 262, w * 2 + 12, 26)
        doux(Path { p in p.move(to: q.p(0, 1)); p.addLine(to: q.p(1, 1)); p.addLine(to: CGPoint(x: q.p(1, 1).x - 2, y: 281)); p.addLine(to: CGPoint(x: q.p(0, 1).x + 2, y: 281)); p.closeSubpath() }, .color(m.face), 5)
        doux(quad(q, 0, 0, 1, 1), degrade(m.haut, m.bas, 184, 270), 7); g.stroke(Path { p in p.move(to: q.p(0, 0)); p.addLine(to: q.p(1, 0)) }, with: .color(.white.opacity(0.5)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
        let nb = pave ? 34 : 22; for k in 0..<nb { let u = 0.05 + 0.6 * Double(k) / Double(nb); g.stroke(Path { p in p.move(to: q.p(u + 0.006, 0.05)); p.addLine(to: q.p(u, 0.2)) }, with: .color(m.face), style: StrokeStyle(lineWidth: 1.7, lineCap: .round)) }
        for (k, v) in [UInt32(0xff5a4f), 0x5fe07a, 0xffc24d].enumerated() { let p = q.p(0.86 + Double(k) * 0.036, 0.11); g.fill(rr(p.x, p.y - 1.5, 7, 3, 1.5), with: .color(c(v))) }
        if rapide { let p = q.p(0.7, 0.05), l = q.p(0.82, 0.05).x - p.x; g.fill(rr(p.x, p.y, l, 11, 2.5), with: .color(c(0x1d5b3a))); g.fill(rr(p.x + 4, p.y + 2.5, 10, 6, 1), with: .color(c(0x10131a))); for k in 0..<3 { g.fill(rr(p.x + 18 + Double(k) * 6, p.y + 3, 3.5, 5, 0.8), with: .color(c(0xffcf84))) } }
        let c0 = Plan(xh: q.p(0.035, 0.28).x, lh: q.p(0.965, 0.28).x - q.p(0.035, 0.28).x, yh: q.p(0, 0.28).y, xb: q.p(0.035, 0.94).x, lb: q.p(0.965, 0.94).x - q.p(0.035, 0.94).x, yb: q.p(0, 0.94).y)
        doux(quad(c0, -0.008, -0.03, 1.008, 1.02), .color(c(0x2a271f, 0.55)), 3)
        let bloc: [[Double]] = [[-1, 0.51, -1.1, -1.1, -1.1, -1.1, -1.1, 0.51, -1.1, -1.1, -1.1, -1.1, -1.1, 1.51, -1.45], [-1.4, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1.6], [-1.7, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1.3], [-1.9, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -2.1], [-2.2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1.8, -1], [0.51, -1.3, -1.3, 8.4, -1.3, -1.3, -1]]
        let suite: [[Double]] = [[], [0.51, -1, -1, -1, -1], [0.51, 1, 1, 1, -1], [0.51, 1, 1, 1, -1], [0.51, 1, 1, 1, -1], [0.51, 2, 1, -1]]
        func large(_ r: [Double]) -> Double { r.reduce(0) { let l = abs($1); return $0 + (l.truncatingRemainder(dividingBy: 1) == 0.51 ? l - 0.01 : l) } }
        let base = large(bloc[1]); var rangs = bloc.map { r -> [Double] in let k = base / large(r); return r.map { abs($0).truncatingRemainder(dividingBy: 1) == 0.51 ? $0 : $0 * k } }
        if pave { for i in rangs.indices { rangs[i] += suite[i] } }
        rangee(c0, rangs, m, total: base + (pave ? 4.5 : 0))
    }
    /// Rangées de touches ; une largeur finissant par ,51 est un espace vide.
    func rangee(_ q: Plan, _ rangs: [[Double]], _ m: Coque, total: Double) {
        let n = Double(rangs.count)
        for (r, rang) in rangs.enumerated() { var x = 0.0; let v0 = Double(r) / n, v1 = v0 + 1 / n
            for t in rang { let l = abs(t), vide = abs(l - l.rounded(.down) - 0.51) < 1e-6; defer { x += vide ? l - 0.01 : l }; if vide || l == 0 { continue }
                let u0 = x / total + 0.003, u1 = min(1, (x + l) / total) - 0.003; if u1 <= u0 { continue }
                doux(quad(q, u0, v0 + 0.02, u1, v1 - 0.012), .color(.black.opacity(0.42)), 1.2); doux(quad(q, u0 + 0.001, v0 + 0.02, u1 - 0.001, v1 - 0.055), .color(t < 0 ? m.grise : m.touche), 1) } }
    }
    func a4000(_ rapide: Bool) {
        let m = Self.beige; ombre(60, 206, 280, 22); ecran(116, 6, 168, .bureau, pied: true)
        let y = 146.0, h = 70.0; g.fill(rr(62, y, 276, h, 7), with: degrade(m.haut, m.bas, y, y + h)); g.stroke(rr(62.5, y + 0.5, 275, h - 1, 6.5), with: .color(.white.opacity(0.4)), lineWidth: 1)
        for k in 0..<9 { g.fill(rr(74, y + 12 + Double(k) * 5.4, 92, 2, 1), with: .color(m.face.opacity(0.75))) }
        g.fill(rr(178, y + 10, 148, 21, 3), with: .color(m.bas)); g.stroke(rr(178, y + 10, 148, 21, 3), with: .color(m.face.opacity(0.8)), lineWidth: 1); g.fill(rr(186, y + 19, 116, 2.6, 1.3), with: .color(c(0x2a271f))); g.fill(rr(308, y + 18, 11, 5, 1.5), with: .color(m.grise))
        g.fill(rr(236, y + 38, 90, 20, 3), with: .color(m.bas)); g.stroke(rr(236, y + 38, 90, 20, 3), with: .color(m.face.opacity(0.8)), lineWidth: 1); g.fill(rr(242, y + 45, 70, 3, 1.5), with: .color(c(0x2a271f))); g.fill(rr(300, y + 51, 15, 4, 1.5), with: .color(m.grise))
        g.fill(rr(180, y + 40, 20, 16, 4), with: .color(m.grise)); g.fill(rr(208, y + 42, 9, 3.4, 1.7), with: .color(c(0x5fe07a))); g.fill(rr(208, y + 50, 9, 3.4, 1.7), with: .color(c(0xffc24d)))
        let q = Plan(xh: 72, lh: 222, yh: 230, xb: 60, lb: 246, yb: 276); ombre(54, 270, 262, 18); doux(quad(q, 0, 0, 1, 1), degrade(m.haut, m.bas, 230, 276), 7); doux(quad(q, 0, 0.99, 1, 1.09), .color(m.face), 4)
        let k = Plan(xh: q.p(0.03, 0.12).x, lh: q.p(0.97, 0.12).x - q.p(0.03, 0.12).x, yh: q.p(0, 0.12).y, xb: q.p(0.03, 0.92).x, lb: q.p(0.97, 0.92).x - q.p(0.03, 0.92).x, yb: q.p(0, 0.92).y)
        rangee(k, [[-1, 0.51, -1.2, -1.2, -1.2, -1.2, 0.51, -1.2, -1.2, -1.2, -1.2, 0.51, 0.51, 1.51, -1, -1, -1, -1], [-1.4, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1.6, 0.51, 1, 1, 1, -1], [-1.9, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -2.1, 0.51, 1, 1, 1, -1], [-2.4, 1, 1, 1, 1, 1, 1, 1, 1, 1, -2.6, 0.51, 1, 1, 1, -1], [-1.4, -1.3, 7.6, -1.3, -1.4, -1, 0.51, 2, 1, -1]], m, total: 18.5)
        ombre(326, 266, 34, 14); g.stroke(Path { p in p.move(to: CGPoint(x: 342, y: 238)); p.addCurve(to: CGPoint(x: 334, y: 196), control1: CGPoint(x: 342, y: 222), control2: CGPoint(x: 356, y: 206)) }, with: .color(m.face), lineWidth: 2)
        g.fill(rr(326, 236, 32, 40, 10), with: degrade(m.haut, m.bas, 236, 276)); g.fill(rr(329, 239, 12, 14, 4), with: .color(m.touche)); g.fill(rr(343, 239, 12, 14, 4), with: .color(m.touche))
    }
    /// Tour noire, écran plat et clavier : la machine PowerPC.
    func tour() {
        ombre(40, 236, 320, 24)
        // Écran plat
        g.fill(rr(116, 188, 76, 7, 3.5), with: .color(c(0x3a3d45))); g.fill(rr(146, 164, 16, 28, 2), with: .color(c(0x2c2e34)))
        g.fill(rr(52, 42, 204, 128, 9), with: degrade(c(0x3e4149), c(0x24262b), 42, 170)); g.stroke(rr(52.5, 42.5, 203, 127, 8.5), with: .color(.white.opacity(0.2)), lineWidth: 1)
        let d = CGRect(x: 59, y: 49, width: 190, height: 110), v = rr(d.minX, d.minY, d.width, d.height, 3); var e = g; e.clip(to: v)
        e.fill(v, with: .linearGradient(Gradient(colors: [c(0x5d7787), c(0x8fa6ab), c(0xbccac4)]), startPoint: CGPoint(x: d.maxX, y: d.minY), endPoint: CGPoint(x: d.minX, y: d.maxY)))
        for (k, a) in [0.16, 0.12, 0.1].enumerated() { let r = 150.0 + Double(k) * 46; e.fill(Path(ellipseIn: CGRect(x: d.maxX - 30 - r * 0.2, y: d.maxY - r * 0.55, width: r * 1.6, height: r * 1.6)), with: .color(c(0x35505e, a * 2))) }
        e.fill(Path(CGRect(x: d.minX, y: d.minY, width: d.width, height: 7)), with: .color(c(0xf2f2f2))); e.fill(rr(d.minX + 5, d.minY + 2.4, 34, 2.4, 1), with: .color(c(0x20242c)))
        for k in 0..<3 { let y = d.minY + 15 + Double(k) * 24; e.fill(rr(d.minX + 8, y, 15, 12, 3), with: .color(c([0xe8e4da, 0xb9a6ff, 0x98e8ac][k]))); e.fill(rr(d.minX + 6, y + 14.5, 19, 2, 1), with: .color(.white.opacity(0.85))) }
        let x = d.minX + 62, y = d.minY + 22; e.fill(rr(x + 2, y + 2, 104, 64, 3), with: .color(.black.opacity(0.25))); e.fill(rr(x, y, 104, 64, 3), with: .color(c(0xeef0f3))); e.fill(rr(x, y, 104, 9, 3), with: .color(c(0x4b77c4)))
        for k in 0..<4 { for j in 0..<2 { e.fill(rr(x + 9 + Double(k) * 24, y + 17 + Double(j) * 23, 14, 12, 2.5), with: .color(c([0xffcf84, 0x84c2ff, 0xffa29c, 0x98e8ac, 0xaeaef2, 0xffcf84, 0x84c2ff, 0xffa29c][k + 4 * j]))) } }
        g.fill(Path(ellipseIn: CGRect(x: 244, y: 162.5, width: 3.6, height: 3.6)), with: .color(c(0x84c2ff)))
        // Tour
        g.fill(rr(276, 62, 78, 184, 8), with: degrade(c(0x4a4d55), c(0x25272c), 62, 246)); g.stroke(rr(276.5, 62.5, 77, 183, 7.5), with: .color(.white.opacity(0.2)), lineWidth: 1)
        g.fill(rr(284, 72, 62, 17, 3), with: .color(c(0x1b1d21))); g.fill(rr(290, 79, 50, 2.4, 1.2), with: .color(c(0x5c6069)))
        g.fill(rr(284, 94, 62, 17, 3), with: .color(c(0x1b1d21))); g.fill(rr(290, 101, 34, 2.4, 1.2), with: .color(c(0x5c6069)))
        g.fill(Path(ellipseIn: CGRect(x: 306, y: 122, width: 18, height: 18)), with: .color(c(0x17181c))); g.stroke(Path(ellipseIn: CGRect(x: 306, y: 122, width: 18, height: 18)), with: .color(c(0x84c2ff)), lineWidth: 1.8)
        g.fill(rr(290, 128, 7, 5, 1), with: .color(c(0x17181c))); g.fill(rr(333, 128, 7, 5, 1), with: .color(c(0x17181c)))
        for k in 0..<10 { g.fill(rr(288, 156 + Double(k) * 8, 54, 3.2, 1.6), with: .color(.black.opacity(0.45))) }
        // Clavier et souris
        let q = Plan(xh: 58, lh: 186, yh: 212, xb: 46, lb: 208, yb: 256); let m = Coque(haut: c(0x4a4d55), bas: c(0x34363d), face: c(0x1d1f23), touche: c(0x6c717c), grise: c(0x565a64))
        ombre(40, 250, 222, 18); doux(quad(q, 0, 0.99, 1, 1.09), .color(m.face), 4); doux(quad(q, 0, 0, 1, 1), degrade(m.haut, m.bas, 212, 256), 6)
        let k = Plan(xh: q.p(0.03, 0.12).x, lh: q.p(0.97, 0.12).x - q.p(0.03, 0.12).x, yh: q.p(0, 0.12).y, xb: q.p(0.03, 0.92).x, lb: q.p(0.97, 0.92).x - q.p(0.03, 0.92).x, yb: q.p(0, 0.92).y)
        rangee(k, [[-1.4, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1.6, 0.51, 1, 1, 1, -1], [-1.9, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -2.1, 0.51, 1, 1, 1, -1], [-2.4, 1, 1, 1, 1, 1, 1, 1, 1, 1, -2.6, 0.51, 1, 1, 1, -1], [-1.4, -1.3, 7.6, -1.3, -1.4, -1, 0.51, 2, 1, -1]], m, total: 18.5)
        g.fill(rr(266, 254, 24, 16, 8), with: degrade(c(0x5a5e68), c(0x34363d), 254, 270))
    }
    /// CDTV : un boîtier noir de chaîne hi-fi, son tiroir à disque et sa télécommande.
    func cdtv() {
        ecran(116, 6, 168, .balle, pied: true); ombre(44, 212, 312, 24)
        let y = 146.0, h = 74.0; g.fill(rr(48, y, 304, h, 6), with: degrade(c(0x3b3d44), c(0x1d1e23), y, y + h)); g.stroke(rr(48.6, y + 0.6, 302.8, h - 1.2, 5.5), with: .color(.white.opacity(0.2)), lineWidth: 1.2)
        g.fill(rr(60, y + h - 2, 34, 6, 2), with: .color(c(0x101114))); g.fill(rr(306, y + h - 2, 34, 6, 2), with: .color(c(0x101114)))
        // Tiroir, disque à moitié sorti.
        g.fill(rr(62, y + 12, 128, 24, 3), with: .color(c(0x15161a))); g.stroke(rr(62, y + 12, 128, 24, 3), with: .color(.white.opacity(0.16)), lineWidth: 1)
        g.fill(rr(70, y + 22, 112, 4, 2), with: .linearGradient(Gradient(colors: [c(0xb9a6ff), c(0x84c2ff), c(0x98e8ac), c(0xffe08a), c(0xffa29c)]), startPoint: CGPoint(x: 70, y: 0), endPoint: CGPoint(x: 182, y: 0)))
        // Afficheur bleu-vert.
        g.fill(rr(204, y + 12, 134, 24, 3), with: .color(c(0x0c1a1c))); g.stroke(rr(204, y + 12, 134, 24, 3), with: .color(.white.opacity(0.14)), lineWidth: 1)
        for k in 0..<4 { g.fill(rr(212 + Double(k) * 13 + (k > 1 ? 5 : 0), y + 17, 9, 14, 1.5), with: .color(c(0x4fe0cf, 0.9))) }
        for k in 0..<10 { g.fill(rr(276 + Double(k) * 5.6, y + 18, 3.4, 5, 1), with: .color(c(0x4fe0cf, k < 7 ? 0.9 : 0.25))); g.fill(rr(276 + Double(k) * 5.6, y + 25, 3.4, 5, 1), with: .color(c(0x4fe0cf, k < 5 ? 0.9 : 0.25))) }
        for k in 0..<7 { g.fill(rr(64 + Double(k) * 24, y + 48, 18, 9, 2.5), with: .color(c(0x5a5e68))) }
        g.fill(rr(240, y + 48, 44, 9, 2.5), with: .color(c(0x15161a))); g.fill(Path(ellipseIn: CGRect(x: 298, y: y + 50, width: 6, height: 6)), with: .color(c(0x5fe07a))); g.fill(rr(314, y + 47, 24, 11, 3), with: .color(c(0x8d2f36)))
        // Télécommande.
        ombre(110, 278, 180, 14); g.fill(rr(112, 240, 176, 40, 9), with: degrade(c(0x44474f), c(0x26282d), 240, 280)); g.stroke(rr(112.5, 240.5, 175, 39, 8.5), with: .color(.white.opacity(0.18)), lineWidth: 1)
        g.fill(Path(ellipseIn: CGRect(x: 122, y: 246, width: 28, height: 28)), with: .color(c(0x17181c))); g.fill(rr(133.5, 250, 5, 20, 2), with: .color(c(0x5c6069))); g.fill(rr(126, 257.5, 20, 5, 2), with: .color(c(0x5c6069)))
        for i in 0..<3 { for j in 0..<6 { g.fill(rr(164 + Double(j) * 13, 247 + Double(i) * 10, 9, 6, 1.6), with: .color(c(j == 5 ? 0x84c2ff : 0x8d95a5))) } }
        g.fill(rr(252, 248, 26, 9, 4), with: .color(c(0xe2503f))); g.fill(rr(252, 264, 26, 9, 4), with: .color(c(0x3f8cff)))
    }
    func cd32() {
        let a = c(0x4a4d55), b = c(0x2c2e34); ombre(56, 196, 288, 40)
        g.fill(rr(62, 70, 276, 142, 26), with: degrade(c(0x26282d), c(0x15161a), 70, 212)); g.fill(rr(62, 62, 276, 138, 26), with: degrade(a, b, 62, 200)); g.stroke(rr(62.7, 62.7, 274.6, 136.6, 25.5), with: .color(.white.opacity(0.18)), lineWidth: 1.2)
        // Couvercle rond entrouvert sur le disque.
        let o = CGPoint(x: 200, y: 124); func rond(_ rx: Double, _ ry: Double) -> Path { Path(ellipseIn: CGRect(x: o.x - rx, y: o.y - ry, width: 2 * rx, height: 2 * ry)) }
        g.fill(rond(82, 56), with: .color(c(0x17181c))); g.stroke(rond(82, 56), with: .color(.white.opacity(0.16)), lineWidth: 1.5)
        g.fill(rond(72, 48), with: .conicGradient(Gradient(colors: [c(0xdfe6f2), c(0xb9a6ff), c(0x84c2ff), c(0x98e8ac), c(0xffe08a), c(0xffa29c), c(0xe6ecf5), c(0xb7c1d2), c(0xb9a6ff), c(0x84c2ff), c(0x98e8ac), c(0xdfe6f2)]), center: o, angle: .degrees(-30)))
        for r in [0.85, 0.7, 0.55] { g.stroke(rond(72 * r, 48 * r), with: .color(.white.opacity(0.28)), lineWidth: 0.7) }
        g.fill(rond(22, 14.6), with: .color(c(0xe9edf4))); g.stroke(rond(22, 14.6), with: .color(c(0x8d95a5)), lineWidth: 1); g.fill(rond(9, 6), with: .color(c(0x17181c)))
        for k in 0..<7 { g.fill(rr(80, 92 + Double(k) * 9, 24, 3.4, 1.7), with: .color(.black.opacity(0.4))) }
        g.fill(rr(296, 92, 24, 12, 6), with: .color(c(0x8d2f36))); g.fill(rr(296, 114, 24, 12, 6), with: .color(c(0x5c6069))); g.fill(Path(ellipseIn: CGRect(x: 304, y: 140, width: 7, height: 7)), with: .color(c(0x5fe07a))); g.fill(Path(ellipseIn: CGRect(x: 304, y: 154, width: 7, height: 7)), with: .color(c(0xffc24d)))
        // Manette, avec son fil.
        g.stroke(Path { p in p.move(to: CGPoint(x: 120, y: 206)); p.addCurve(to: CGPoint(x: 200, y: 232), control1: CGPoint(x: 112, y: 236), control2: CGPoint(x: 176, y: 210)) }, with: .color(c(0x5c6069)), style: StrokeStyle(lineWidth: 3.4, lineCap: .round))
        ombre(118, 268, 164, 20); let corps = Path { p in p.move(to: CGPoint(x: 144, y: 228)); p.addCurve(to: CGPoint(x: 256, y: 228), control1: CGPoint(x: 176, y: 222), control2: CGPoint(x: 224, y: 222)); p.addCurve(to: CGPoint(x: 270, y: 280), control1: CGPoint(x: 290, y: 232), control2: CGPoint(x: 294, y: 280)); p.addCurve(to: CGPoint(x: 130, y: 280), control1: CGPoint(x: 246, y: 262), control2: CGPoint(x: 154, y: 262)); p.addCurve(to: CGPoint(x: 144, y: 228), control1: CGPoint(x: 106, y: 280), control2: CGPoint(x: 110, y: 232)); p.closeSubpath() }
        g.fill(corps, with: degrade(c(0x5a5e68), c(0x3a3d45), 224, 282)); g.stroke(corps, with: .color(.white.opacity(0.18)), lineWidth: 1)
        g.fill(rr(133, 245, 26, 8, 3), with: .color(c(0x17181c))); g.fill(rr(142, 236, 8, 26, 3), with: .color(c(0x17181c)))
        for (x, y, v) in [(252.0, 238.0, UInt32(0xffcf4d)), (262, 248, 0xe2503f), (242, 248, 0x3f8cff), (252, 258, 0x4fbf6a)] { g.fill(Path(ellipseIn: CGRect(x: x - 5, y: y - 5, width: 10, height: 10)), with: .color(c(v))) }
        for x in [186.0, 204] { g.fill(rr(x, 246, 11, 4.4, 2.2), with: .color(c(0x17181c))) }
    }
}
