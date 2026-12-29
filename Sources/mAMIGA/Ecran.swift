import AppKit
import Coeur
import GameController
import MetalKit
import Partage
import SwiftUI

enum Rendu: String, CaseIterable { case tube, net, lisse }

/// Affichage Metal de l'Amiga. Ne redessine que lorsqu'une image nouvelle est prête ou que la vue change.
final class EcranMetal: NSView, CALayerDelegate {
    private static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    struct V { float4 p [[position]]; float2 uv; };
    struct R { float2 source; float2 sortie; float mode; float lignes; float melange; };
    vertex V vs(uint i [[vertex_id]]) { float2 q = float2((i << 1) & 2, i & 2); V o; o.p = float4(q * float2(2, -2) + float2(-1, 1), 0, 1); o.uv = q; return o; }
    // Pixels nets sans largeur inégale : le mélange ne se fait que sur la frontière entre deux pixels.
    static float3 net(texture2d<float> t, sampler s, float2 uv, float2 src, float2 dst) {
        float2 p = uv * src, f = floor(p - .5) + .5, e = max(dst / src, 1.0), k = clamp((p - f - .5) * e + .5, 0.0, 1.0);
        return t.sample(s, (f + k) / src).rgb;
    }
    static float3 lin(float3 c) { return c * c; }
    static float4 couleur(V v, texture2d<float> t, constant R &r) {
        constexpr sampler s(filter::linear, address::clamp_to_edge);
        if (r.mode < .5) return float4(net(t, s, v.uv, r.source, r.sortie), 1);
        if (r.mode < 1.5) return float4(t.sample(s, v.uv).rgb, 1);
        // Écran 1084 : légère courbure, lignes de balayage, triades, lueur des points voisins.
        float2 c = v.uv * 2 - 1; c *= 1 + dot(c.yx * c.yx, float2(.012, .018)); float2 uv = c * .5 + .5;
        float2 bord = smoothstep(float2(0), 1.5 / r.sortie, uv) * smoothstep(float2(0), 1.5 / r.sortie, 1 - uv);
        float2 px = 1 / r.source;
        float3 a = lin(net(t, s, uv, r.source, r.sortie * float2(.55, 1))), h = float3(0);
        for (int y = -1; y <= 1; y++) for (int x = -2; x <= 2; x++) h += lin(t.sample(s, uv + float2(x, y) * px * 1.6).rgb);
        h /= 15;
        float lum = dot(a, float3(.3, .59, .11)), fin = r.sortie.y / r.lignes;
        float o = cos(uv.y * r.lignes * 2 * M_PI_F), force = smoothstep(1.8, 3.2, fin) * mix(.42, .16, sqrt(lum));
        a *= 1 - force * (.5 + .5 * o);
        int m = int(v.p.x) % 3; float3 triade = m == 0 ? float3(1.08, .94, .94) : m == 1 ? float3(.94, 1.08, .94) : float3(.94, .94, 1.08);
        a = a * triade * 1.18 + h * .14;
        a *= 1 - .10 * dot(c * c, c * c) * .5;
        return float4(sqrt(saturate(a)) * bord.x * bord.y, 1);
    }
    fragment float4 fs(V v [[stage_in]], texture2d<float> t [[texture(0)]], texture2d<float> u [[texture(1)]], constant R &r [[buffer(0)]]) {
        float4 a = couleur(v, t, r); return r.melange > 0 ? mix(a, couleur(v, u, r), r.melange) : a;
    }
    """
    private struct Reglage { var source: SIMD2<Float>, sortie: SIMD2<Float>, mode: Float, lignes: Float, melange: Float }
    private let gpu: MTLDevice, file: MTLCommandQueue, tuyau: MTLRenderPipelineState
    private let couche = CAMetalLayer()
    private var textures: [MTLTexture?] = [nil, nil, nil, nil], numeros: [UInt32] = [0, 0, 0, 0], tour = 0
    private var lien: CADisplayLink?
    private var derniere: UInt32 = 0, aRefaire = true
    private weak var session: Session?
    private(set) var dessinees = 0
    var rendu: Rendu = .tube { didSet { if oldValue != rendu { aRefaire = true } } }
    /// L'Amiga fait 50 images par seconde, la plupart des écrans 60 : une image sur cinq serait doublée. Chaque image
    /// affichée mélange alors les deux qu'elle recouvre, et le mouvement redevient régulier.
    var fluide = true { didSet { aRefaire = true } }
    private var place = 0.0, immobile = 0
    var carres = false { didSet { aRefaire = true } }
    let entrees: Entrees

    init?(session: Session, entrees: Entrees) {
        guard let g = MTLCreateSystemDefaultDevice(), let f = g.makeCommandQueue(), let b = try? g.makeLibrary(source: Self.shader, options: nil) else { return nil }
        let d = MTLRenderPipelineDescriptor(); d.vertexFunction = b.makeFunction(name: "vs"); d.fragmentFunction = b.makeFunction(name: "fs"); d.colorAttachments[0].pixelFormat = .bgra8Unorm
        guard let t = try? g.makeRenderPipelineState(descriptor: d) else { return nil }
        gpu = g; file = f; tuyau = t; self.session = session; self.entrees = entrees
        super.init(frame: .zero)
        wantsLayer = true; layerContentsRedrawPolicy = .never
        couche.device = g; couche.pixelFormat = .bgra8Unorm; couche.framebufferOnly = true; couche.isOpaque = true; couche.maximumDrawableCount = 3; couche.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        couche.backgroundColor = NSColor(srgbRed: 0x0c / 255, green: 0x0c / 255, blue: 0x0e / 255, alpha: 1).cgColor
    }
    required init?(coder: NSCoder) { fatalError() }
    override func makeBackingLayer() -> CALayer { couche }
    override var acceptsFirstResponder: Bool { true }
    override var isOpaque: Bool { true }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow(); lien?.invalidate(); lien = nil
        guard window != nil else { entrees.liberer(); return }
        let l = displayLink(target: self, selector: #selector(tic)); l.preferredFrameRateRange = CAFrameRateRange(minimum: 50, maximum: 120, preferred: 100); l.add(to: .main, forMode: .common); lien = l
        DispatchQueue.main.async { [weak self] in guard let self else { return }; self.window?.makeFirstResponder(self) }
    }
    override func layout() { super.layout(); regler() }
    override func viewDidChangeBackingProperties() { super.viewDidChangeBackingProperties(); regler() }
    private func regler() {
        let e = window?.backingScaleFactor ?? 2, t = CGSize(width: max(1, (bounds.width * e).rounded()), height: max(1, (bounds.height * e).rounded()))
        if couche.drawableSize != t { couche.contentsScale = e; couche.drawableSize = t; aRefaire = true }
    }
    /// Texture de l'image `n`, copiée depuis la mémoire partagée si elle n'y est pas déjà.
    private func texture(_ p: UnsafeMutablePointer<Partage>, _ n: UInt32) -> MTLTexture? {
        let l = Int(partage_largeur(p, n)), h = Int(partage_hauteur(p, n)); guard n != 0, l > 0, h > 0 else { return nil }
        if let i = numeros.firstIndex(of: n), let t = textures[i], t.width == l, t.height == h { return t }
        guard partage_image_prete(p) &- n < 2 else { return nil }        // déjà réécrite par le moteur
        tour = (tour + 1) % 4
        if textures[tour]?.width != l || textures[tour]?.height != h {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: l, height: h, mipmapped: false); d.usage = .shaderRead; d.storageMode = .shared; textures[tour] = gpu.makeTexture(descriptor: d)
        }
        guard let t = textures[tour], let image = partage_image(p, n) else { return nil }
        t.replace(region: MTLRegionMake2D(0, 0, l, h), mipmapLevel: 0, withBytes: image, bytesPerRow: l * 4); numeros[tour] = n; return t
    }
    @objc private func tic() {
        guard let session, window?.occlusionState.contains(.visible) == true else { return }
        let p = session.partage, n = partage_image_prete(p); guard n != 0 else { return }
        let f = Double(partage_frequence_mhz(p)) / 1000, ecran = lien.map { $0.targetTimestamp - $0.timestamp }.flatMap { $0 > 0.001 ? 1 / $0 : nil } ?? 60, rapport = ecran / max(1, f)
        immobile = n == derniere ? immobile + 1 : 0
        var montree = n, part: Float = 0
        if fluide, partage_vitesse(p) == 1, abs(rapport - rapport.rounded()) > 0.03, ecran < 140 {
            guard immobile < 6 || aRefaire else { return }
            if immobile < 6 { (montree, part) = Cadence.pas(&place, derniere: n, images: f, ecran: ecran) }
        } else { guard n != derniere || aRefaire else { return } }
        guard let t = texture(p, montree) ?? texture(p, n) else { return }
        var u = part > 0 ? texture(p, montree + 1) : nil; if let v = u, v.width != t.width || v.height != t.height { u = nil }
        let l = t.width, h = t.height
        guard let dessin = couche.nextDrawable(), let c = file.makeCommandBuffer() else { return }
        let passe = MTLRenderPassDescriptor(); passe.colorAttachments[0].texture = dessin.texture; passe.colorAttachments[0].loadAction = .clear; passe.colorAttachments[0].storeAction = .store
        passe.colorAttachments[0].clearColor = MTLClearColor(red: 0x0c / 255, green: 0x0c / 255, blue: 0x0e / 255, alpha: 1)
        guard let k = c.makeRenderCommandEncoder(descriptor: passe) else { return }
        let W = couche.drawableSize.width, H = couche.drawableSize.height
        let a = l > 800 || carres ? Double(l) / Double(h) : max(1, min(2, Double(partage_aspect_millieme(p)) / 1000))
        var x = min(W, H * a), y = x / a; x = x.rounded(); y = y.rounded()
        k.setViewport(MTLViewport(originX: ((W - x) / 2).rounded(), originY: ((H - y) / 2).rounded(), width: x, height: y, znear: 0, zfar: 1))
        var r = Reglage(source: SIMD2(Float(l), Float(h)), sortie: SIMD2(Float(x), Float(y)), mode: rendu == .net ? 0 : rendu == .lisse ? 1 : 2, lignes: Float(h > 400 ? h / 2 : h), melange: u == nil ? 0 : part)
        k.setRenderPipelineState(tuyau); k.setFragmentTexture(t, index: 0); k.setFragmentTexture(u ?? t, index: 1); k.setFragmentBytes(&r, length: MemoryLayout<Reglage>.stride, index: 0)
        k.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); k.endEncoding(); c.present(dessin); c.commit()
        derniere = n; aRefaire = false; dessinees += 1
    }
    // Clavier et souris
    override func keyDown(with e: NSEvent) { if !e.isARepeat { entrees.touche(e.keyCode, true) } }
    override func keyUp(with e: NSEvent) { entrees.touche(e.keyCode, false) }
    override func flagsChanged(with e: NSEvent) { entrees.modificateurs(e) }
    override func mouseDown(with e: NSEvent) { window?.makeFirstResponder(self); if entrees.captive { entrees.bouton(1, true) } else { entrees.capturer(self) } }
    override func mouseUp(with e: NSEvent) { entrees.bouton(1, false) }
    override func rightMouseDown(with e: NSEvent) { if entrees.captive { entrees.bouton(2, true) } }
    override func rightMouseUp(with e: NSEvent) { entrees.bouton(2, false) }
    override func mouseMoved(with e: NSEvent) { entrees.bouger(e) }
    override func mouseDragged(with e: NSEvent) { entrees.bouger(e) }
    override func rightMouseDragged(with e: NSEvent) { entrees.bouger(e) }
    override func updateTrackingAreas() { super.updateTrackingAreas(); trackingAreas.forEach(removeTrackingArea); addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect], owner: self)) }
    override func resignFirstResponder() -> Bool { entrees.liberer(); return super.resignFirstResponder() }
}

struct Ecran: NSViewRepresentable {
    let session: Session, entrees: Entrees, rendu: Rendu, carres: Bool, fluide: Bool
    func makeNSView(context: Context) -> NSView { EcranMetal(session: session, entrees: entrees) ?? NSView() }
    func updateNSView(_ v: NSView, context: Context) { (v as? EcranMetal)?.rendu = rendu; (v as? EcranMetal)?.carres = carres; if (v as? EcranMetal)?.fluide != fluide { (v as? EcranMetal)?.fluide = fluide } }
    static func dismantleNSView(_ v: NSView, coordinator: ()) { (v as? EcranMetal)?.entrees.liberer() }
}
