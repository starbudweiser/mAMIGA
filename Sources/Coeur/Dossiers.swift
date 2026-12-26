import Foundation

/// Emplacements de l'appli. Rien n'est écrit en dur : le dossier Amiga est un réglage.
public struct Dossiers: Sendable {
    public let donnees: URL
    public init(donnees: URL) {
        self.donnees = donnees
        for d in [titres, parties, moteur, vignettes, temporaire] { try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true) }
    }
    public static func parDefaut(_ paquet: String) -> Dossiers {
        let nom = paquet.hasSuffix(".dev") ? "mAMIGA Dev" : paquet.hasSuffix(".test") ? "mAMIGA Test" : "mAMIGA"
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return Dossiers(donnees: base.appendingPathComponent(nom, isDirectory: true))
    }
    public var titres: URL { donnees.appendingPathComponent("Titres", isDirectory: true) }
    public var parties: URL { donnees.appendingPathComponent("Parties", isDirectory: true) }
    public var moteur: URL { donnees.appendingPathComponent("Moteur", isDirectory: true) }
    public var vignettes: URL { donnees.appendingPathComponent("Vignettes", isDirectory: true) }
    public var temporaire: URL { donnees.appendingPathComponent("Temporaire", isDirectory: true) }
    public var catalogue: URL { donnees.appendingPathComponent("catalogue.sqlite") }
    public var bibliotheque: URL { donnees.appendingPathComponent("bibliotheque.json") }
    public var index: URL { donnees.appendingPathComponent("index.json") }
    public var machines: URL { donnees.appendingPathComponent("machines.json") }
    public var aros: URL { donnees.appendingPathComponent("AROS", isDirectory: true) }

    /// Dossier de travail neuf, à l'abri des noms piégés.
    public func neuf() throws -> URL {
        let u = temporaire.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }
    /// Vide les restes d'une session interrompue.
    public func nettoyer() {
        for u in (try? FileManager.default.contentsOfDirectory(at: temporaire, includingPropertiesForKeys: nil)) ?? [] { try? FileManager.default.removeItem(at: u) }
    }
}

public extension String {
    /// Nom de fichier sûr : ni chemin, ni caractère de contrôle, ni nom caché.
    var nomSur: String {
        var s = precomposedStringWithCanonicalMapping.components(separatedBy: CharacterSet(charactersIn: "/:\\").union(.controlCharacters)).joined(separator: "-")
        while s.hasPrefix(".") { s.removeFirst() }
        s = String(s.prefix(180)).trimmingCharacters(in: .whitespaces)
        return s.isEmpty ? "sans-nom" : s
    }
}
public extension Data {
    var empreinte: UInt32 { withUnsafeBytes { b in
        guard let p = b.bindMemory(to: UInt8.self).baseAddress else { return 0 }
        var c = crc32(0, nil, 0), i = 0
        while i < b.count { let n = Swift.min(b.count - i, 1 << 30); c = crc32(c, p + i, uInt(n)); i += n }
        return UInt32(c)
    } }
}
import zlib
