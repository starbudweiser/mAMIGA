import AVFoundation
import AVKit
import Combine
import Coeur
import Partage
import PDFKit
import SwiftUI

/// Images Amiga (IFF ILBM : palette, EHB, HAM6, HAM8). Tout est borné : le fichier n'est pas de confiance.
enum Ilbm {
    static func lire(_ d: Data) -> CGImage? {
        let b = [UInt8](d.prefix(32 << 20)); guard b.count > 12, b[0..<4].elementsEqual("FORM".utf8), b[8..<12].elementsEqual("ILBM".utf8) || b[8..<12].elementsEqual("PBM ".utf8) else { return nil }
        let pbm = b[8] == 0x50; func m(_ o: Int) -> Int { Int(b[o]) << 8 | Int(b[o + 1]) }; func l(_ o: Int) -> Int { m(o) << 16 | m(o + 2) }
        var o = 12, w = 0, h = 0, n = 0, masque = 0, comp = 0, pal: [(UInt8, UInt8, UInt8)] = [], mode = 0, corps: Range<Int>?
        while o + 8 <= b.count { let t = String(decoding: b[o..<o + 4], as: UTF8.self), k = l(o + 4), f = min(b.count, o + 8 + k); if f < o + 8 { break }
            switch t { case "BMHD" where k >= 20: w = m(o + 8); h = m(o + 10); n = Int(b[o + 16]); masque = Int(b[o + 17]); comp = Int(b[o + 18])
            case "CMAP": pal = stride(from: o + 8, to: f - 2, by: 3).prefix(256).map { (b[$0], b[$0 + 1], b[$0 + 2]) }
            case "CAMG" where k >= 4: mode = l(o + 8)
            case "BODY": corps = o + 8..<f
            default: break }; if corps != nil { break }; o += 8 + k + (k & 1) }
        guard let c = corps, w > 0, h > 0, w <= 8192, h <= 8192, w * h < 40_000_000, (1...8).contains(n) || n == 24, comp <= 1 else { return nil }
        let ligne = pbm ? (w + 1) & ~1 : ((w + 15) / 16) * 2, plans = pbm ? 1 : n + (masque == 1 ? 1 : 0); var i = c.lowerBound, px = [UInt32](repeating: 0xff00_0000, count: w * h), r = [UInt8](repeating: 0, count: ligne * plans)
        let ham = mode & 0x800 != 0 && (n == 6 || n == 8), ehb = mode & 0x80 != 0 && n == 6 && !ham; while pal.count < 256 { pal.append(pal.count >= 32 && ehb && pal.count < 64 ? (pal[pal.count - 32].0 / 2, pal[pal.count - 32].1 / 2, pal[pal.count - 32].2 / 2) : { let g = UInt8(min(255, pal.count * 255 / max(1, (1 << min(8, n)) - 1))); return (g, g, g) }()) }
        if ehb { for k in 32..<64 { pal[k] = (pal[k - 32].0 / 2, pal[k - 32].1 / 2, pal[k - 32].2 / 2) } }
        for y in 0..<h {
            for p in 0..<plans { var x = 0; if comp == 0 { while x < ligne, i < c.upperBound { r[p * ligne + x] = b[i]; x += 1; i += 1 } } else { while x < ligne, i < c.upperBound { let v = Int(Int8(bitPattern: b[i])); i += 1; if v >= 0 { for _ in 0...v where i < c.upperBound { if x < ligne { r[p * ligne + x] = b[i]; x += 1 }; i += 1 } } else if v != -128, i < c.upperBound { for _ in 0..<(1 - v) where x < ligne { r[p * ligne + x] = b[i]; x += 1 }; i += 1 } } } }
            var a: (UInt8, UInt8, UInt8) = pal[0]
            for x in 0..<w { var v = 0; if pbm { v = Int(r[x]) } else { for p in 0..<n { v |= Int(r[p * ligne + x >> 3] >> (7 - UInt8(x & 7)) & 1) << p } }
                if n == 24 { a = (UInt8(v & 255), UInt8(v >> 8 & 255), UInt8(v >> 16 & 255)) } else if ham { let s = n - 2, q = v & ((1 << s) - 1), e = UInt8(n == 6 ? q * 17 : q << 2 | q >> 4); switch v >> s { case 0: a = pal[q]; case 1: a.2 = e; case 2: a.0 = e; default: a.1 = e } } else { a = pal[v] }
                px[y * w + x] = 0xff00_0000 | UInt32(a.0) << 16 | UInt32(a.1) << 8 | UInt32(a.2) } }
        guard let f = CGDataProvider(data: Data(bytes: px, count: px.count * 4) as CFData), let s = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: s, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), provider: f, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}
