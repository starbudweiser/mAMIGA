import Foundation

/// Archives : ZIP, LHA/LZH, 7z, RAR, GZ. L'extraction passe par bsdtar (libarchive, fourni par macOS), dans un processus
/// à part qui refuse les chemins absolus, « .. » et les liens qui sortent du dossier.
public enum Archives {
    public struct Membre: Sendable, Equatable { public let nom: String; public let octets: Int64 }
    public static let maxOctets: Int64 = 4 << 30
    public static let maxMembres = 60_000
    public static let profondeur = 4

    @discardableResult
    static func executer(_ outil: String, _ args: [String], delai: TimeInterval = 600, limite: Int = 32 << 20) throws -> Data {
        let p = Process(); p.executableURL = URL(fileURLWithPath: outil); p.arguments = args
        p.environment = ["LC_ALL": "en_US.UTF-8", "PATH": "/usr/bin:/bin"]
        let sortie = Pipe(), erreurs = Pipe(); p.standardOutput = sortie; p.standardError = erreurs; p.standardInput = FileHandle.nullDevice
        try p.run()
        // Sans « weak », l'attente garderait le processus et ses tubes ouverts dix minutes : les descripteurs s'épuisent sur une grande collection.
        let garde = DispatchWorkItem { [weak p] in if let p, p.isRunning { p.terminate() } }
        defer { garde.cancel(); try? sortie.fileHandleForReading.close(); try? erreurs.fileHandleForReading.close() }
        DispatchQueue.global().asyncAfter(deadline: .now() + delai, execute: garde)
        var msg = Data(); let g = DispatchGroup(); g.enter()
        DispatchQueue.global().async { msg = erreurs.fileHandleForReading.readDataToEndOfFile(); g.leave() }
        var d = Data()
        while let bloc = try sortie.fileHandleForReading.read(upToCount: 1 << 16), !bloc.isEmpty {
            d.append(bloc); if d.count > limite { p.terminate(); throw ErreurAmiga("err.archive.grosse") }
        }
        p.waitUntilExit(); g.wait()
        guard p.terminationStatus == 0 else { throw ErreurAmiga("err.archive", Archives.motif(msg)) }
        return d
    }

