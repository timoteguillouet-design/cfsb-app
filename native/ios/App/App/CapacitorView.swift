import SwiftUI
import Capacitor
import AVKit

public struct CapacitorView: UIViewControllerRepresentable {
    public func makeUIViewController(context: Context) -> CAPBridgeViewController {
        CFSBBridgeViewController()
    }

    public func updateUIViewController(_ vc: CAPBridgeViewController, context: Context) {}
}

/// Contrôleur Capacitor de l'appli : enregistre les plugins propres à CFSB.
class CFSBBridgeViewController: CAPBridgeViewController {
    override open func capacitorDidLoad() {
        bridge?.registerPluginInstance(CfsbPipPlugin())
    }
}

/// Image dans l'image automatique pour les vidéos de mobilité.
/// La page envoie l'adresse de la vidéo de l'exercice en cours (set) ; un lecteur natif muet la joue
/// dans un calque de 2 pt. Quand l'adhérent quitte l'appli, iOS passe ce lecteur en mini-fenêtre tout seul.
@objc(CfsbPipPlugin)
public class CfsbPipPlugin: CAPPlugin, CAPBridgedPlugin, AVPictureInPictureControllerDelegate {
    public let identifier = "CfsbPipPlugin"
    public let jsName = "CfsbPip"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "set", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "clear", returnType: CAPPluginReturnPromise)
    ]

    private var player: AVQueuePlayer?
    private var looper: AVPlayerLooper?
    private var holder: UIView?
    private var pip: AVPictureInPictureController?
    private var current: String?

    override public func load() {
        NotificationCenter.default.addObserver(self, selector: #selector(backToApp),
                                               name: UIApplication.willEnterForegroundNotification, object: nil)
    }

    private var items: [(at: Double, url: String)] = []
    private var ticker: Timer?

    /// items : [{at: horodatage en ms, url}] — la vidéo à montrer à partir de chaque instant de la séance.
    /// Le lecteur natif change de vidéo tout seul, même appli en arrière-plan (la mini-fenêtre suit la séance).
    @objc func set(_ call: CAPPluginCall) {
        var L: [(at: Double, url: String)] = []
        if let arr = call.getArray("items", JSObject.self) {
            for o in arr {
                let at = (o["at"] as? NSNumber)?.doubleValue ?? (o["at"] as? Double) ?? 0
                if let u = o["url"] as? String { L.append((at, u)) }
            }
        } else if let u = call.getString("url") { L = [(0, u)] }
        if L.isEmpty { call.reject("aucune vidéo"); return }
        DispatchQueue.main.async {
            self.prepare()
            self.items = L.sorted { $0.at < $1.at }
            self.tick()
            self.ticker?.invalidate()
            let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.tick() }
            RunLoop.main.add(t, forMode: .common)
            self.ticker = t
            call.resolve()
        }
    }

    private func tick() {
        guard let p = player, !items.isEmpty else { return }
        let now = Date().timeIntervalSince1970 * 1000
        let cur = items.last(where: { $0.at <= now }) ?? items[0]
        if current != cur.url, let url = URL(string: cur.url) {
            current = cur.url
            p.removeAllItems()
            looper = AVPlayerLooper(player: p, templateItem: AVPlayerItem(url: url))
        }
        if p.rate == 0 { p.play() }
    }

    @objc func clear(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            self.stopAll()
            call.resolve()
        }
    }

    @objc private func backToApp() {
        DispatchQueue.main.async {
            if self.pip?.isPictureInPictureActive == true { self.pip?.stopPictureInPicture() }
        }
    }

    private func stopAll() {
        ticker?.invalidate()
        ticker = nil
        items = []
        if pip?.isPictureInPictureActive == true { pip?.stopPictureInPicture() }
        player?.pause()
        player?.removeAllItems()
        looper = nil
        current = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
    }

    private func prepare() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback, options: [.mixWithOthers])
        try? session.setActive(true)
        if player != nil { return }
        guard AVPictureInPictureController.isPictureInPictureSupported(),
              let web = bridge?.webView, let parent = web.superview else { return }
        let p = AVQueuePlayer()
        p.isMuted = true
        p.preventsDisplaySleepDuringVideoPlayback = false
        // Calque minuscule mais visible : iOS n'autorise la mini-fenêtre que pour un lecteur affiché à l'écran.
        let v = UIView(frame: CGRect(x: 0, y: 0, width: 2, height: 2))
        v.isUserInteractionEnabled = false
        v.backgroundColor = .clear
        let layer = AVPlayerLayer(player: p)
        layer.frame = v.bounds
        layer.videoGravity = .resizeAspect
        v.layer.addSublayer(layer)
        parent.addSubview(v)
        if let c = AVPictureInPictureController(playerLayer: layer) {
            c.canStartPictureInPictureAutomaticallyFromInline = true
            c.delegate = self
            pip = c
        }
        player = p
        holder = v
    }
}
