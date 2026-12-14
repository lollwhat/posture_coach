import AVFAudio
import Flutter
import UIKit

/// One local player, using the audio session already configured by TtsSpeaker.
/// No audio session category changes or deactivation while recognition is live.
final class HeartPlayer: NSObject, AVAudioPlayerDelegate {
  private let channel: FlutterMethodChannel
  private let url: URL
  private lazy var bank = HeartBank(url: url)
  private var player: AVAudioPlayer?
  private var token = 0
  private var timer: Timer?
  private var interruption: NSObjectProtocol?

  init(url: URL, messenger: FlutterBinaryMessenger) {
    self.url = url
    channel = FlutterMethodChannel(name: "formly/heart", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(false); return }
      switch call.method {
      case "play":
        guard let args = call.arguments as? [String: Any],
              let id = args["id"] as? Int, let keys = args["keys"] as? [String]
        else { result(false); return }
        result(self.play(id, keys))
      case "stop":
        if let id = call.arguments as? Int, id >= self.token { self.stop() }
        result(nil)
      default: result(FlutterMethodNotImplemented)
      }
    }
    let center = NotificationCenter.default
    interruption = center.addObserver(forName: AVAudioSession.interruptionNotification,
                                      object: nil, queue: .main) { [weak self] note in
      if let kind = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
         kind == AVAudioSession.InterruptionType.began.rawValue {
        self?.finish("cancelled")
      }
    }
    center.addObserver(self, selector: #selector(background),
                       name: UIApplication.didEnterBackgroundNotification, object: nil)
  }

  private func play(_ id: Int, _ keys: [String]) -> Bool {
    stop()
    guard let audio = bank?.wave(keys), let next = try? AVAudioPlayer(data: audio)
    else { return false }
    token = id
    player = next
    next.delegate = self
    guard next.prepareToPlay(), next.play() else { stop(); return false }

    // play() accepts a request. Wait for the playback clock for NF-2.
    let deadline = ProcessInfo.processInfo.systemUptime + 1
    timer = Timer.scheduledTimer(withTimeInterval: 0.01, repeats: true) { [weak self] tick in
      guard let self = self, let current = self.player, self.token == id
      else { tick.invalidate(); return }
      if current.isPlaying && current.currentTime > 0 {
        tick.invalidate()
        self.channel.invokeMethod("started", arguments: id)
        // A route change can stop playback without a delegate completion.
        // Release suppression without replaying an interrupted prompt.
        self.timer = Timer.scheduledTimer(withTimeInterval: current.duration + 0.5,
                                         repeats: false) { [weak self] _ in
          if self?.token == id { self?.finish("cancelled") }
        }
      } else if ProcessInfo.processInfo.systemUptime > deadline {
        self.finish("failed")
      }
    }
    return true
  }

  private func stop() {
    timer?.invalidate()
    timer = nil
    player?.delegate = nil
    player?.stop()
    player = nil
  }

  private func finish(_ event: String) {
    guard player != nil else { return }
    stop()
    channel.invokeMethod(event, arguments: token)
  }

  @objc private func background() { finish("cancelled") }

  deinit {
    if let interruption = interruption { NotificationCenter.default.removeObserver(interruption) }
    stop()
  }

  func audioPlayerDidFinishPlaying(_ sender: AVAudioPlayer, successfully flag: Bool) {
    if player === sender { finish(flag ? "finished" : "failed") }
  }

  func audioPlayerDecodeErrorDidOccur(_ sender: AVAudioPlayer, error: Error?) {
    if player === sender { finish("failed") }
  }
}
