import AVFoundation
import SwiftUI
import UIKit

final class SplashVideoCoordinator {
    private let onFinish: () -> Void
    private let fallbackDelay: TimeInterval
    private let maxDuration: TimeInterval
    private var player: AVPlayer?
    private var endObserver: NSObjectProtocol?
    private var failureObserver: NSObjectProtocol?
    private var statusObservation: NSKeyValueObservation?
    private var timeout: DispatchWorkItem?

    private(set) var isFinished = false

    init(
        fallbackDelay: TimeInterval = SplashConfiguration.fallbackSeconds,
        maxDuration: TimeInterval = SplashConfiguration.maxVideoSeconds,
        onFinish: @escaping () -> Void
    ) {
        self.fallbackDelay = fallbackDelay
        self.maxDuration = maxDuration
        self.onFinish = onFinish
    }

    func start(url: URL?, layer: AVPlayerLayer?) {
        guard let url else {
            schedule(after: fallbackDelay)
            return
        }
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        player.isMuted = true
        player.actionAtItemEnd = .pause
        layer?.player = player
        self.player = player
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            self?.finish()
        }
        failureObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            self?.finish()
        }
        statusObservation = item.observe(\.status) { [weak self] item, _ in
            if item.status == .failed {
                DispatchQueue.main.async {
                    self?.finish()
                }
            }
        }
        schedule(after: maxDuration)
        player.play()
    }

    func finish() {
        guard !isFinished else { return }
        isFinished = true
        timeout?.cancel()
        timeout = nil
        onFinish()
    }

    func stop() {
        timeout?.cancel()
        timeout = nil
        player?.pause()
        player = nil
        statusObservation = nil
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        if let failureObserver {
            NotificationCenter.default.removeObserver(failureObserver)
        }
        endObserver = nil
        failureObserver = nil
    }

    private func schedule(after delay: TimeInterval) {
        timeout?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.finish()
        }
        timeout = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }
}

final class SplashPlayerView: UIView {
    override class var layerClass: AnyClass {
        AVPlayerLayer.self
    }

    var playerLayer: AVPlayerLayer {
        layer as! AVPlayerLayer
    }
}

struct SplashVideoView: UIViewRepresentable {
    let url: URL?
    let onFinish: () -> Void

    func makeCoordinator() -> SplashVideoCoordinator {
        SplashVideoCoordinator(onFinish: onFinish)
    }

    func makeUIView(context: Context) -> SplashPlayerView {
        let view = SplashPlayerView()
        view.backgroundColor = UIColor(hex: Palette.background.dark)
        view.playerLayer.videoGravity = .resizeAspectFill
        context.coordinator.start(url: url, layer: view.playerLayer)
        return view
    }

    func updateUIView(_ uiView: SplashPlayerView, context: Context) {}

    static func dismantleUIView(_ uiView: SplashPlayerView, coordinator: SplashVideoCoordinator) {
        coordinator.stop()
    }
}
