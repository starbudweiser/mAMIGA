import AVFoundation
import Partage

/// Lit l'anneau du moteur. L'horloge du son et celle de l'Amiga dérivent l'une de l'autre : la vitesse de lecture
/// est corrigée de 0,5 % au plus, ce qui ne s'entend pas, pour garder l'anneau à moitié vide de façon stable.
final class Son {
    private let moteur = AVAudioEngine()
    private var noeud: AVAudioSourceNode?
    private let etat = UnsafeMutablePointer<Etat>.allocate(capacity: 1)
    struct Etat { var phase = 0.0, amorce = false, gain: Float = 0, volume: Float = 1, trous: UInt32 = 0, dg: Float = 0, dd: Float = 0 }
    static let cible = 1500.0                     // échantillons, soit 31 ms
    private var observateur: NSObjectProtocol?

    init() { etat.initialize(to: Etat()) }
    deinit { arreter(); etat.deinitialize(count: 1); etat.deallocate() }
    var volume: Float { get { etat.pointee.volume } set { etat.pointee.volume = min(1, max(0, newValue)) } }
    var trous: Int { Int(etat.pointee.trous) }

    func demarrer(_ p: UnsafeMutablePointer<Partage>) {
        arreter()
        let v = etat.pointee.volume; etat.pointee = Etat(); etat.pointee.volume = v
        guard let f = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2), let anneau = partage_son(p) else { return }
        let e = etat, masque = UInt32(32_768 - 1)
        let n = AVAudioSourceNode(format: f) { _, _, nombre, sortie in
            let b = UnsafeMutableAudioBufferListPointer(sortie)
            guard b.count == 2, let g = b[0].mData?.assumingMemoryBound(to: Float.self), let d = b[1].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            let ecrit = partage_son_ecrit(p); var lu = partage_son_lu(p); var reste = Double(ecrit &- lu)
            let vivant = partage_etat(p) == 1
            if !e.pointee.amorce { if reste > Son.cible { e.pointee.amorce = true } }
            // Trop de retard (reprise après pause, avance rapide) : on saute au présent.
            if reste > 9_600 { lu = ecrit &- UInt32(Son.cible); reste = Son.cible }
            let pas = 1 + max(-0.005, min(0.005, (reste - Son.cible) / Son.cible * 0.004))
            for i in 0..<Int(nombre) {
                var x: Float = 0, y: Float = 0, but: Float = 0
                if e.pointee.amorce, vivant, ecrit &- lu >= 2 {
                    let a = Int(lu & masque) * 2, c = Int((lu &+ 1) & masque) * 2, t = Float(e.pointee.phase)
                    x = (Float(anneau[a]) * (1 - t) + Float(anneau[c]) * t) / 32_768; y = (Float(anneau[a + 1]) * (1 - t) + Float(anneau[c + 1]) * t) / 32_768
                    e.pointee.phase += pas; while e.pointee.phase >= 1 { e.pointee.phase -= 1; lu &+= 1 }
                    e.pointee.dg = x; e.pointee.dd = y; but = e.pointee.volume
                } else {
                    if e.pointee.amorce { e.pointee.amorce = false; if vivant { e.pointee.trous &+= 1 } }
                    x = e.pointee.dg; y = e.pointee.dd           // fondu depuis la dernière valeur : pas de claquement
                }
                e.pointee.gain += (but - e.pointee.gain) * 0.004
                g[i] = x * e.pointee.gain; d[i] = y * e.pointee.gain
            }
            partage_poser_son_lu(p, lu)
            return noErr
        }
        noeud = n; moteur.attach(n); moteur.connect(n, to: moteur.mainMixerNode, format: f)
        try? moteur.start()
        observateur = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: moteur, queue: .main) { [weak self] _ in try? self?.moteur.start() }
    }
    func arreter() {
        if let o = observateur { NotificationCenter.default.removeObserver(o); observateur = nil }
        moteur.stop(); if let n = noeud { moteur.detach(n); noeud = nil }
    }
}
