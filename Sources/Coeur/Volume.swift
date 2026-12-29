import Foundation

/// Lit une disquette ADF ou un disque dur HDF au format AmigaDOS (OFS ou FFS), sans jamais y écrire.
public struct VolumeAmiga {
    public struct Entree: Sendable { public let chemin: String, bloc: Int, octets: Int, dossier: Bool, protection: UInt32 }
    private let d: Data, base: Int, blocs: Int, racine: Int, ffs: Bool
    public let nom: String

    public init?(_ u: URL) {
        guard let d = try? Data(contentsOf: u, options: .alwaysMapped), d.count >= 512 * 1024, d.count <= 1 << 30 else { return nil }
        func l(_ o: Int) -> Int { o >= 0 && o + 4 <= d.count ? Int(d[o]) << 24 | Int(d[o + 1]) << 16 | Int(d[o + 2]) << 8 | Int(d[o + 3]) : 0 }
        var base = 0, n = d.count / 512
        if d.prefix(4) == Data("RDSK".utf8) {                 // table de partitions : la première est le disque système
            let p = l(28) * 512; guard l(p) == 0x50415254 else { return nil }
            let e = p + 128, cylindre = l(e + 12) * l(e + 20), bas = l(e + 36), haut = l(e + 40)
            guard cylindre > 0, cylindre < 1 << 20, haut >= bas, haut < 1 << 20 else { return nil }
            base = bas * cylindre * 512; n = (haut - bas + 1) * cylindre
        }
        guard base + n * 512 <= d.count, l(base) >> 8 == 0x444f53 else { return nil }
        let rond = n > 4096 ? n / 32 * 32 : n
        // Racine au milieu du volume ; un HDF sans table peut compter un cylindre incomplet.
        guard let r = [(2 + n - 1) / 2, (2 + rond - 1) / 2, n / 2, rond / 2].first(where: { l(base + $0 * 512) == 2 && l(base + $0 * 512 + 508) == 1 }) else { return nil }
        self.d = d; self.base = base; blocs = n; racine = r; ffs = l(base) & 1 == 1; nom = Self.texte(d, base + r * 512 + 432)
    }
    private static func texte(_ d: Data, _ o: Int) -> String { let n = min(30, Int(d[o])); return String(data: d[(o + 1)..<(o + 1 + n)], encoding: .isoLatin1) ?? "" }
    private func mot(_ b: Int, _ i: Int) -> Int { let o = base + b * 512 + i * 4; return Int(d[o]) << 24 | Int(d[o + 1]) << 16 | Int(d[o + 2]) << 8 | Int(d[o + 3]) }
    private func bon(_ b: Int) -> Bool { b > 1 && b < blocs }

    /// Tout le contenu, chaque dossier avant ses fichiers. Un volume abîmé donne ce qui reste lisible.
    public func entrees() -> [Entree] {
        var r: [Entree] = [], vus = Set<Int>(), file: [(Int, String)] = [(racine, "")]
        while let (k, p) = file.popLast() {
            for i in 6..<78 {
                var h = mot(k, i)
                while bon(h), vus.insert(h).inserted {
                    let t = mot(h, 127), n = Self.texte(d, base + h * 512 + 432).nomSur, c = p + n
                    if !n.isEmpty {
                        if t == 2 { r.append(Entree(chemin: c, bloc: h, octets: 0, dossier: true, protection: UInt32(mot(h, 80)))); file.append((h, c + "/")) }
                        else if t == 0xffff_fffd { r.append(Entree(chemin: c, bloc: h, octets: mot(h, 81), dossier: false, protection: UInt32(mot(h, 80)))) }
                    }
                    h = mot(h, 124)
                }
            }
        }
        return r
    }
    public func lire(_ e: Entree) -> Data {
        var s = Data(capacity: min(e.octets, d.count)), k = e.bloc, tours = 0
        while bon(k), tours <= blocs, s.count < e.octets {
            for i in stride(from: 77, through: 6, by: -1) { let b = mot(k, i); if bon(b) { let o = base + b * 512; s.append(d[(o + (ffs ? 0 : 24))..<(o + 512)]) } }
            k = mot(k, 126); tours += 1
        }
        return Data(s.prefix(e.octets))
    }
    /// Copie le volume, ou un de ses dossiers, dans un dossier du Mac. Les bits « script » et « pur » vont dans un fichier .uaem, que lit le moteur.
    public func sortir(vers but: URL) throws {
        let fm = FileManager.default; try fm.createDirectory(at: but, withIntermediateDirectories: true)
        for e in entrees() {
            let u = but.appendingPathComponent(e.chemin)
            if e.dossier { try fm.createDirectory(at: u, withIntermediateDirectories: true); continue }
            try lire(e).write(to: u)
            if e.protection & 0xf0 != 0 {
                let lettres = Array("hsparwed").enumerated().map { i, c in let b = e.protection >> (7 - i) & 1; return (i > 3 ? b == 0 : b == 1) ? c : "-" }
                try Data((String(lettres) + " 1993-01-01 12:00:00.00 \n").utf8).write(to: URL(fileURLWithPath: u.path + ".uaem"))
            }
        }
    }
}
