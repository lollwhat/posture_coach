import Foundation

struct HeartBank {
  private let clips: [String: Data]

  init?(url: URL) {
    guard let bytes = try? Data(contentsOf: url, options: .mappedIfSafe),
          let bank = try? PropertyListDecoder().decode([String: Data].self, from: bytes)
    else { return nil }
    clips = bank
  }

  // All clips are 24 kHz mono signed 16-bit little-endian PCM. Validate the
  // whole utterance before play. One WAV means no per-segment callbacks/gaps.
  func wave(_ keys: [String]) -> Data? {
    guard !keys.isEmpty else { return nil }
    var pcm = Data()
    for key in keys {
      guard let clip = clips[key], clip.count >= 4800, clip.count.isMultiple(of: 2),
            pcm.count + clip.count <= 48_000 * 30 else { return nil }
      pcm.append(clip)
    }
    var wave = Data("RIFF".utf8)
    func append(_ n: Int) {
      withUnsafeBytes(of: UInt32(n).littleEndian) { wave.append(contentsOf: $0) }
    }
    append(36 + pcm.count)
    wave.append(contentsOf: "WAVEfmt ".utf8)
    append(16)
    wave.append(contentsOf: [1, 0, 1, 0]) // PCM, one channel
    append(24_000)
    append(48_000)
    wave.append(contentsOf: [2, 0, 16, 0]) // bytes per frame, bits per sample
    wave.append(contentsOf: "data".utf8)
    append(pcm.count)
    wave.append(pcm)
    return wave
  }
}
