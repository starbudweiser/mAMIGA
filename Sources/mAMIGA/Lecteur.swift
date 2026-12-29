import Coeur
import CoreGraphics
import Vision

/// Lit le texte affiché par l'Amiga avec la reconnaissance de macOS, sans rien envoyer hors du Mac.
enum Lecteur {
    static func lire(_ i: CGImage) async -> [String] {
        await file.passer {
            // Les polices de 8 pixels se lisent mieux agrandies.
            let k = i.width < 1000 ? 2 : 1
            guard let e = CGColorSpace(name: CGColorSpace.sRGB), let c = CGContext(data: nil, width: i.width * k, height: i.height * k, bitsPerComponent: 8, bytesPerRow: 0, space: e, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return [] }
            c.interpolationQuality = .high; c.draw(i, in: CGRect(x: 0, y: 0, width: i.width * k, height: i.height * k)); guard let g = c.makeImage() else { return [] }
            let r = VNRecognizeTextRequest(); r.recognitionLevel = .accurate; r.usesLanguageCorrection = false; r.recognitionLanguages = ["en-US"]
            try? VNImageRequestHandler(cgImage: g).perform([r]); return (r.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        }
    }
    /// Une lecture à la fois : plusieurs de front se ralentissent mutuellement.
    private actor File { func passer<T: Sendable>(_ f: @Sendable () -> T) -> T { f() } }
    private static let file = File()
    static func message(_ i: CGImage) async -> Message? { Lecture.message(await lire(i)) }
}
