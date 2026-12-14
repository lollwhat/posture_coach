// Compile with the same HeartBank.swift as Runner. No playback or microphone.
import AVFAudio
import Foundation

@main
struct Check {
  static func main() throws {
    let url = URL(fileURLWithPath: CommandLine.arguments[1])
    let bank = HeartBank(url: url)!
    let entries = try PropertyListDecoder().decode([String: Data].self, from: Data(contentsOf: url))
    precondition(entries.count == 253)
    precondition(bank.wave([]) == nil)
    precondition(bank.wave(["1", "missing", "Done"]) == nil)

    func verify(_ keys: [String]) throws {
      guard let audio = bank.wave(keys) else { fatalError("Missing segment in \(keys)") }
      let player = try AVAudioPlayer(data: audio)
      let expected = keys.reduce(0) { $0 + entries[$1]!.count }
      precondition(audio.count == expected + 44)
      precondition(abs(player.duration - Double(expected) / 48000) < 0.001)
    }
    for key in entries.keys { try verify([key]) }
    for n in 1...180 {
      let units = n == 1 ? "second" : "seconds"
      try verify(["Rest extended by \(n) \(units)"])
      if n == 1 || n % 15 == 0 {
        try verify(["That's it", "8", "Done", "Rest for \(n) \(units)"])
      }
    }
    for n in 1...30 {
      try verify(["Keep your elbows level", String(n), "Done"])
      try verify(["If comfortable, lower your back knee", String(n), "Done", "Switch legs",
                  "Do the same number of reps at your own pace", "This side isn't tracked",
                  "Tap Done when you finish"])
    }
    print("Decoded all 253 keys, rest values and representative final composites.")
  }
}
