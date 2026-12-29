import Foundation

/// Passage des images de l'Amiga, 50 par seconde, à celles d'un écran qui n'en est pas un multiple.
public enum Cadence {
    /// Image à montrer et part de la suivante. Avance de f/écran à chaque affichage, une image derrière le moteur.
    public static func pas(_ place: inout Double, derniere n: UInt32, images f: Double, ecran: Double) -> (UInt32, Float) {
        let a = f / ecran; place += a
        // `place` marque la fin de l'affichage : au-delà de la dernière image, ou trop en retard, on se recale.
        let fin = Double(n) + 1; if place > fin || place < fin - 1.7 { place = fin - 0.5 } else { place += (fin - 0.75 - place) * 0.02 }
        let k = floor(place), part = min(1, max(0, (place - k) / a)), net = min(1, max(0, (part - 0.5) * 1.7 + 0.5))
        return part >= 1 ? (UInt32(k), 0) : (UInt32(max(1, k - 1)), Float(net))
    }
}
