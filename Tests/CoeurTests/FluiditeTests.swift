import XCTest
@testable import Coeur

/// Ce qui ralentissait mAMIGA ou abîmait l'image : accélérateur coupé, mauvaise machine, à-coups, Workbench sans couleurs.
final class FluiditeTests: XCTestCase {
    private func machine(_ id: String) -> Machine { Machine.modeles.first { $0.id == id }! }
    private func titre(_ id: String, _ n: Nature, _ g: Genre, annee: Int? = nil, resume: String = "") -> Titre { var t = Titre(id: id, nom: id, genre: g, nature: n, disques: [id], octets: 1); t.annee = annee; t.resume = resume; return t }

    func testAccelerateurActif() {
        for (id, aros) in [("a1200x", true), ("a1200x", false), ("a4000", false)] {
            let a = Preparation.materiel(machine(id), aros: aros, programme: true).args
            XCTAssertTrue(a.contains("cycle_exact=false"), id); XCTAssertTrue(a.contains("cachesize=16384"), id); XCTAssertTrue(a.contains("cpu_24bit_addressing=false"), id)
        }
        // Une machine à la vitesse d'origine reste précise au cycle.
        XCTAssertFalse(Preparation.materiel(machine("a1200"), aros: false, programme: false).args.contains("cycle_exact=false"))
        // Sans 68060.library, un Kickstart d'origine plante au premier calcul flottant.
        XCTAssertTrue(Preparation.materiel(machine("a1200x"), aros: false, programme: false).args.contains("cpu_model=68040"))
    }
    func testMachineDesDemos() {
        XCTAssertEqual(Preparation.machine(titre("SOTA.dms", .disquette, .demo, annee: 1992, resume: "Demo, Amiga OCS/ECS")), "a500")
        XCTAssertEqual(Preparation.machine(titre("Inconnue.dms", .disquette, .demo)), "a500")
        XCTAssertEqual(Preparation.machine(titre("Arte.dms", .disquette, .demo, annee: 1993, resume: "Demo, Amiga AGA")), "a1200")
        XCTAssertEqual(Preparation.machine(titre("AmigaSYS4.hdf", .disqueDur, .systeme)), "a1200x")
    }
    func testMouvementRegulier() {
        func ecarts(_ position: (Double, UInt32) -> Double) -> Double {      // position affichée à chaque image d'un écran à 60 Hz
            var p: [Double] = []; for i in 60..<660 { let t = Double(i) / 60; p.append(position(t, UInt32(t * 50))) }
            let d = zip(p.dropFirst(), p).map { $0 - $1 }, m = d.reduce(0, +) / Double(d.count); return (d.map { ($0 - m) * ($0 - m) }.reduce(0, +) / Double(d.count)).squareRoot()
        }
        var place = 0.0
        let avant = ecarts { _, n in Double(n) }, apres = ecarts { _, n in let (k, x) = Cadence.pas(&place, derniere: n, images: 50, ecran: 60); XCTAssertLessThanOrEqual(k + (x > 0 ? 1 : 0), n); return Double(k) + Double(x) }
        XCTAssertLessThan(apres, avant / 1.5, "avant \(avant), après \(apres)")
    }
    func testIcone() throws {
        func gros(_ v: UInt32) -> [UInt8] { Preparation.gros(v) }
        func faire(_ type: UInt8, _ l: Int, _ pixel: UInt8, suite: [UInt8]) -> [UInt8] {
            var t = [UInt8](repeating: 0, count: 78); t[0] = 0xe3; t[1] = 0x10; t[13] = UInt8(l); t[15] = 8; t[25] = 1; t[48] = type; t[69] = type == 2 ? 1 : 0
            if type == 2 { t += [UInt8](repeating: 7, count: 56) }
            return t + [0, 0, 0, 0] + Preparation.moyen(l) + Preparation.moyen(8) + Preparation.moyen(1) + gros(1) + [1, 0] + gros(0) + [UInt8](repeating: pixel, count: (l + 15) / 16 * 2 * 8) + suite
        }
        let r = try XCTUnwrap(Preparation.redessiner(faire(2, 16, 1, suite: [9, 9]), avec: faire(2, 32, 2, suite: [5])))
        XCTAssertEqual(Array(r.suffix(2)), [9, 9]); XCTAssertEqual(r[13], 32); XCTAssertEqual(r.count, 78 + 56 + 20 + 32 + 2); XCTAssertEqual(r[78 + 56 + 20], 2)
        XCTAssertNil(Preparation.redessiner([1, 2, 3], avec: [])); XCTAssertNil(Preparation.redessiner([UInt8](repeating: 0xff, count: 200), avec: faire(1, 16, 1, suite: [])))
    }
    func testVolume() throws {
        // Disquette FFS minuscule : S/Startup-Sequence, bit « script ».
        var d = Data(count: 901_120); func p(_ b: Int, _ i: Int, _ v: Int) { d.replaceSubrange(b * 512 + i * 4..<b * 512 + i * 4 + 4, with: Preparation.gros(UInt32(truncatingIfNeeded: v))) }
        func nom(_ b: Int, _ s: String) { d[b * 512 + 432] = UInt8(s.utf8.count); d.replaceSubrange(b * 512 + 433..<b * 512 + 433 + s.utf8.count, with: s.utf8) }
        d.replaceSubrange(0..<4, with: [0x44, 0x4f, 0x53, 1]); p(880, 0, 2); p(880, 127, 1); nom(880, "Workbench3.1"); p(880, 6, 900)
        p(900, 0, 2); p(900, 127, 2); nom(900, "S"); p(900, 10, 901); p(901, 0, 2); p(901, 127, -3); nom(901, "Startup-Sequence"); p(901, 81, 600); p(901, 80, 0x40); p(901, 77, 902); p(901, 76, 903)
        d.replaceSubrange(902 * 512..<904 * 512, with: Data(repeating: 65, count: 1024))
        let t = FileManager.default.temporaryDirectory.appendingPathComponent("mamiga-volume-\(UUID().uuidString)"); try FileManager.default.createDirectory(at: t, withIntermediateDirectories: true); defer { try? FileManager.default.removeItem(at: t) }
        let u = t.appendingPathComponent("v.adf"); try d.write(to: u); let v = try XCTUnwrap(VolumeAmiga(u)); XCTAssertEqual(v.nom, "Workbench3.1"); try v.sortir(vers: t.appendingPathComponent("x"))
        XCTAssertEqual(try Data(contentsOf: t.appendingPathComponent("x/S/Startup-Sequence")), Data(repeating: 65, count: 600))
        XCTAssertTrue(try String(contentsOf: t.appendingPathComponent("x/S/Startup-Sequence.uaem"), encoding: .utf8).hasPrefix("-s--rwed"))
        // Chaînages qui bouclent ou sortent du disque : jamais de plantage ni de boucle sans fin.
        p(901, 126, 901); p(901, 124, 900); p(900, 11, 99_999_999); try d.write(to: u); XCTAssertEqual(VolumeAmiga(u)?.entrees().count, 2)
        try Data(count: 900_000).write(to: u); XCTAssertNil(VolumeAmiga(u))
    }
    func testReglagesWorkbench() {
        XCTAssertEqual(Preparation.modeP96(1280, 720), 0x508E_1000); XCTAssertNil(Preparation.modeP96(1234, 700)); XCTAssertEqual(Preparation.palette().count, 434)
        var m = machine("a1200"); m.ecran = "1920x1080"; XCTAssertEqual(Preparation.ecranWorkbench(m).0, 1920); m.ecran = "2560x1072"; XCTAssertEqual(Preparation.ecranWorkbench(m).0, 1680); XCTAssertEqual(Preparation.ecranWorkbench(m).1, 1050); m.ecran = "3000x20"; XCTAssertEqual(Preparation.ecranWorkbench(m).0, 1280)
        XCTAssertEqual(Preparation.fond(320, 200).count, 12 + 28 + 776 + 8 + 320 * 200)
        let t = titre("Workbench v3.1 rev 40.42 (1994)(Commodore)(M10)(Disk 2 of 6)(Workbench).adf", .disquette, .systeme); XCTAssertTrue(Preparation.workbenchColore(t, machine("a1200")))
        m.carte = "aucune"; XCTAssertFalse(Preparation.workbenchColore(t, m)); XCTAssertFalse(Preparation.workbenchColore(titre("Workbench v1.3 (Workbench).adf", .disquette, .systeme), machine("a500")))
    }
}
