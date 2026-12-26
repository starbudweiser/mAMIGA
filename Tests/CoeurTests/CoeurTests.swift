import XCTest
@testable import Coeur

final class CoeurTests: XCTestCase {
    var base: URL!, d: Dossiers!, racine: URL!
    static let projet = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    override func setUpWithError() throws {
        base = FileManager.default.temporaryDirectory.appendingPathComponent("mamiga-" + UUID().uuidString); racine = base.appendingPathComponent("Amiga, essai é")
        try FileManager.default.createDirectory(at: racine, withIntermediateDirectories: true); d = Dossiers(donnees: base.appendingPathComponent("donnees"))
        Langue.dossier = Self.projet.appendingPathComponent("Resources/Langues"); Langue.choisir("fr")
    }
    override func tearDown() { try? FileManager.default.removeItem(at: base) }
    var roms: [RomConnue] { try! JSONDecoder().decode([RomConnue].self, from: Data(contentsOf: Self.projet.appendingPathComponent("Resources/roms.json"))) }

    func adf(_ n: UInt8) -> Data { var x = Data("DOS\0".utf8) + Data(repeating: n, count: 512); x.append(Data(count: 901_120 - x.count)); return x }
    func ecrire(_ c: String, _ b: Data) throws { let u = racine.appendingPathComponent(c); try FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true); try b.write(to: u) }
    func zip(_ m: [(String, Data)]) throws -> Data {
        let t = base.appendingPathComponent(UUID().uuidString); try FileManager.default.createDirectory(at: t, withIntermediateDirectories: true)
        for (n, b) in m { let u = t.appendingPathComponent(n); try FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true); try b.write(to: u) }
        let z = base.appendingPathComponent(UUID().uuidString + ".zip")
        try Archives.executer("/usr/bin/bsdtar", ["--format", "zip", "-cf", z.path, "-C", t.path] + Set(m.map { String($0.0.split(separator: "/")[0]) }).sorted()); return try Data(contentsOf: z)
    }
    func bilan() throws -> Analyseur.Bilan { try Analyseur(racine: racine, dossiers: d, roms: roms).analyser() }

    func testAnalyseRecursive() throws {
        try ecrire("Jeux/Essai (1990)(Disk 1 of 2).adf", adf(1)); try ecrire("Jeux/Essai (1990)(Disk 2 of 2).adf", adf(2))
        try ecrire("Jeux/lot.zip", zip([("a/interne.zip", zip([("Profond.adf", adf(3))]))])); try ecrire("Jeux/copie.zip", zip([("Copie.adf", adf(1))]))
        try ecrire("vrac/sans_extension", adf(5)); try ecrire("Disques/Sys.hdf", Data("RDSK".utf8) + Data(count: 3 << 20)); try ecrire("vrac/abime.zip", Data([0x50, 0x4b, 3, 4, 9, 9])); try ecrire("vrac/note.txt", Data("x".utf8))
        try FileManager.default.createSymbolicLink(at: racine.appendingPathComponent("boucle"), withDestinationURL: URL(fileURLWithPath: "/"))
        let avant = try empreintes(), b = try bilan()
        XCTAssertEqual(b.titres.map(\.nom).sorted(), ["Essai", "Profond", "Sys", "sans extension"])
        XCTAssertEqual(b.titres.first { $0.nom == "Essai" }?.disques.count, 2); XCTAssertEqual(b.titres.first { $0.nom == "Profond" }?.genre, .jeu)
        XCTAssertEqual(b.ecartes.count, 1); XCTAssertEqual(try empreintes(), avant)
        XCTAssertEqual(try bilan().relus, 0, "la seconde analyse ne relit rien")
        XCTAssertEqual((try? FileManager.default.contentsOfDirectory(atPath: d.temporaire.path))?.count, 0)
    }
    func empreintes() throws -> [String: UInt32] {
        var r: [String: UInt32] = [:]; for case let u as URL in FileManager.default.enumerator(at: racine, includingPropertiesForKeys: nil)! where (try? u.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true { r[u.path] = try Data(contentsOf: u).empreinte }; return r
    }
    func testDossierAbsent() { XCTAssertThrowsError(try Analyseur(racine: base.appendingPathComponent("rien"), dossiers: d, roms: []).analyser()) }
    func testDisques() {
        for (n, t, k) in [("Jeu (1990)(Disk 1 of 2).adf", "Jeu", 1), ("Jeu_Disk2.adf", "Jeu", 2), ("Jeu - Disk B.adf", "Jeu", 2), ("Turrican.adf", "Turrican", 1), ("Lotus_d3.dms", "Lotus", 3), ("Discovery.adf", "Discovery", 1), ("Another World (Disk 2).adf", "Another World", 2)] {
            let r = Reconnaissance.disque(n); XCTAssertEqual(r.titre, t, n); XCTAssertEqual(r.numero, k, n)
        }
    }
    func testArchivesHostiles() throws {
        // Chemin qui remonte et lien qui sort : rien ne doit apparaître hors du dossier d'extraction.
        let py = "import zipfile,sys\nz=zipfile.ZipFile(sys.argv[1],'w')\nz.writestr('../evade.txt','x')\nz.writestr('ok.txt','y')\ni=zipfile.ZipInfo('lien');i.create_system=3;i.external_attr=0o120777<<16\nz.writestr(i,'/etc')\nz.close()"
        let z = base.appendingPathComponent("h.zip"), v = base.appendingPathComponent("sortie/x")
        try Archives.executer("/usr/bin/python3", ["-I", "-c", py, z.path])
        try? Archives.extraire(z, vers: v)
        XCTAssertFalse(FileManager.default.fileExists(atPath: base.appendingPathComponent("sortie/evade.txt").path)); XCTAssertNil(try? FileManager.default.destinationOfSymbolicLink(atPath: v.appendingPathComponent("lien").path))
        XCTAssertEqual("../../etc/passwd".nomSur, "-..-etc-passwd"); XCTAssertEqual("...".nomSur, "sans-nom")
    }
    func testCatalogue() throws {
        let c = try Catalogue(d.catalogue)
        let index = "| entete\nDeluxeGalaga_E.lha game/shoot 857K 999 Galaga clone with lots of extra features.\nPIEGE.lha ../x 1K 1 non\nRain.lha demo/aga 3.1M 999 Rain demo by TBL\n"
        let f = Sources.aminet(index.data(using: .isoLatin1)!); XCTAssertEqual(f.count, 2); XCTAssertEqual(f[0].octets, 857 * 1024); XCTAssertEqual(f[0].genre, .jeu)
        try c.remplacer(source: "Aminet", par: f); try c.remplacer(source: "Aminet", par: f)
        XCTAssertEqual(c.comptes(), [.jeu: 1, .demo: 1]); XCTAssertEqual(c.chercher(.init(texte: "galag")).map(\.titre), ["DeluxeGalaga E"]); XCTAssertEqual(c.chercher(.init(texte: "clone feat")).count, 1)
        for t in ["\"", "' OR 1=1 --", "*", "NEAR(", "a\"b", "é", "🙂", String(repeating: "x ", count: 500)] { _ = c.chercher(.init(texte: t)) }
        XCTAssertEqual(c.comptes()[.jeu], 1)
    }
    func testCatalogueAbime() throws { try Data(repeating: 7, count: 9000).write(to: d.catalogue); let c = try Catalogue(d.catalogue); XCTAssertEqual(c.comptes(), [:]) }
    func testSourcesReelles() throws {
        let s = Self.projet.appendingPathComponent("dev/work/essais/sources"); guard let g = try? Data(contentsOf: s.appendingPathComponent("a1")) else { throw XCTSkip("sources absentes") }
        let a = Sources.aminet(Sources.gunzip(g)!); XCTAssertGreaterThan(a.count, 86_000)
        let w = Sources.whdload(try Data(contentsOf: s.appendingPathComponent("w3")), jeux: true), wd = Sources.whdload(try Data(contentsOf: s.appendingPathComponent("w4")), jeux: false); XCTAssertGreaterThan(w.count, 2700); XCTAssertGreaterThan(wd.count, 850)
        let z = Sources.demozoo(Sources.gunzip(try Data(contentsOf: Self.projet.appendingPathComponent("Resources/demozoo.json.gz")))!); XCTAssertGreaterThan(z.count, 54_000)
        let i = Sources.itch(try Data(contentsOf: s.appendingPathComponent("itch.xml"))); XCTAssertGreaterThan(i.count, 10)
        let c = try Catalogue(d.catalogue), t0 = Date(); try c.remplacer(source: "Aminet", par: a); try c.remplacer(source: "WHDLoad", par: w + wd); try c.remplacer(source: "Demozoo", par: z)
        print("import : \(Date().timeIntervalSince(t0)) s, comptes \(c.comptes())")
        var pire = 0.0
        for q in ["", "a", "galaga", "the black lotus", "demo", "spaceballs state", "turrican", "s", "tracker music"] { for g in [nil, Genre.jeu, .demo] { let t = Date(); let r = c.chercher(.init(genre: g, texte: q)); let ms = Date().timeIntervalSince(t) * 1000; pire = max(pire, ms); if g == nil { print("« \(q) » \(r.count) en \(Int(ms)) ms : \(r.prefix(3).map(\.titre))") } } }
        XCTAssertLessThan(pire, 50, "critère : recherche en moins de 50 ms")
    }
    func testRangement() throws {
        func f(_ s: String) throws -> URL { let u = base.appendingPathComponent(UUID().uuidString); try Data(s.utf8).write(to: u); return u }
        let a = try Rangement.ranger(f("1"), nom: "jeu.lha", genre: .jeu, racine: racine), b = try Rangement.ranger(f("1"), nom: "jeu.lha", genre: .jeu, racine: racine), c = try Rangement.ranger(f("2"), nom: "jeu.lha", genre: .jeu, racine: racine)
        XCTAssertEqual(a.lastPathComponent, b.lastPathComponent); XCTAssertEqual(c.lastPathComponent, "jeu 2.lha"); XCTAssertEqual(a.deletingLastPathComponent().lastPathComponent, "Jeux")
        XCTAssertTrue(try Rangement.ranger(f("3"), nom: "../../../evade", genre: .demo, racine: racine).path.hasPrefix(racine.path))
        XCTAssertThrowsError(try Rangement.ranger(f("4"), nom: "x", genre: .jeu, racine: base.appendingPathComponent("absent")))
    }
    func testBibliotheque() throws {
        try ecrire("Jeux/Un.adf", adf(9)); let b = Bibliotheque(d); b.recevoir(try bilan().titres); let id = try XCTUnwrap(b.titres.first).id
        b.modifier(id) { $0.favori = true; $0.secondes = 42 }; b.recevoir([]); XCTAssertEqual(b.titres.count, 0)
        let c = Bibliotheque(d); c.recevoir(try bilan().titres); XCTAssertTrue(c.titre(id)!.favori); XCTAssertEqual(c.titre(id)!.secondes, 42)
        try Data("{abime".utf8).write(to: d.bibliotheque); XCTAssertEqual(Bibliotheque(d).titres.count, 0)
    }
    func testProgrammesReels() throws {
        let s = Self.projet.appendingPathComponent("dev/work/essais/titres"); guard FileManager.default.fileExists(atPath: s.path) else { throw XCTSkip("titres absents") }
        for f in ["DeluxeGalaga_E.lha", "Scorch185.lha", "Cognition.lha", "tbl-magia.lha", "ADoom-1.3.lha", "Rain.lha"] { try FileManager.default.createDirectory(at: racine.appendingPathComponent("Jeux"), withIntermediateDirectories: true); try FileManager.default.copyItem(at: s.appendingPathComponent(f), to: racine.appendingPathComponent("Jeux/" + f)) }
        let t = try bilan().titres; XCTAssertEqual(t.count, 6); let p = Preparation(dossiers: d, racine: racine, ressources: Self.projet.appendingPathComponent("Resources"))
        let attendus = ["DeluxeGalaga E": "GALAGA", "Scorch185": "Scorched_TanksV1.85", "Cognition": "Cognition", "tbl-magia": "Magia.exe", "ADoom-1.3": "ADoom", "Rain": "rain.exe"]
        for x in t { let l = Preparation.programmes(dans: try p.contenu(x), titre: x.nom); XCTAssertEqual(l.first.map { ($0.chemin as NSString).lastPathComponent }, attendus[x.nom], "\(x.nom) : \(l)") }
    }
    func testKickstart() {
        func r(_ v: String, _ m: [String], _ c: UInt32) -> RomTrouvee { RomTrouvee(chemin: v, crc: c, nom: v, version: v, modeles: m, type: "KICK") }
        let l = [r("3.1", ["A1200"], 1), r("1.3", ["A500", "A1000"], 2), r("1.2", ["A500"], 3)], m = Machine.modeles
        XCTAssertEqual(Preparation.kickstart(m[0], l)?.crc, 2); XCTAssertEqual(Preparation.kickstart(m[1], l)?.crc, 1); XCTAssertNil(Preparation.kickstart(m[4], l))
        var x = m[0]; x.kickstart = "aros"; XCTAssertNil(Preparation.kickstart(x, l)); x.kickstart = "3"; XCTAssertEqual(Preparation.kickstart(x, l)?.crc, 3)
    }
    /// Échantillon réel, s'il est présent : dev/work/echantillon/*.lha
    func testEchantillonLha() throws {
        let d = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("dev/work/echantillon")
        let l = ((try? FileManager.default.contentsOfDirectory(at: d, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "lha" }
        try XCTSkipIf(l.isEmpty); var rates = 0
        for u in l { let avant = try Data(contentsOf: u); do { let t = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString); try Archives.extraire(u, vers: t); try FileManager.default.removeItem(at: t) } catch { rates += 1; print("ÉCHEC", u.lastPathComponent, error.localizedDescription) }; XCTAssertEqual(avant, try Data(contentsOf: u)) }
        print("LHA :", l.count - rates, "sur", l.count)
    }
    func testLangues() {
        let fr = Langue.lire("fr"); XCTAssertFalse(fr.isEmpty)
        for c in Langue.codes { let t = Langue.lire(c); XCTAssertEqual(Set(t.keys), Set(fr.keys), c); for (k, v) in t { XCTAssertFalse(v.isEmpty, k); for i in 1...3 { XCTAssertEqual(v.contains("%\(i)"), fr[k]!.contains("%\(i)"), "\(c) \(k)") } } }
    }
}
