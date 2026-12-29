import XCTest
@testable import Coeur

/// Textes relevés sur de vrais écrans, avec les fautes de lecture d'origine.
final class LectureTests: XCTestCase {
    func testMessages() {
        let cas: [([String], Message?)] = [
            (["Insert Disk 2"], .disque(2)), (["PLEASE INSERT BEAST DISK 2.", "PRESS FIRE HHEN READY."], .disque(2)), (["PLEOsE insErt thE LEMMinGS", "disk 2 into any drive", "Press Mouse button whEn ready"], .disque(2)),
            (["Bitte Diskette B einlegen"], .disque(2)), (["Insérez la disquette n° 3"], .disque(3)), (["Insert the second disk"], .disque(2)), (["Inserire disco 1"], .disque(1)),
            (["Software Failure,", "Press left mouse button to continue.", "Error: 8000 0008 Task: 08011E58"], .panne), (["laftware Failure", "Starstruck.exe", "Program failed (error #8000000B)."], .panne), (["Guru Meditation #00000803.00C05128"], .panne),
            (["Sorry, not enough memory"], .memoire), (["This game requires 1 MB"], .memoire), (["This game requires an A1200 or A4000"], .puces), (["AGA only!"], .puces), (["Requires Kickstart 2.04"], .kickstart),
            (["This program does not work on A1200"], .kick13), (["You need a hard disk to run this game"], .disqueDur), (["Read error on track 12"], .lecture),
            (["SELECTIONNER LES SYMBOLES CORRESPONDANTS", "A LA POSITION U15", "DE LA ROUE DE PROTECTION"], .protection), (["Enter the third word of line 4, page 12 of the manual"], .protection),
            (["3.1 ROM 48.868", "Copyright • 1985-1993", "Commodore-Amiga, Inc."], .repos), (["Waiting for bootable media"], .repos), (["aeos"], .repos), (["1> start: file is not executable", "1>"], .commande),
            (["SUPERFROG", "START GAME", "OPTIONS", "©1993 TEAM 17 SOFTWARE LTD"], nil), (["1 PLAYER", "2 PLAYER", "NEW LEVEL", "FUN"], nil), (["CRACKED BY", "CALL OUR BOARDS", "1200 BAUD"], nil),
            (["System Request", "Please insert volume", "king2", "in any drive", "Retry", "Cancel"], .volume("king2")), (["Caribbean Desaster (ECS/HD/GERMAN)", "Please boot from your hd and install the game!", "1>"], .disqueDur),
            (["Copyright © 1985-1993 Commodore-Amiga, Inc. All Rights Reserved.", "global domination 1"], .bureau), (["Copyright @1987 Commodore-Amiga, Inc.", "All rights reserved.", "Release 1.3"], nil), (["Copyright @1987 Commodore-Amiga, Inc.", "All rights reserved."], nil),
            (["To install Megafortress onto a hard disk, boot your hard disk normally", "Please Wait..."], nil), ([], nil)]
        for (l, m) in cas { XCTAssertEqual(Lecture.message(l), m, l.joined(separator: " / ")) }
    }
    func testQuestions() {
        for l in [["Select :", "1) Mouse + Keyboard", "2) Keyboard"], ["What is your name? _"], ["Do you want the trainer (Y/N)?"]] { XCTAssertTrue(Lecture.demande(l), l[0]) }
        for l in [["Copyright @1987 Commodore-Amiga, Inc.", "All rights reserved.", "Release 1.3", "1>"], ["Now loading BATTLES.AMI...."]] { XCTAssertFalse(Lecture.demande(l), l[0]) }
    }
    private func t(_ c: String, _ n: UInt32) -> Analyseur.Trouvaille { .init(chemin: c, nature: .disquette, octets: 901_120, crc: n) }
    func testSeries() {
        func titres(_ l: [String]) -> [Titre] { Analyseur.grouper(l.enumerated().map { t($1, UInt32($0 + 1)) }, dates: [:]) }
        for l in [["J/Ark.zip!ark1.adf", "J/Ark.zip!ark2.adf"], ["J/Back 3.zip!bf31.adf", "J/Back 3.zip!bf32.adf"], ["J/A.zip!Abplac2a.adf", "J/A.zip!Abplac2b.adf", "J/A.zip!Abplac2c.adf"], ["J/B.zip!Barbarian 2 (psy) 1-4.adf", "J/B.zip!Barbarian 2 (psy) 2-4.adf"], ["J/E.zip!ELVIRA21.ADF", "J/E.zip!ELVIRA26.ADF"], ["J/C.zip!CONQLB-0.ADF", "J/C.zip!CONQLB-1.ADF"], ["J/D.zip!BARBA2-1.ADF", "J/D.zip!BARBA2-2.ADF"], ["J/F.zip!CaliforniaGames2_1of2.Adf", "J/F.zip!CaliforniaGames2_2of2.Adf"]] {
            let r = titres(l); XCTAssertEqual(r.count, 1, l[0]); XCTAssertEqual(r.first?.disques, l)
        }
        XCTAssertEqual(titres(["J/Ark.zip!ark2.adf", "J/Ark.zip!ark1.adf"]).first?.id, "J/Ark.zip!ark1.adf"); XCTAssertEqual(titres(["J/Ark.zip!ark1.adf", "J/Ark.zip!ark2.adf"]).first?.nom, "Ark")
        // Un jeu de disquettes dont une partie existe ailleurs reste entier ; un double complet disparaît, une disquette orpheline aussi.
        func d(_ c: String, _ n: UInt32) -> Analyseur.Trouvaille { t(c, n) }
        let mixte = Analyseur.grouper([d("J/Alt (1991)(Disk 1 of 3).adf", 1), d("J/Alt (1991)(Disk 2 of 3).adf", 2), d("J/Alt (1991)(Disk 3 of 3).adf", 3), d("J/Alt.zip!alt_1.adf", 1), d("J/Alt.zip!alt_2.adf", 9), d("J/Alt.zip!alt_3.adf", 3)], dates: [:])
        XCTAssertEqual(mixte.map(\.disques.count), [3, 3])
        let double = Analyseur.grouper([d("J/Alt.zip!alt_1.adf", 1), d("J/Alt.zip!alt_2.adf", 2), d("J/Alt (1991)(Disk 1 of 2).adf", 1), d("J/Alt (1991)(Disk 2 of 2).adf", 2), d("J/seule.adf", 2)], dates: [:])
        XCTAssertEqual(double.map(\.disques.count), [2])
        // Deux jeux sans rapport dans une archive, ou des fichiers libres, restent séparés.
        XCTAssertEqual(titres(["J/x.zip!colditz aga fixed.adf", "J/x.zip!colditz.adf"]).count, 2); XCTAssertEqual(titres(["J/Turrican1.adf", "J/Turrican2.adf"]).count, 2)
    }
    /// Étiquettes de disquettes : un seul titre, la disquette de démarrage devant, et les numéros que le jeu demande.
    func testEtiquettes() {
        let l = (1...3).map { t("J/Ciel (1994)(Virgin)(Disk 0\($0) of 4)(\($0 - 1)).adf", UInt32($0)) } + [t("J/Ciel (1994)(Virgin)(Disk 04 of 4)(Boot).adf", 4)], r = Analyseur.grouper(l, dates: [:])
        XCTAssertEqual(r.count, 1); XCTAssertEqual(r[0].nom, "Ciel"); XCTAssertEqual(r[0].id, "J/Ciel (1994)(Virgin)(Disk 01 of 4)(0).adf"); XCTAssertEqual(Preparation.numeros(r[0]), [4, 0, 1, 2]); XCTAssertTrue(r[0].disques[0].contains("Boot"))
    }
    func testRemedes() {
        var x = Titre(id: "J.adf", nom: "J", genre: .jeu, nature: .disquette, disques: ["J.adf"], octets: 1); let c = ConfigAuto.Candidat(machine: "a500", kickstart: "aros", programme: nil)
        XCTAssertEqual(ConfigAuto.remede(.memoire, apres: c, x, roms: [])?.large, true); XCTAssertEqual(ConfigAuto.remede(.puces, apres: c, x, roms: [])?.machine, "a1200"); XCTAssertNil(ConfigAuto.remede(.kick13, apres: c, x, roms: []))
        var m = Machine.modeles[0]; m.large = true; XCTAssertTrue(Preparation.materiel(m, aros: false, programme: false).args.contains("chipmem_size=4"))
        for (n, v) in [("Jeu (1990)[data disk].adf", true), ("Jeu (save disk).adf", true), ("Black Viper (1996)(Neo)(M3)(Disk 3 of 5)(2).adf", true), ("Jeu (1990)(Disk 1 of 2).adf", false), ("Data Storm (1989).adf", false), ("Dungeon (Data East).adf", false)] { x.id = n; XCTAssertEqual(ConfigAuto.accessoire(x), v, n) }
    }
}

