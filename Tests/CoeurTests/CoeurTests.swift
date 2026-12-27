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
    /// Un .DS_Store ne doit pas masquer le reste du dossier, ni un « ! » dans un nom écarter un fichier.
    func testCachesEtExclamation() throws {
        try ecrire(".DS_Store", Data("x".utf8)); try ecrire("Jeux/.DS_Store", Data("x".utf8)); try ecrire("Jeux/a/Un [!].adf", adf(1)); try ecrire("Jeux/b/Deux.adf", adf(2)); try ecrire(".cache/Non.adf", adf(3)); try ecrire("Jeux/z! lot.zip", zip([("Trois!.adf", adf(4))]))
        let t = try bilan().titres; XCTAssertEqual(t.map(\.nom).sorted(), ["Deux", "Trois!", "Un"])
        let p = Preparation(dossiers: d, racine: racine, ressources: Self.projet.appendingPathComponent("Resources"))
        for (n, k) in [("Un", UInt8(1)), ("Trois!", 4)] { let x = t.first { $0.nom == n }!; XCTAssertEqual(try p.disquettes(x).map { try Data(contentsOf: $0) }, [adf(k)], n) }
        XCTAssertEqual(Chemin.fichier(t.first { $0.nom == "Trois!" }!.id), "Jeux/z! lot.zip")
    }
    /// Les copies d'un même titre sont réunies, sans mélanger leurs disquettes quand la copie est complète.
    func testCopies() throws {
        try ecrire("Jeux/Quête (1990)(X)(Disk 1 of 2)[h].adf", adf(1)); try ecrire("Jeux/Quête (1990)(X)(Disk 2 of 2)[h].adf", adf(2))
        try ecrire("Jeux/Quête (1990)(X)(Disk 1 of 2).adf", adf(3)); try ecrire("Jeux/Quête (1990)(X)(Disk 2 of 2).adf", adf(4)); try ecrire("Jeux/Quête (1990)(X)(Disk 1 of 2)[b].adf", adf(5))
        try ecrire("Jeux/Quête (1994)(X)(AGA).adf", adf(6))
        let t = try bilan().titres; XCTAssertEqual(t.count, 2); let q = t.first { $0.disques.count == 2 }!
        XCTAssertEqual(q.nom, "Quête"); XCTAssertEqual(q.disques, ["Jeux/Quête (1990)(X)(Disk 1 of 2).adf", "Jeux/Quête (1990)(X)(Disk 2 of 2).adf"].map(\.self))
        XCTAssertEqual(q.copies?.count, 2); XCTAssertEqual(q.copies?.first, ["Jeux/Quête (1990)(X)(Disk 1 of 2)[h].adf", "Jeux/Quête (1990)(X)(Disk 2 of 2)[h].adf"]); XCTAssertEqual(q.copies?.last?.last, "Jeux/Quête (1990)(X)(Disk 2 of 2).adf")
        XCTAssertEqual(Preparation.machine(q), "a500"); XCTAssertEqual(Preparation.machine(t.first { $0.id.contains("AGA") }!), "a1200")
    }
    func testNoms() {
        for (a, b) in ["Basket Manager, The": "The Basket Manager", "Bard's Tale, The - Tales of the Unknown": "The Bard's Tale - Tales of the Unknown", "DeluxeGalaga E": "Deluxe Galaga", "DeluxeGalaga_AGA": "Deluxe Galaga", "Solid2AGA": "Solid 2", "FaYoh2": "FaYoh 2", "ADoom-1.3": "ADoom 1.3", "tbl-magia": "Tbl Magia", "amiganitzu": "Amiganitzu", "dark_queen_of_krynn": "Dark Queen of Krynn", "Turrican 3": "Turrican 3", "F-16 Falcon": "F-16 Falcon", "R-Type": "R-Type", "Zool 2": "Zool 2", "1869": "1869", "Elite II": "Elite II"] { XCTAssertEqual(Noms.propre(a), b, a) }
        XCTAssertEqual(Noms.cle("The Settlers II"), Noms.cle("Settlers 2, The")); XCTAssertNotEqual(Noms.cle("Zool"), Noms.cle("Zool 2")); XCTAssertEqual(Noms.cle("Scorched Tanks v0.95"), Noms.cle("Scorched_Tanks"))
        XCTAssertEqual(Noms.tosec("Fred (1989)(UBI Soft).zip").editeur, "UBI Soft"); XCTAssertEqual(Noms.tosec("X (1992)(Disk 1 of 2).adf").editeur, ""); XCTAssertEqual(Noms.tosec("Mighty Nerd (1989)(-)[cr].zip").annee, 1989)
    }
    func testTypes() {
        XCTAssertEqual(Classement.aminet("game/shoot"), "tir"); XCTAssertEqual(Classement.aminet("gfx/edit"), "graphisme"); XCTAssertEqual(Classement.devine("Jack Nicklaus Golf"), "sport"); XCTAssertEqual(Classement.demozoo("64K Intro, Amiga AGA"), "intro"); XCTAssertEqual(Classement.demozoo("Musicdisk, Amiga AGA"), "musicdisk")
        for c in Langue.codes { let t = Langue.lire(c); for g in [Genre.jeu, .programme, .demo] { for k in Classement.liste(g) { XCTAssertNotNil(t["type." + k], c + " " + k) } } }
    }
    func testBible() throws {
        let r = Self.projet.appendingPathComponent("Resources"), b = try XCTUnwrap(Bible(r.appendingPathComponent("bible.json.gz"))); XCTAssertGreaterThan(b.nombre, 1900)
        XCTAssertEqual(b.chercher("Zak McKracken and the Alien Mindbenders", annee: 1988)?.type, "aventure"); XCTAssertEqual(b.chercher("lemmings", annee: 1991)?.nom, "Lemmings"); XCTAssertNil(b.chercher("Titre inexistant 42"))
        let ids = Classement.jeux; for n in ["Turrican", "Pinball Fantasies", "Speedball 2", "Cannon Fodder"] { if let x = b.chercher(n) { XCTAssertTrue(x.type.isEmpty || ids.contains(x.type), x.type) } else { XCTFail(n) } }
        var t = Titre(id: "Jeux/Turrican (1990)(Rainbow Arts)[a].adf", nom: "Turrican", genre: .jeu, nature: .disquette, disques: [], octets: 901_120); t = Identification.un(t, b, nil, [:], [:])
        XCTAssertEqual(t.annee, 1990); XCTAssertEqual(t.auteur, "Rainbow Arts"); XCTAssertNotNil(t.reference); XCTAssertEqual(t.nom, "Turrican")
        let f = Fiche(id: "demozoo:1", titre: "Magia", auteur: "The Black Lotus", genre: .demo, source: "Demozoo"); t = Titre(id: "tbl-magia.lha", nom: "tbl-magia", genre: .demo, nature: .lha, disques: [], octets: 1); XCTAssertEqual(Identification.un(t, b, nil, ["magia": f], [:]).nom, "Magia")
        XCTAssertEqual(Identification.parProgramme(Titre(id: "Scorch185.lha", nom: "Scorch 185", genre: .jeu, nature: .lha, disques: [], octets: 1), "Scorch185/Scorched_TanksV1.85", bible: b, catalogue: nil), "Scorched Tanks")
        XCTAssertNil(Identification.parProgramme(Titre(id: "DeluxePacman_A.lha", nom: "Deluxe Pacman", genre: .jeu, nature: .lha, disques: [], octets: 1), "DeluxePacman/PacMan", bible: b, catalogue: nil))
        let a = Astuces(r.appendingPathComponent("astuces.json.gz")); XCTAssertGreaterThan(a.toutes.count, 1200)
        XCTAssertEqual(a.pour("R-Type")?.nom, "R-Type"); XCTAssertNotNil(a.pour("Zak McKracken and the Alien Mindbenders")); XCTAssertNil(a.pour("Zz")); XCTAssertTrue(a.chercher("SUMITA").contains { $0.nom == "R-Type" }); XCTAssertEqual(a.chercher("r-type").first?.nom, "R-Type")
        for x in a.toutes where !x.fr.isEmpty { XCTAssertFalse(x.fr.contains("<think>")) }
    }
    func testConfiguration() {
        func r(_ v: String, _ m: [String], _ c: UInt32, _ t: String = "KICK") -> RomTrouvee { RomTrouvee(chemin: v, crc: c, nom: v, version: v, modeles: m, type: t) }
        let l = [r("3.1", ["A1200"], 1), r("1.3", ["A500"], 2), r("3.1", ["CD32"], 5, "KICKCD32")]
        func t(_ n: Nature, _ id: String = "x") -> Titre { Titre(id: id, nom: "x", genre: .jeu, nature: n, disques: [], octets: 1) }
        XCTAssertNil(Preparation.kickstart(Machine.modeles[4], l), "CD32 sans ROM étendue"); XCTAssertEqual(Preparation.kickstart(Machine.modeles[4], l + [r("3.1", ["CD32"], 6, "EXTCD32")])?.crc, 5)
        let c = ConfigAuto.candidats(t(.disquette, "Jeu (1989)(X).adf"), roms: l); XCTAssertEqual(c.first, .init(machine: "a500", kickstart: "2", programme: nil)); XCTAssertTrue(c.contains(.init(machine: "a1200", kickstart: "1", programme: nil))); XCTAssertEqual(Set(c).count, c.count)
        XCTAssertEqual(ConfigAuto.candidats(t(.lha), roms: l, programmes: ["p", "q"]).prefix(2).map(\.kickstart), ["aros", "1"]); XCTAssertFalse(ConfigAuto.candidats(t(.lha), roms: [], programmes: ["p"]).contains { $0.kickstart != "aros" })
        var x = t(.lha); let s = ConfigAuto.signature(l); XCTAssertTrue(ConfigAuto.aFaire(x, s)); x.config = Config(machine: "a1200", kickstart: "aros", etat: .echec, signature: s); XCTAssertFalse(ConfigAuto.aFaire(x, s)); XCTAssertTrue(ConfigAuto.aFaire(x, ConfigAuto.signature([])))
        x.config?.etat = .verifie; XCTAssertFalse(ConfigAuto.aFaire(x, ConfigAuto.signature([]))); x.config = nil; x.machine = "a500"; XCTAssertFalse(ConfigAuto.aFaire(x, s))
    }
    func testJugement() {
        func g(_ f: (Int, Int) -> UInt32) -> Regard { Regard(largeur: 640, hauteur: 512, f) }
        let noir = g { _, _ in 0 }, repos = g { x, y in x > 300 && y > 200 ? 0xff8800 : 0x441144 }, invite = g { x, y in y < 20 ? 0x6688bb : 0xaaaaaa }, erreur = g { x, y in y < 120 && (x < 30 || x > 610 || y < 25 || y > 95) ? 0xff0000 : 0 }
        func jeu(_ k: Int) -> Regard { g { x, y in UInt32((x / 40 + k) % 9) << 20 | UInt32(y / 40 % 7) << 12 } }
        func juger(_ l: [Regard], son: Bool = false, vivant: Bool = true) -> String { var j = Jugement(repos: repos); j.son = son; l.forEach { j.voir($0) }; let v = j.verdict(vivant: vivant); return v.etat.rawValue + ":" + v.motif }
        XCTAssertEqual(juger([noir, jeu(0), jeu(1), jeu(2)]), "verifie:"); XCTAssertEqual(juger([repos, repos, repos]), "echec:disque"); XCTAssertEqual(juger([noir, invite, invite]), "echec:invite")
        XCTAssertEqual(juger([jeu(0), jeu(1), erreur]), "echec:erreur"); XCTAssertEqual(juger([noir, noir], son: true), "incertain:son"); XCTAssertEqual(juger([noir]), "incertain:noir"); XCTAssertEqual(juger([jeu(0)], vivant: false), "echec:plante")
    }
    func testDossierAbsent() { XCTAssertThrowsError(try Analyseur(racine: base.appendingPathComponent("rien"), dossiers: d, roms: []).analyser()) }
    func testDisques() {
        for (n, t, k) in [("Jeu (1990)(Disk 1 of 2).adf", "Jeu", 1), ("Jeu_Disk2.adf", "Jeu", 2), ("Jeu - Disk B.adf", "Jeu", 2), ("Turrican.adf", "Turrican", 1), ("Lotus_d3.dms", "Lotus", 3), ("Discovery.adf", "Discovery", 1), ("Another World (Disk 2).adf", "Another World", 2)] {
            let r = Reconnaissance.disque(n); XCTAssertEqual(r.titre, t, n); XCTAssertEqual(r.numero, k, n)
        }
    }
    /// Lire beaucoup d'archives ne doit laisser aucun fichier ouvert.
    func testDescripteurs() throws {
        try ecrire("Jeux/a.zip", zip([("a.adf", adf(1))])); let u = racine.appendingPathComponent("Jeux/a.zip")
        func ouverts() -> Int { (0..<4096).filter { fcntl($0, F_GETFD) != -1 }.count }
        _ = try Archives.membres(u); let n = ouverts(); for _ in 0..<60 { _ = try autoreleasepool { try Archives.membres(u) } }; XCTAssertLessThan(ouverts(), n + 6)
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
        // Une archive reste sous AROS malgré un Kickstart présent, sauf choix explicite ; une disquette prend le Kickstart.
        func t(_ n: Nature) -> Titre { Titre(id: "a", nom: "a", genre: .jeu, nature: n, disques: [], octets: 1) }
        XCTAssertNil(Preparation.kickstart(m[1], l, pour: t(.lha))); XCTAssertEqual(Preparation.kickstart(m[1], l, pour: t(.disquette))?.crc, 1); XCTAssertEqual(Preparation.kickstart(x, l, pour: t(.lha))?.crc, 3)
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
    func testCartesEtBureau() throws {
        // Une machine enregistrée avant la 1.1 se relit sans les nouveaux champs.
        let j = #"{"id":"x","nom":"X","modele":"A4000","cpu":68040,"memoire":64,"puces":"aga","kickstart":"","exacte":false}"#
        var m = try JSONDecoder().decode(Machine.self, from: Data(j.utf8)); XCTAssertNil(m.carte)
        XCTAssertEqual(m.carteBranchee(bureauAros: true)?.id, "moderne"); XCTAssertNil(m.carteBranchee(bureauAros: false)); XCTAssertNil(Machine.modeles[0].carteBranchee(bureauAros: true))
        m.ecran = "2560x1440"; XCTAssertTrue(m.definition(Carte.toutes[0]) == (2560, 1440)); XCTAssertTrue(m.definition(Carte.toutes[1]) == (800, 600)); m.ecran = "9999x1"; XCTAssertTrue(m.definition(Carte.toutes[0]) == (1280, 720))
        var a5 = Machine.modeles[0]; a5.bureau = "scalos"; XCTAssertEqual(a5.carteBranchee(bureauAros: true)?.id, "moderne"); a5.carte = "aucune"; XCTAssertNil(a5.carteBranchee(bureauAros: true))
        m.carte = "aucune"; XCTAssertNil(m.carteBranchee(bureauAros: true))
        // Zorro II : aucune mémoire rapide dans le même espace que la carte.
        let a = Preparation.materiel(m, aros: true, programme: true, zorro2: true).args; XCTAssertTrue(a.contains("fastmem_size=0")); XCTAssertTrue(a.contains("mbresmem_size=64"))
        for x in Accelerateur.tous { XCTAssertTrue(Machine.modeles.contains { $0.modele == x.modele }); XCTAssertTrue([8, 32, 64, 128].contains(x.memoire)) }
        // Le bloc géré se remplace sans toucher aux lignes de l'utilisateur, et l'ancienne ligne de pile disparaît.
        let u = Preparation.demarrage("Stack 400000\nEcho \"moi\"\n", bureau: "magellan"); XCTAssertTrue(u.contains("DOpus5:Bureau")); XCTAssertTrue(u.hasSuffix("Echo \"moi\"\n"))
        XCTAssertEqual(Preparation.demarrage(u, bureau: "magellan"), u); let k = Preparation.demarrage(u, bureau: "scalos"); XCTAssertTrue(k.hasSuffix("fin du bloc\n")); XCTAssertFalse(k.contains("DOpus5")); XCTAssertEqual(Preparation.demarrage(k, bureau: "magellan"), u); let w = Preparation.demarrage(k, bureau: "wanderer"); XCTAssertFalse(w.contains("EndCLI")); XCTAssertFalse(w.contains("DOpus5")); XCTAssertTrue(w.contains("Echo \"moi\"")); XCTAssertEqual(w.components(separatedBy: "Stack 400000").count, 2)
        let e = Preparation.ecranPrefs(1920, 1080, 24); XCTAssertEqual(e.count, 62); XCTAssertEqual(Array(e.suffix(8)), [7, 128, 4, 56, 0, 24, 0, 1])
    }
    func testDepart() {
        func rom(_ v: String, _ m: String, _ c: UInt32, _ t: String = "KICK") -> RomTrouvee { RomTrouvee(chemin: "r\(c)", crc: c, nom: v, version: v, modeles: [m], type: t) }
        let l = [rom("3.1", "A1200", 1), rom("3.1", "A4000", 2), rom("3.1", "CD32", 3, "KICKCD32"), rom("3.1", "CD32", 4, "EXTCD32")]
        var m = Machine.modeles[3]; XCTAssertEqual(m.departChoisi(l), "bureau"); XCTAssertEqual(m.departChoisi([]), "bureau")
        m.depart = "kickstart"; XCTAssertEqual(m.departChoisi(l), "kickstart"); XCTAssertEqual(m.departChoisi([]), "bureau")
        m.depart = "WB.adf"; XCTAssertEqual(m.departChoisi(l, disques: ["WB.adf"]), "WB.adf"); XCTAssertEqual(m.departChoisi(l), "bureau")
        m.depart = nil; m.kickstart = "2"; XCTAssertEqual(m.departChoisi(l), "kickstart"); m.depart = "bureau"; XCTAssertEqual(m.departChoisi(l), "bureau")
        XCTAssertEqual(Machine.modeles[4].departChoisi(l), "kickstart"); XCTAssertEqual(Machine.modeles[4].departChoisi([]), "bureau")
        XCTAssertEqual(Machine.modeles.first { $0.ppc }!.departChoisi(l), "bureau")
        func t(_ n: String, _ x: Nature = .disquette) -> Titre { Titre(id: n, nom: n, genre: .systeme, nature: x, disques: [n], octets: 1) }
        XCTAssertTrue(Preparation.disqueSysteme(t("Workbench v3.1.adf"))); XCTAssertTrue(Preparation.disqueSysteme(t("AmigaOS 3.2.hdf", .disqueDur)))
        XCTAssertFalse(Preparation.disqueSysteme(t("Kickstart-Disk v1.3.adf"))); XCTAssertFalse(Preparation.disqueSysteme(t("amigaos41.iso", .cd)))
    }
    func testDefinitions() {
        var a5 = Machine.modeles[0]; XCTAssertEqual(a5.definitionChoisie, ""); XCTAssertEqual(a5.definitions.first, "")
        a5.poserDefinition("1920x1080"); XCTAssertEqual(a5.carteBranchee(bureauAros: true)?.id, "moderne"); XCTAssertNil(a5.carteBranchee(bureauAros: false)); XCTAssertEqual(a5.definitionChoisie, "1920x1080")
        a5.poserDefinition(""); XCTAssertNil(a5.carteBranchee(bureauAros: true)); a5.bureau = "beos"; XCTAssertEqual(a5.definitionChoisie, "1280x720"); XCTAssertFalse(a5.definitions.contains(""))
        var a4 = Machine.modeles[3]; a4.carte = "aucune"; XCTAssertEqual(a4.definitionChoisie, ""); a4.poserDefinition("1440x900"); XCTAssertNil(a4.carte); XCTAssertTrue(a4.definition(Carte.toutes[0]) == (1440, 900))
        a4.carte = "PicassoII"; XCTAssertEqual(a4.definitions, ["800x600"]); XCTAssertEqual(a4.definitionChoisie, "800x600")
        var p = Machine.modeles.first { $0.ppc }!; XCTAssertEqual(p.ecranPPC, "1280x720"); p.ecran = "1512x982"; XCTAssertEqual(p.ecranPPC, "1504x982"); p.ecran = "640x480"; XCTAssertEqual(p.ecranPPC, "640x480")
        for d in p.definitions where d != "ecran" { p.ecran = d; XCTAssertEqual(p.ecranPPC, d) }
    }
    func testBeOS() throws {
        XCTAssertTrue(Preparation.demarrage("", bureau: "beos").contains("Assign DOpus5: SYS:BeOS/DOpus5\n")); XCTAssertEqual(Preparation.demarrage(Preparation.demarrage("", bureau: "beos"), bureau: "magellan"), Preparation.demarrage("", bureau: "magellan"))
        let c: [UInt8] = Array(repeating: 0, count: 20) + [4, 152, 0, 20, 0, 104, 0, 26] + Array("x\0".utf8), e = Data(Array("FORM".utf8) + [0, 0, 0, 42] + Array("EPUSSTRT".utf8) + [0, 0, 0, UInt8(c.count)] + c)
        func x(_ d: Data) -> Int { Int(d[40]) << 8 | Int(d[41]) }
        XCTAssertEqual(x(e), 1176); XCTAssertEqual(x(Preparation.decaler(e, de: 640, ecran: 1920)), 1816); XCTAssertEqual(x(Preparation.decaler(e, de: -5000, ecran: 640)), 0); XCTAssertEqual(x(Preparation.decaler(e, de: 0, ecran: 640)), 536)
        let w: [UInt8] = Array(repeating: 0, count: 32) + [4, 152, 0, 20, 0, 104, 0, 26] + Array(repeating: 0, count: 92), b = Data(Array("FORM".utf8) + [0, 0, 0, 144] + Array("EPUSBTNW".utf8) + [0, 0, 0, 132] + w), r = Preparation.decaler(b, de: 640, ecran: 1920); XCTAssertEqual(Int(r[52]) << 8 | Int(r[53]), 1816); XCTAssertEqual(r.count, b.count)
    }
    /// Un membre LHA sans nom arrête libarchive ; il est ignoré et les suivants sortent.
    func testLhaMembreSansNom() throws {
        func membre(_ nom: String, _ c: String) -> [UInt8] {
            let d = Array(c.utf8), n = Array(nom.utf8), t = [UInt8(d.count), 0, 0, 0], v = Archives.crc16(d)
            let h: [UInt8] = Array("-lh0-".utf8) + t + t + [0, 0, 0x21, 0x28, 0x20, 0, UInt8(n.count)] + n + [UInt8(v & 255), UInt8(v >> 8)]
            return [UInt8(h.count), h.reduce(0, &+)] + h + d
        }
        let u = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".lha"), x = u.deletingPathExtension(); defer { try? FileManager.default.removeItem(at: u); try? FileManager.default.removeItem(at: x) }
        try Data(membre("un.txt", "un") + membre("", "fantome") + membre("deux.txt", "deux") + [0]).write(to: u)
        XCTAssertEqual(try Archives.membres(u).map(\.nom), ["un.txt", "deux.txt"]); try Archives.extraire(u, vers: x)
        XCTAssertEqual(try String(contentsOf: x.appendingPathComponent("deux.txt"), encoding: .utf8), "deux")
    }
    func testPowerPC() throws {
        let f = "<item>/nightly2/20261225/Binaries/AROS-20261225-sam440-ppc-boot-iso.zip</item><item>/nightly2/20261226/Binaries/AROS-20261226-sam440-ppc-boot-iso.zip.md5</item><item>/nightly2/20261227/Binaries/AROS-20261227-pc-x86_64-boot-iso.zip</item>"
        let d = Preparation.dernierCdPPC(f); XCTAssertEqual(d?.cd.absoluteString, "https://sourceforge.net/projects/aros/files/nightly2/20261226/Binaries/AROS-20261226-sam440-ppc-boot-iso.zip/download"); XCTAssertNil(Preparation.dernierCdPPC("rien"))
        func t(_ n: String) -> Titre { Titre(id: n, nom: n, genre: .systeme, nature: .cd, disques: [], octets: 1) }
        for n in ["amigaos41-sam440ep.iso", "AmigaOS 4.1 FE Sam460.iso", "aros-sam440-ppc.iso"] { XCTAssertEqual(Preparation.machine(t(n)), "sam460", n) }
        XCTAssertEqual(Preparation.machine(t("Jeu CD32.iso")), "cd32"); XCTAssertEqual(Preparation.machine(t("AROS-amiga-m68k.iso")), "a4000")
        XCTAssertTrue(Preparation.carteEtrangere(t("amigaos41-sam440ep.iso"))); XCTAssertFalse(Preparation.carteEtrangere(t("aros-sam440-ppc.iso"))); XCTAssertFalse(Preparation.carteEtrangere(t("AmigaOS41-Sam460.iso")))
        let m = Machine.modeles.first { $0.ppc }!; XCTAssertNil(m.carteBranchee(bureauAros: true)); XCTAssertFalse(ConfigAuto.concerne(t("AmigaOS 4.1 FE Sam460.iso")))
        let b = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString); try FileManager.default.createDirectory(at: b, withIntermediateDirectories: true); defer { try? FileManager.default.removeItem(at: b) }
        let x = b.appendingPathComponent("x"); try Data("abc".utf8).write(to: x); XCTAssertEqual(try Preparation.md5(x), "900150983cd24fb0d6963f7d28e17f72")
    }
}