/// Écoute d'un module sans démarrer de machine. Le verrou n'est jamais attendu dans le fil audio.
final class Jukebox: @unchecked Sendable {
    private let moteur = AVAudioEngine(), module: OpaquePointer; private var noeud: AVAudioSourceNode!; private let verrou = NSLock(); private var enPause = false
    init?(_ d: Data) {
        guard let m = d.withUnsafeBytes({ module_ouvrir($0.bindMemory(to: UInt8.self).baseAddress, d.count, 48_000) }), let f = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2) else { return nil }; module = m
        noeud = AVAudioSourceNode(format: f) { [unowned self] _, _, n, s in let b = UnsafeMutableAudioBufferListPointer(s); guard let g = b[0].mData?.assumingMemoryBound(to: Float.self), let d = b[1].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            if self.enPause || !self.verrou.try() { memset(g, 0, Int(n) * 4); memset(d, 0, Int(n) * 4); return noErr }; _ = module_jouer(self.module, g, d, Int32(n)); self.verrou.unlock(); return noErr }
        moteur.attach(noeud); moteur.connect(noeud, to: moteur.mainMixerNode, format: f); do { try moteur.start() } catch { return nil }
    }
    deinit { moteur.stop(); moteur.detach(noeud); module_fermer(module) }
    var titre: String { String(cString: module_titre(module)).trimmingCharacters(in: .whitespaces) }
    var voies: Int { Int(module_voies(module)) }; var position: Int { verrou.withLock { Int(module_position(module)) } }; var longueur: Int { Int(module_longueur(module)) }
    func aller(_ p: Int) { verrou.withLock { module_aller(module, Int32(p)) } }
    func pause(_ v: Bool) { enPause = v }
    func volume(_ v: Float) { moteur.mainMixerNode.outputVolume = v }
}
/// Lecteur vidéo de macOS, avec ses commandes.
struct VideoVue: NSViewRepresentable { let lecteur: AVPlayer
    func makeNSView(context: Context) -> AVPlayerView { let v = AVPlayerView(); v.controlsStyle = .inline; v.showsFullScreenToggleButton = true; v.player = lecteur; return v }
    func updateNSView(_ v: AVPlayerView, context: Context) { if v.player !== lecteur { v.player = lecteur } }
    static func dismantleNSView(_ v: AVPlayerView, coordinator: ()) { v.player?.pause(); v.player = nil }
}
struct DocumentVue: NSViewRepresentable { let document: PDFDocument
    func makeNSView(context: Context) -> PDFView { let v = PDFView(); v.autoScales = true; v.backgroundColor = .black; v.document = document; return v }
    func updateNSView(_ v: PDFView, context: Context) { if v.document !== document { v.document = document } }
}
struct MediaVue: View {
    @Environment(Appli.self) private var a; let t: Titre
    @State private var musique: Jukebox?; @State private var image: NSImage?; @State private var video: AVPlayer?; @State private var document: PDFDocument?; @State private var noms: [URL] = []; @State private var actif = 0; @State private var pause = false; @State private var position = 0; @State private var echec = false; @State private var charge = true
    private let horloge = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()
    var body: some View {
        VStack(spacing: 0) {
            Text(t.nom).police(19, .bold).foregroundStyle(C.titre).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading); Text([t.auteur, t.source, noms.indices.contains(actif) ? noms[actif].lastPathComponent : ""].filter { !$0.isEmpty }.joined(separator: " · ")).secondaire(13).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 2)
            Group { if charge { Attente(titre: L("prepare"), detail: t.nom, part: -1) } else if let i = image { Image(nsImage: i).resizable().interpolation(i.size.width < 640 ? .none : .high).aspectRatio(contentMode: .fit).frame(maxWidth: .infinity, maxHeight: 440).background(C.nuit).clipShape(RoundedRectangle(cornerRadius: M.ligne)) }
                else if let v = video { VideoVue(lecteur: v).aspectRatio(4 / 3, contentMode: .fit).frame(maxWidth: .infinity, maxHeight: 470).clipShape(RoundedRectangle(cornerRadius: M.ligne)) }
                else if let d = document { DocumentVue(document: d).frame(maxWidth: .infinity).frame(height: 520).clipShape(RoundedRectangle(cornerRadius: M.ligne)) }
                else if let m = musique { VStack(alignment: .leading, spacing: 10) { HStack { Tuile(symbole: "music.note", couleurs: C.pastel(.musique), taille: 44); VStack(alignment: .leading) { Text(m.titre.isEmpty ? t.nom : m.titre).police(14, .semibold).foregroundStyle(C.titre); Text(L("module.d", m.voies)).secondaire() }; Spacer(); Button(L(pause ? "reprendre" : "pause")) { pause.toggle(); m.pause(pause) }.buttonStyle(Bouton(genre: .principal, largeur: 110)) }
                    Slider(value: Binding(get: { Double(position) }, set: { position = Int($0); m.aller(position) }), in: 0...Double(max(1, m.longueur - 1))).tint(C.accent).accessibilityLabel(L("position")) }.padding(14).background(RoundedRectangle(cornerRadius: M.ligne).fill(C.surface)) }
                else if echec { Echec(titre: L("media.non"), detail: L("media.non.d")) } }.padding(.top, 14)
            HStack(spacing: 8) { if noms.count > 1 { Button(L("precedent")) { ouvrir((actif + noms.count - 1) % noms.count) }.buttonStyle(Bouton(fond: C.controleH)); Button(L("suivant")) { ouvrir((actif + 1) % noms.count) }.buttonStyle(Bouton(fond: C.controleH)); Text("\(actif + 1) / \(noms.count)").secondaire().monospacedDigit() }; Spacer(); Button(L("fermer")) { a.feuille = nil }.buttonStyle(.principal).keyboardShortcut(.cancelAction) }.padding(.top, 16)
        }.task { await charger() }.onReceive(horloge) { _ in if let m = musique, !pause { position = m.position } }.onDisappear { musique = nil; video?.pause(); video = nil; document = nil }
    }
    private func charger() async {
        let p = a.preparation, t = t
        noms = await Task.detached { () -> [URL] in
            guard let d = try? p.contenuMedia(t) else { return [] }
            if t.nature == .video || t.nature == .document, !d.hasDirectoryPath { return FileManager.default.isReadableFile(atPath: d.path) ? [d] : [] }
            return (FileManager.default.enumerator(at: d, includingPropertiesForKeys: [.isRegularFileKey], options: .skipsHiddenFiles)?.compactMap { $0 as? URL } ?? []).filter { u in (try? u.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true && Self.lisible(u) }.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }.prefix(500).map { $0 }
        }.value
        charge = false; if noms.isEmpty { echec = true } else { ouvrir(0) }
        a.biblio.modifier(t.id) { $0.lance = Date() }; a.rafraichir()
    }
    nonisolated static func lisible(_ u: URL) -> Bool { guard let h = try? FileHandle(forReadingFrom: u), let d = try? h.read(upToCount: 1084) else { return false }; try? h.close(); if d.count == 1084, ["M.K.", "M!K!", "FLT4", "4CHN", "6CHN", "8CHN"].contains(String(decoding: d.suffix(4), as: UTF8.self)) { return true }; if d.starts(with: Data("FORM".utf8)), d.count > 12 { return true }; return d.starts(with: [0xff, 0xd8, 0xff]) || d.starts(with: [0x89, 0x50, 0x4e, 0x47]) || d.starts(with: Data("GIF8".utf8)) }
    private func ouvrir(_ i: Int) {
        actif = i; musique = nil; image = nil; echec = false; pause = false; position = 0; video?.pause(); video = nil; document = nil
        if t.nature == .video { let l = AVPlayer(url: noms[i]); l.volume = Float(a.reglages.volume); l.isMuted = ProcessInfo.processInfo.environment["MAMIGA_ESSAI"] != nil; video = l; l.play(); return }
        if t.nature == .document { document = PDFDocument(url: noms[i]); echec = document == nil; return }
        guard let d = try? Data(contentsOf: noms[i], options: .mappedIfSafe) else { echec = true; return }
        if let c = Ilbm.lire(d) { image = NSImage(cgImage: c, size: NSSize(width: c.width, height: c.height)) } else if let j = Jukebox(d) { j.volume(Float(a.reglages.volume)); musique = j } else if let s = CGImageSourceCreateWithData(d as CFData, nil), let c = CGImageSourceCreateThumbnailAtIndex(s, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 2400] as CFDictionary) { image = NSImage(cgImage: c, size: NSSize(width: c.width, height: c.height)) } else { echec = true }
    }
}
