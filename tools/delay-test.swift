// The parts of test-delay.sh. It is compiled together with PlayApart's own SoundDelayer, AudioOutputs and rules.
//   noise <wav> <seconds>                           a sound in which every moment differs
//   play <output> <wav> <seconds> <volume>          an app that plays; it waits first, so that the recorders are ready
//   hold <output> <delay> <seconds>                 PlayApart
//   record <output> <file> <seconds> <pid>          what that program plays to the output
//   compare <played> <held back> <volume>           sample by sample
import Accelerate
import AVFoundation
import CoreAudio
import Foundation

let rate = 48000.0, loudest = 6000, playerWaits = 3.0, bytesOfFloat = MemoryLayout<Float>.size
let audible: Float = 0.001, equal: Float = 0.0001, startMoment = 0.01   // the first turn after taking over is no whole one
func fail(_ words: String) -> Never { print(words); exit(1) }
func wait(_ seconds: Double) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }
func output(_ name: String) -> Output { AudioOutputs.all().first { $0.name == name } ?? { fail("no output “\(name)”") }() }

func noise(_ file: String, _ seconds: Double) {
    let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)!, frames = AVAudioFrameCount(rate * seconds)
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!; buffer.frameLength = frames
    for i in 0..<Int(frames) { buffer.floatChannelData![0][i] = Float(Int.random(in: -loudest...loudest)) / Float(Int16.max) }
    try! AVAudioFile(forWriting: URL(fileURLWithPath: file), settings: format.settings).write(from: buffer)
}
func play(_ to: Output, _ file: String, _ seconds: Double, _ volume: Float) {
    let player = AVPlayer(url: URL(fileURLWithPath: file)); player.audioOutputDeviceUniqueID = to.uid; player.volume = volume
    wait(playerWaits); player.play(); wait(seconds)
}
func hold(_ to: Output, _ delay: Double, _ seconds: Double) {
    let delayer = SoundDelayer { print("news: \($0)") }
    delayer.apply(delay, to: to); wait(seconds); delayer.stopNow()
}
func process(_ pid: pid_t) -> AudioObjectID {
    var asked = AudioOutputs.address(kAudioHardwarePropertyTranslatePIDToProcessObject), pid = pid, id = AudioObjectID(kAudioObjectUnknown), size = UInt32(MemoryLayout<AudioObjectID>.size)
    for _ in 0..<20 where id == kAudioObjectUnknown { AudioObjectGetPropertyData(AudioOutputs.system, &asked, UInt32(MemoryLayout<pid_t>.size), &pid, &size, &id); wait(0.1) }
    return id
}
func record(_ from: Output, _ file: String, _ seconds: Double, _ pid: pid_t) {
    let about = CATapDescription(processes: [process(pid)], deviceUID: from.uid, stream: 0); about.isPrivate = true; about.muteBehavior = .unmuted
    var tap = AudioObjectID(kAudioObjectUnknown), device = tap, reader: AudioDeviceIOProcID?
    let parts: [String: Any] = [kAudioAggregateDeviceNameKey: "delay test", kAudioAggregateDeviceUIDKey: SoundDelayer.uidStart + UUID().uuidString, kAudioAggregateDeviceIsPrivateKey: true,
        kAudioAggregateDeviceMainSubDeviceKey: from.uid, kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: from.uid]], kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: about.uuid.uuidString]]]
    guard AudioHardwareCreateProcessTap(about, &tap) == noErr, AudioHardwareCreateAggregateDevice(parts as CFDictionary, &device) == noErr else { fail("can't record") }
    let most = Int(rate * 2 * seconds), all = UnsafeMutablePointer<Float>.allocate(capacity: most), count = UnsafeMutablePointer<Int>.allocate(capacity: 1); count.pointee = 0
    AudioDeviceCreateIOProcIDWithBlock(&reader, device, nil) { _, input, _, output, _ in
        for buffer in UnsafeMutableAudioBufferListPointer(output) { if let bytes = buffer.mData { memset(bytes, 0, Int(buffer.mDataByteSize)) } }
        guard let last = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input)).last, let from = last.mData?.assumingMemoryBound(to: Float.self) else { return }   // the tap comes last
        let step = Int(last.mNumberChannels)
        for frame in 0..<Int(last.mDataByteSize) / bytesOfFloat / step where count.pointee < most { all[count.pointee] = from[frame * step]; count.pointee += 1 }
    }
    AudioDeviceStart(device, reader); wait(seconds)
    AudioDeviceStop(device, reader); if let reader { AudioDeviceDestroyIOProcID(device, reader) }; AudioHardwareDestroyAggregateDevice(device); AudioHardwareDestroyProcessTap(tap)
    try! Data(bytes: all, count: count.pointee * bytesOfFloat).write(to: URL(fileURLWithPath: file), options: .atomic)
}
func compare(_ played: String, _ held: String, _ volume: Float) {
    func load(_ file: String) -> [Float] { (try? Data(contentsOf: URL(fileURLWithPath: file)))?.withUnsafeBytes { $0.bindMemory(to: Float.self).map { $0 / volume } } ?? [] }
    let a = load(played), b = load(held), piece = 4096
    guard let begin = b.firstIndex(where: { abs($0) > audible }), let end = b.lastIndex(where: { abs($0) > audible }), end - begin > 4 * piece else { fail("FAILED: nothing was held back") }
    let from = (begin + end) / 2, part = Array(b[from..<from + piece]); var alike = [Float](repeating: 0, count: a.count - piece), top: Float = 0, at: vDSP_Length = 0
    vDSP_conv(a, 1, part, 1, &alike, 1, vDSP_Length(alike.count), vDSP_Length(piece)); vDSP_maxvi(alike, 1, &top, &at, vDSP_Length(alike.count))
    let distance = from - Int(at), first = begin + Int(startMoment * rate); var wrong = 0, compared = 0
    for i in first...end where a.indices.contains(i - distance) { compared += 1; if abs(b[i] - a[i - distance]) > equal { wrong += 1 } }
    print("\(compared) samples compared, \(wrong) differ"); if wrong > 0 || compared < 4 * piece { fail("FAILED: the held-back sound is no exact copy") }
    print("ok: an exact copy")
}

let words = CommandLine.arguments
switch (words.dropFirst().first ?? "", words.count) {
case ("noise", 4): noise(words[2], Double(words[3])!)
case ("play", 6): play(output(words[2]), words[3], Double(words[4])!, Float(words[5])!)
case ("hold", 5): hold(output(words[2]), Double(words[3])!, Double(words[4])!)
case ("record", 6): record(output(words[2]), words[3], Double(words[4])!, pid_t(words[5])!)
case ("compare", 5): compare(words[2], words[3], Float(words[4])!)
default: fail("see the first lines of tools/delay-test.swift")
}
