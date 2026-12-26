import Foundation
import zlib

/// Lecture directe des ZIP ordinaires, sans lancer bsdtar pour chaque archive. Tout ce qui sort de l'ordinaire
/// (chiffrement, ZIP64, autre compression, nom ambigu) rend nil et reste confié à bsdtar.
struct Zip {
    struct Entree { let nom: String, octets: Int64, tasse: Int, methode: Int, place: Int, crc: UInt32 }
    let d: Data, entrees: [Entree]

    init?(_ u: URL) {
        guard let d = try? Data(contentsOf: u, options: .mappedIfSafe), d.count > 30, d.starts(with: [0x50, 0x4b, 3, 4]) else { return nil }
        func n(_ o: Int, _ k: Int) -> Int { (0..<k).reduce(0) { $0 | Int(d[o + $1]) << (8 * $1) } }
        // Fin du répertoire central, dans les 64 derniers kilo-octets.
        var f = d.count - 22; let bas = max(0, d.count - 65_557)
        while f >= bas, !(d[f] == 0x50 && d[f + 1] == 0x4b && d[f + 2] == 5 && d[f + 3] == 6) { f -= 1 }
        guard f >= bas, f >= 0 else { return nil }
        let total = n(f + 10, 2); var o = n(f + 16, 4); guard total < 0xffff, o < d.count, n(f + 4, 2) == 0 else { return nil }
        var l: [Entree] = []; l.reserveCapacity(total)
        for _ in 0..<total {
            guard o + 46 <= d.count, n(o, 4) == 0x0201_4b50 else { return nil }
            let drapeaux = n(o + 8, 2), m = n(o + 10, 2), tasse = n(o + 20, 4), octets = n(o + 24, 4), ln = n(o + 28, 2), place = n(o + 42, 4), attributs = n(o + 38, 4) >> 16
            guard drapeaux & 1 == 0, m == 0 || m == 8, tasse < 0xffff_ffff, octets < 0xffff_ffff, o + 46 + ln <= d.count, attributs & 0xf000 != 0xa000 else { return nil }
            let brut = d.subdata(in: o + 46..<o + 46 + ln); guard drapeaux & 0x800 != 0 || brut.allSatisfy({ $0 < 0x80 }), let nom = String(data: brut, encoding: .utf8), !nom.contains("\0"), !nom.contains("\n") else { return nil }
            if !nom.hasSuffix("/") { l.append(Entree(nom: nom, octets: Int64(octets), tasse: tasse, methode: m, place: place, crc: UInt32(n(o + 16, 4)))) }
            o += 46 + ln + n(o + 30, 2) + n(o + 32, 2)
        }
        self.d = d; entrees = l
    }

    /// Écrit une entrée dans `vers`. La taille annoncée est un plafond : une bombe s'arrête là. La somme de contrôle est vérifiée.
    func extraire(_ e: Entree, vers: URL) throws {
        func n(_ o: Int, _ k: Int) -> Int { (0..<k).reduce(0) { $0 | Int(d[o + $1]) << (8 * $1) } }
        let abime = ErreurAmiga("err.archive", e.nom)
        guard e.place + 30 <= d.count, n(e.place, 4) == 0x0403_4b50 else { throw abime }
        let o = e.place + 30 + n(e.place + 26, 2) + n(e.place + 28, 2); guard o + e.tasse <= d.count else { throw abime }
        guard FileManager.default.createFile(atPath: vers.path, contents: nil, attributes: [.posixPermissions: 0o644]) else { throw ErreurAmiga("err.ecrire") }
        let s = try FileHandle(forWritingTo: vers); defer { try? s.close() }
        var ecrits: Int64 = 0, crc = crc32(0, nil, 0)
        func ecrire(_ p: UnsafeRawBufferPointer) throws { ecrits += Int64(p.count); guard ecrits <= e.octets else { throw abime }; crc = crc32(crc, p.bindMemory(to: UInt8.self).baseAddress, uInt(p.count)); try s.write(contentsOf: Data(p)) }
        try d.withUnsafeBytes { (tout: UnsafeRawBufferPointer) in
            let src = UnsafeRawBufferPointer(rebasing: tout[o..<o + e.tasse])
            if e.methode == 0 { var i = 0; while i < src.count { let k = min(src.count - i, 1 << 20); try ecrire(UnsafeRawBufferPointer(rebasing: src[i..<i + k])); i += k }; return }
            guard e.tasse > 0 else { return }
            var z = z_stream(); guard inflateInit2_(&z, -15, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK else { throw abime }; defer { inflateEnd(&z) }
            z.next_in = UnsafeMutablePointer(mutating: src.bindMemory(to: UInt8.self).baseAddress!); z.avail_in = uInt(src.count)
            var b = [UInt8](repeating: 0, count: 1 << 18)
            while true {
                let r = b.withUnsafeMutableBufferPointer { q -> Int32 in z.next_out = q.baseAddress; z.avail_out = uInt(q.count); return inflate(&z, Z_NO_FLUSH) }, k = b.count - Int(z.avail_out)
                if k > 0 { try b.withUnsafeBytes { try ecrire(UnsafeRawBufferPointer(rebasing: $0[0..<k])) } }
                if r == Z_STREAM_END { break }; guard r == Z_OK, k > 0 || z.avail_in > 0 else { throw abime }
            }
        }
        guard ecrits == e.octets, UInt32(crc) == e.crc else { throw abime }
    }
}