    static func motif(_ m: Data) -> String {
        let l = String(decoding: m.prefix(400), as: UTF8.self).split(separator: "\n").first.map(String.init) ?? ""
        return String(l.replacingOccurrences(of: "bsdtar: ", with: "").replacingOccurrences(of: "Error opening archive: ", with: "").prefix(160))
    }
    /// Les noms des LHA d'Aminet sont en Latin-1 ; sans cette option, APFS les refuse.
    static func jeu(_ u: URL) -> [String] {
        guard let h = try? FileHandle(forReadingFrom: u) else { return [] }; defer { try? h.close() }
        let t = (try? h.read(upToCount: 7)) ?? Data()
        return t.count == 7 && t[2] == 0x2d && t[6] == 0x2d ? ["--options", "lha:hdrcharset=ISO-8859-1"] : []
    }
    /// libarchive refuse les LHA de niveau 1 ou 2 dont l'attribut n'est pas 0x20, courants sur Aminet. L'octet et sa somme
    /// de contrôle sont corrigés dans une copie ; l'original n'est jamais touché.
    /// Il s'arrête aussi sur un membre sans nom (niveau 0 dans Picasso96.lha, niveau 1 et vide dans Scalos) : ces membres sont retirés de la copie.
    static func redresse<T>(_ u: URL, _ f: (URL) throws -> T) throws -> T {
        guard !jeu(u).isEmpty, let d = try? Data(contentsOf: u, options: .alwaysMapped) else { return try f(u) }
        var aCorriger: [(Int, [UInt8])] = [], sansNom: [Range<Int>] = [], o = 0; let n = d.count
        while o + 24 < n, d[o + 2] == 0x2d, d[o + 6] == 0x2d, aCorriger.count <= maxMembres {
            func le(_ i: Int, _ k: Int) -> Int { (0..<k).reduce(0) { $0 | Int(d[i + $1]) << (8 * $1) } }
            let niveau = d[o + 20], paquet = le(o + 7, 4)
                        let saut = niveau <= 1 ? Int(d[o]) + 2 + paquet : niveau == 2 ? le(o, 2) + paquet : 0
            if saut < 21 { break }
            if niveau == 0 || niveau == 1 && le(o + 11, 4) == 0, d[o + 21] == 0, o + saut <= n { sansNom.append(o..<o + saut); o += saut; continue }
            if d[o + 19] != 0x20 {
                if niveau == 1 { aCorriger.append((o + 1, [d[o + 1] &+ (0x20 &- d[o + 19])])); aCorriger.append((o + 19, [0x20])) }
                else if niveau == 2, o + le(o, 2) <= n {
                    var e = [UInt8](d[o..<o + le(o, 2)]), x = 24, crc: Int?           // en-têtes étendus : taille, type, données
                    while x + 5 <= e.count { let k = Int(e[x]) | Int(e[x + 1]) << 8; if k < 3 { break }; if e[x + 2] == 0 { crc = x + 3; break }; x += k }
                    e[19] = 0x20; aCorriger.append((o + 19, [0x20]))
                    if let c = crc { e[c] = 0; e[c + 1] = 0; let v = crc16(e); aCorriger.append((o + c, [UInt8(v & 255), UInt8(v >> 8)])) }
                }
            }
            o += saut
        }
        if aCorriger.isEmpty, sansNom.isEmpty { return try f(u) }
        try placeLibre(Int64(n), pour: FileManager.default.temporaryDirectory)
        let c = FileManager.default.temporaryDirectory.appendingPathComponent("mamiga-" + UUID().uuidString + ".lha"); defer { try? FileManager.default.removeItem(at: c) }
        if sansNom.isEmpty { try FileManager.default.copyItem(at: u, to: c) }
        else {
            var x = Data(d); for (p, v) in aCorriger { x.replaceSubrange(p..<p + v.count, with: v) }; for r in sansNom.reversed() { x.removeSubrange(r) }
            try x.write(to: c); return try f(c)
        }
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: c.path)
        let h = try FileHandle(forWritingTo: c); defer { try? h.close() }
        for (p, v) in aCorriger { try h.seek(toOffset: UInt64(p)); try h.write(contentsOf: Data(v)) }
        return try f(c)
    }
    static func crc16(_ b: [UInt8]) -> UInt16 { b.reduce(UInt16(0)) { c, x in (0..<8).reduce(c ^ UInt16(x)) { v, _ in v & 1 == 1 ? v >> 1 ^ 0xA001 : v >> 1 } } }
    /// Contenu d'une archive, sans rien extraire.
    public static func membres(_ u: URL) throws -> [Membre] { try redresse(u, lister) }
    private static func lister(_ u: URL) throws -> [Membre] {
        if let z = Zip(u) {
            guard z.entrees.count <= maxMembres, z.entrees.reduce(0, { $0 + $1.octets }) <= maxOctets else { throw ErreurAmiga("err.archive.grosse") }
            return z.entrees.map { Membre(nom: $0.nom, octets: $0.octets) }
        }
        let d = try executer("/usr/bin/bsdtar", ["-tvf", u.path] + jeu(u), delai: 120)
        var r: [Membre] = [], total: Int64 = 0
        // Droits, liens, propriétaire, groupe, taille, mois, jour, heure ou année, nom. Les noms latins des LHA ne sont pas en UTF-8.
        for ligne in d.split(separator: 10) where ligne.first != UInt8(ascii: "d") {
            let t = String(data: Data(ligne), encoding: .utf8) ?? String(decoding: ligne, as: Unicode.UTF8.self)
            let c = t.split(separator: " ", maxSplits: 8, omittingEmptySubsequences: true)
            guard c.count == 9, let n = Int64(c[4]) else { continue }
            total += n; r.append(Membre(nom: String(c[8]), octets: n))
            if total > maxOctets || r.count > maxMembres { throw ErreurAmiga("err.archive.grosse") }
        }
        return r
    }

    /// Extrait tout dans `vers` (créé au besoin), après contrôle des tailles annoncées et de la place libre.
    public static func extraire(_ u: URL, vers: URL) throws { try redresse(u) { try extraireTout($0, vers: vers) } }
    private static func extraireTout(_ u: URL, vers: URL) throws {
        let total = try lister(u).reduce(0) { $0 + $1.octets }
        try placeLibre(total, pour: vers)
        try FileManager.default.createDirectory(at: vers, withIntermediateDirectories: true)
        do { try executer("/usr/bin/bsdtar", ["-xf", u.path, "-C", vers.path, "--no-same-owner", "--no-same-permissions", "--no-xattrs", "--no-acls"] + jeu(u)) }
        catch { try? FileManager.default.removeItem(at: vers); throw error }        // rien d'à moitié extrait
        try assainir(vers)
    }
    /// Extrait un seul membre dans un fichier.
    public static func extraire(_ membre: String, de u: URL, vers: URL) throws { try redresse(u) { try extraireUn(membre, de: $0, vers: vers) } }
    private static func extraireUn(_ membre: String, de u: URL, vers: URL) throws {
        guard let m = try lister(u).first(where: { $0.nom == membre }) else { throw ErreurAmiga("err.archive", membre) }
        try placeLibre(m.octets, pour: vers.deletingLastPathComponent())
        if let z = Zip(u), let e = z.entrees.first(where: { $0.nom == membre }) {
            let t = vers.deletingLastPathComponent().appendingPathComponent(UUID().uuidString); defer { try? FileManager.default.removeItem(at: t) }
            try z.extraire(e, vers: t); try? FileManager.default.removeItem(at: vers); try FileManager.default.moveItem(at: t, to: vers); return
        }
        let tmp = vers.deletingLastPathComponent().appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }
        // Les caractères spéciaux des motifs de bsdtar sont neutralisés.
        let motif = membre.replacingOccurrences(of: "([\\\\*?\\[\\]])", with: "\\\\$1", options: .regularExpression)
        try executer("/usr/bin/bsdtar", ["-xf", u.path, "-C", tmp.path, "--no-same-owner", "--no-same-permissions"] + jeu(u) + ["--", motif])
        try assainir(tmp)
        guard let e = FileManager.default.enumerator(at: tmp, includingPropertiesForKeys: [.isRegularFileKey]),
              let f = e.compactMap({ $0 as? URL }).first(where: { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true })
        else { throw ErreurAmiga("err.archive", membre) }
        try? FileManager.default.removeItem(at: vers)
        try FileManager.default.moveItem(at: f, to: vers)
    }
    /// Début d'un membre, sans déplier le reste : l'outil est arrêté dès que le compte y est.
    static func tete(_ membre: String, de u: URL, octets n: Int) throws -> Data {
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/bsdtar"); p.environment = ["LC_ALL": "en_US.UTF-8", "PATH": "/usr/bin:/bin"]
        p.arguments = ["-xOf", u.path, "--", membre.replacingOccurrences(of: "([\\\\*?\\[\\]])", with: "\\\\$1", options: .regularExpression)]
        let s = Pipe(); p.standardOutput = s; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice; try p.run()
        defer { try? s.fileHandleForReading.close(); if p.isRunning { p.terminate() }; p.waitUntilExit() }
        var d = Data(); while d.count < n, let b = try s.fileHandleForReading.read(upToCount: n - d.count), !b.isEmpty { d.append(b) }
        return d
    }
    /// Déplie les cabinets (.cab) rangés dans un installeur Windows, sans rien exécuter.
    public static func cabinets(_ u: URL, vers: URL) throws {
        let d = try Data(contentsOf: u, options: .alwaysMapped), marque = Data("MSCF\0\0\0\0".utf8); var o = d.startIndex, k = 0
        try FileManager.default.createDirectory(at: vers, withIntermediateDirectories: true)
        while k < 64, let r = d.range(of: marque, in: o..<d.endIndex) {
            o = r.upperBound; guard r.lowerBound + 36 <= d.endIndex else { break }
            let n = (0..<4).reduce(0) { $0 | Int(d[r.lowerBound + 8 + $1]) << (8 * $1) }; guard n > 36, n <= d.endIndex - r.lowerBound else { continue }
            let c = vers.deletingLastPathComponent().appendingPathComponent("cabinet-\(k).cab"); try d[r.lowerBound..<r.lowerBound + n].write(to: c); defer { try? FileManager.default.removeItem(at: c) }
            if (try? extraire(c, vers: vers.appendingPathComponent("\(k)"))) != nil { o = r.lowerBound + n }; k += 1
        }
        if k == 0 { try extraire(u, vers: vers.appendingPathComponent("0")) }
    }
    /// Décompresse un .gz (disquettes ADZ, disques HDZ).
    public static func gunzip(_ u: URL, vers: URL) throws {
        try placeLibre(1 << 20, pour: vers.deletingLastPathComponent())
        guard let f = gzopen(u.path, "rb") else { throw ErreurAmiga("err.archive") }
        defer { gzclose(f) }
        FileManager.default.createFile(atPath: vers.path, contents: nil)
        let s = try FileHandle(forWritingTo: vers); defer { try? s.close() }
        var b = [UInt8](repeating: 0, count: 1 << 18), total: Int64 = 0
        while true {
            let n = gzread(f, &b, UInt32(b.count))
            if n < 0 { throw ErreurAmiga("err.archive") }
            if n == 0 { break }
            total += Int64(n); if total > maxOctets { throw ErreurAmiga("err.archive.grosse") }
            try s.write(contentsOf: Data(b[0..<Int(n)]))
        }
    }
    static func placeLibre(_ octets: Int64, pour u: URL) throws {
        var d = u; while !FileManager.default.fileExists(atPath: d.path), d.path != "/" { d.deleteLastPathComponent() }
        if let v = try? d.resourceValues(forKeys: [.volumeAvailableCapacityKey]).volumeAvailableCapacity, Int64(v) < octets + 50_000_000 { throw ErreurAmiga("err.place") }
    }
    /// Retire les liens symboliques et rend tout lisible : un titre ne doit rien atteindre hors de son dossier.
    static func assainir(_ d: URL) throws {
        let fm = FileManager.default
        guard let e = fm.enumerator(at: d, includingPropertiesForKeys: [.isSymbolicLinkKey, .isDirectoryKey]) else { return }
        for case let u as URL in e {
            let v = try? u.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey])
            if v?.isSymbolicLink == true { try? fm.removeItem(at: u) }
            else { try? fm.setAttributes([.posixPermissions: v?.isDirectory == true ? 0o755 : 0o644], ofItemAtPath: u.path) }
        }
    }
}
import zlib