final class JugementTests: XCTestCase {
    /// Une démo qui calcule une minute devant l'invite, puis s'anime, marche ; l'inverse est un échec.
    func testDemarrageTardif() {
        func r(_ n: UInt32) -> Regard { Regard((0..<3072).map { UInt32($0) &* 7919 &* n & 0xffffff }) }
        let cli = Regard([UInt32](repeating: 0xa0a0a0, count: 3000) + [UInt32](repeating: 0, count: 72)); XCTAssertTrue(cli.invite)
        var tard = Jugement(); for _ in 0..<20 { tard.voir(cli) }; for k in 1...5 { tard.voir(r(UInt32(k))) }
        XCTAssertEqual(tard.verdict(vivant: true).etat, .verifie)
        var retour = Jugement(); for k in 1...5 { retour.voir(r(UInt32(k))) }; for _ in 0..<20 { retour.voir(cli) }
        XCTAssertEqual(retour.verdict(vivant: true).motif, "invite")
    }
}
final class RegardTests: XCTestCase {
    /// Le même écran d'attente, recadré autrement, reste reconnu ; un autre dessin non.
    func testRecadrage() {
        func ecran(_ l: Int, _ h: Int, _ dx: Int, _ dy: Int, _ graine: Int) -> Regard { Regard(largeur: l, hauteur: h) { x, y in let a = x - dx, b = y - dy; return a >= 0 && b >= 0 && a < 240 && b < 160 ? UInt32(((a / 30 + b / 20 * graine) % 5) * 0x303030) : 0xf0f0f0 } }
        var j = Jugement(repos: [ecran(640, 400, 200, 100, 3)]); for _ in 0..<12 { j.voir(ecran(752, 576, 260, 220, 3)) }
        XCTAssertEqual(j.verdict(vivant: true).motif, "disque")
        var k = Jugement(repos: [ecran(640, 400, 200, 100, 3)]); for _ in 0..<12 { k.voir(ecran(752, 576, 260, 220, 2)) }
        XCTAssertNotEqual(k.verdict(vivant: true).motif, "disque")
    }
}
