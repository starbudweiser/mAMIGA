import Coeur
import SwiftUI

/// Préférences, enregistrées dès qu'elles changent.
@MainActor @Observable final class Reglages {
    @ObservationIgnored private let d = UserDefaults.standard
    private func garder(_ k: String, _ v: Any) { d.set(v, forKey: k) }
    var theme: String { didSet { garder("theme", theme) } }
    var langue: String { didSet { garder("langue", langue); Langue.choisir(langue) } }
    var taille: Double { didSet { garder("taille", taille) } }
    var lisible: Bool { didSet { garder("lisible", lisible) } }
    var texte: Double { didSet { garder("texte", texte) } }
    var majAuto: Bool { didSet { garder("majAuto", majAuto) } }
    var rendu: Rendu { didSet { garder("rendu", rendu.rawValue) } }
    var carres: Bool { didSet { garder("carres", carres) } }
    var fluide: Bool { didSet { garder("fluide", fluide) } }
    var recadrage: Bool { didSet { garder("recadrage", recadrage) } }
    var pleinEcran: Bool { didSet { garder("pleinEcran", pleinEcran) } }
    var stereo: Int { didSet { garder("stereo", stereo) } }
    var filtre: String { didSet { garder("filtre", filtre) } }
    var lecteur: Bool { didSet { garder("lecteur", lecteur) } }
    var volume: Double { didSet { garder("volume", volume) } }
    var port2: Commande { didSet { garder("port2", port2.rawValue) } }
    var rafale: Bool { didSet { garder("rafale", rafale) } }
    var surveiller: Bool { didSet { garder("surveiller", surveiller) } }
    var autoConfig: Bool { didSet { garder("autoConfig", autoConfig) } }
    var affichage: Affichage { didSet { garder("affichage", affichage.rawValue) } }
    var tri: Tri { didSet { garder("tri", tri.rawValue) } }
    /// Langue de lecture des astuces ; tant que rien n'est choisi, celle de l'interface.
    var astucesChoix: Bool? { didSet { if let v = astucesChoix { garder("astucesEnFrancais", v) } } }
    var astucesFr: Bool { astucesChoix ?? (langue.isEmpty ? Langue.code == "fr" : langue == "fr") }
    var archives: Bool { didSet { garder("archives", archives) } }
    var parType: Bool { didSet { garder("parType", parType) } }
    var masquees: [String] { didSet { garder("masquees", masquees) } }
    var accueilVu: Bool { didSet { garder("accueilVu", accueilVu) } }
    /// Page « comment marche mAMIGA » de la 1.8 : montrée une fois, même à qui utilisait déjà l'appli.
    var guideVu: Bool { didSet { garder("guideVu", guideVu) } }
    private(set) var dossier: URL

    init() {
        let d = UserDefaults.standard
        d.register(defaults: ["theme": "sombre", "langue": "", "taille": 1.0, "texte": 1.0, "majAuto": true, "rendu": "tube", "recadrage": true, "fluide": true, "stereo": 6, "filtre": "emulated", "volume": 0.8, "port2": "auto", "surveiller": true, "autoConfig": true, "archives": true, "parType": true])
        theme = d.string(forKey: "theme")!; langue = d.string(forKey: "langue")!; taille = d.double(forKey: "taille"); lisible = d.bool(forKey: "lisible"); texte = d.double(forKey: "texte"); majAuto = d.bool(forKey: "majAuto")
        rendu = Rendu(rawValue: d.string(forKey: "rendu")!) ?? .tube; carres = d.bool(forKey: "carres"); recadrage = d.bool(forKey: "recadrage"); fluide = d.bool(forKey: "fluide"); pleinEcran = d.bool(forKey: "pleinEcran")
        stereo = d.integer(forKey: "stereo"); filtre = d.string(forKey: "filtre")!; lecteur = d.bool(forKey: "lecteur"); volume = d.double(forKey: "volume")
        port2 = Commande(rawValue: d.string(forKey: "port2")!) ?? .auto; rafale = d.bool(forKey: "rafale"); surveiller = d.bool(forKey: "surveiller"); autoConfig = d.bool(forKey: "autoConfig"); affichage = Affichage(rawValue: d.string(forKey: "affichage") ?? "") ?? .grandes; tri = Tri(rawValue: d.string(forKey: "tri") ?? "") ?? .recents; archives = d.bool(forKey: "archives"); parType = d.bool(forKey: "parType")
        masquees = d.stringArray(forKey: "masquees") ?? []; accueilVu = d.bool(forKey: "accueilVu"); guideVu = d.bool(forKey: "guideVu")
        // Le signet suit le dossier s'il est renommé ou déplacé ; le chemin sert quand le disque est débranché.
        var u = d.string(forKey: "dossier").map { URL(fileURLWithPath: $0, isDirectory: true) } ?? Reglages.propose
        if let b = d.data(forKey: "dossierSignet") { var vieux = false; if let r = try? URL(resolvingBookmarkData: b, options: [.withoutUI, .withoutMounting], bookmarkDataIsStale: &vieux), !r.path.contains("/.Trash/") { u = r } }
        dossier = u; Langue.choisir(langue); astucesChoix = d.object(forKey: "astucesEnFrancais") as? Bool
    }
    static var propose: URL { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Amiga", isDirectory: true) }
    func choisir(_ u: URL) {
        dossier = u; garder("dossier", u.path)
        if let b = try? u.bookmarkData(options: [.suitableForBookmarkFile]) { garder("dossierSignet", b) }
    }
    var coeur: Preparation.Reglages { .init(stereo: stereo, filtre: filtre, lecteur: lecteur, recadrage: recadrage) }
}
