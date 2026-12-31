// Holds the Mac's sound back on its way to one output: a tap takes what the other apps play there, and PlayApart plays it later.
// macOS asks the person for that once. When PlayApart ends, also by a crash, macOS gives the apps their direct way back.
import AudioToolbox
import CoreAudio
import Foundation
import PlayApartCore
import os

final class SoundDelayer {
    enum Trouble { case nothingHeard, notStarted }
    static let name = "PlayApart delay", uidStart = Helper.app + ".delay."   // its own device in macOS's list: no output to choose
    private static let lookSeconds = 1.0, stopSeconds = 2.0, inputStreams = 1
    private static let log = Logger(subsystem: Helper.app, category: "delay")
    private let queue = DispatchQueue(label: "playapart.delay")   // macOS can take seconds to start an output
    private let inTrouble: (Trouble) -> Void
    // On that queue only:
    private var output: Output?, seconds = 0.0, resting = false
    private var tap = AudioObjectID(kAudioObjectUnknown), device = AudioObjectID(kAudioObjectUnknown), player: AudioDeviceIOProcID?
    private var line: DelayLine?, watch = DelayWatch(at: Date(), wasHeard: false), looks: DispatchSourceTimer?, turns = 0, heard = 0, rate = 0.0

    /// "inTrouble": called on the main thread; the sound plays directly again then.
    init(inTrouble: @escaping (Trouble) -> Void) { self.inTrouble = inTrouble }

    static var isPossible: Bool { if #available(macOS 14.2, *) { return true } else { return false } }

    /// 0: the sound goes its direct way.
    func apply(_ seconds: Double, to output: Output?) {
        guard #available(macOS 14.2, *) else { return }
        queue.async { [self] in
            guard let output, seconds > 0 else { return stop() }
            if output == self.output { if seconds != self.seconds { line?.set(seconds); self.seconds = seconds }; return }
            stop(); self.output = output; self.seconds = seconds
            play()
        }
    }
    /// Before PlayApart ends or the Mac sleeps. It waits a little only: macOS's question can still be open.
    func stopNow() {
        let stopped = DispatchSemaphore(value: 0)
        queue.async { self.stop(); stopped.signal() }
        _ = stopped.wait(timeout: .now() + Self.stopSeconds)
    }

    @available(macOS 14.2, *) private func play() {
        guard let output else { return }
        guard start(output) else { stop(); Self.log.error("not started"); DispatchQueue.main.async { self.inTrouble(.notStarted) }; return }
        Self.log.notice("on: \(self.seconds, format: .fixed(precision: 2), privacy: .public) s")
        watch = DelayWatch(at: Date(), wasHeard: Settings.wasHeard); turns = 0; heard = 0
        let looks = DispatchSource.makeTimerSource(queue: queue)
        looks.schedule(deadline: .now() + Self.lookSeconds, repeating: Self.lookSeconds); looks.setEventHandler { [weak self] in self?.look() }
        looks.resume(); self.looks = looks
    }
    @available(macOS 14.2, *) private func look() {
        guard let output else { return }
        let plays = AudioProcesses.play(to: output)
        if resting { if plays { resting = false; end(); play() }; return }
        guard let line else { return }
        if let now = AudioOutputs.rate(device), now != rate { end(); looks?.cancel(); return play() }   // the line counts samples
        let isHeard = line.heard != heard, isAsked = line.turns != turns
        heard = line.heard; turns = line.turns
        if isHeard, !Settings.wasHeard { Settings.wasHeard = true }
        switch watch.see(othersPlay: plays, heard: isHeard, asked: isAsked, at: Date()) {
        case .fine: break
        case .quiet: Self.log.notice("quiet: let go"); end(); resting = true   // the looks go on
        case .nothingHeard: Self.log.error("nothing heard"); stop(); DispatchQueue.main.async { self.inTrouble(.nothingHeard) }
        case .stopped:
            let isThere = AudioOutputs.all().contains(output)   // headphones that were pulled out are no fault
            Self.log.error("the output stopped asking, there: \(isThere)"); stop()
            if isThere { DispatchQueue.main.async { self.inTrouble(.notStarted) } }
        }
    }
    private func stop() {
        if output != nil { Self.log.notice("off") }
        looks?.cancel(); looks = nil; end(); output = nil; seconds = 0; resting = false
    }
    /// Takes everything down; the order matters: nobody may use the line any more when it is freed.
    private func end() {
        if let player { AudioDeviceStop(device, player); AudioDeviceDestroyIOProcID(device, player) }
        player = nil
        if device != kAudioObjectUnknown { AudioHardwareDestroyAggregateDevice(device); device = AudioObjectID(kAudioObjectUnknown) }
        if #available(macOS 14.2, *), tap != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tap); tap = AudioObjectID(kAudioObjectUnknown) }
        line?.free(); line = nil
    }
    @available(macOS 14.2, *) private func start(_ output: Output) -> Bool {
        guard let own = AudioProcesses.own() else { return false }   // else it would hear itself
        let about = CATapDescription(excludingProcesses: [own], deviceUID: output.uid, stream: 0)   // only what goes to this output
        about.isPrivate = true; about.muteBehavior = .mutedWhenTapped; about.name = Self.name
        guard AudioHardwareCreateProcessTap(about, &tap) == noErr else { return false }
        let parts: [String: Any] = [
            kAudioAggregateDeviceNameKey: Self.name, kAudioAggregateDeviceUIDKey: Self.uidStart + UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true, kAudioAggregateDeviceIsStackedKey: false, kAudioAggregateDeviceMainSubDeviceKey: output.uid,
            // Without its microphone: a Bluetooth headset would go over to the sound of a phone call.
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: output.uid, kAudioSubDeviceInputChannelsKey: 0]],
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: about.uuid.uuidString, kAudioSubTapDriftCompensationKey: true]]]
        guard AudioHardwareCreateAggregateDevice(parts as CFDictionary, &device) == noErr,
              AudioOutputs.streams(device, kAudioObjectPropertyScopeInput) == Self.inputStreams, let rate = AudioOutputs.rate(device), rate > 0 else { return false }
        let line = DelayLine(rate: rate, seconds: seconds)
        self.line = line; self.rate = rate
        guard AudioDeviceCreateIOProcIDWithBlock(&player, device, nil, { _, input, _, output, _ in
            let outs = UnsafeMutableAudioBufferListPointer(output)
            for buffer in outs { if let bytes = buffer.mData { memset(bytes, 0, Int(buffer.mDataByteSize)) } }
            guard let from = Self.place(UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))), let to = Self.place(outs) else { return }
            line.turn(from.place, to.place, frames: min(from.frames, to.frames))
        }) == noErr, let player else { return false }
        return AudioDeviceStart(device, player) == noErr
    }
    /// The first two channels, in one buffer or each in its own.
    private static func place(_ buffers: UnsafeMutableAudioBufferListPointer) -> (place: DelayLine.Place, frames: Int)? {
        guard let first = buffers.first, first.mNumberChannels > 0, let left = first.mData?.assumingMemoryBound(to: Float.self) else { return nil }
        let step = Int(first.mNumberChannels), frames = Int(first.mDataByteSize) / MemoryLayout<Float>.size / step
        let right = step > 1 ? left + 1 : buffers.count > 1 && buffers[1].mNumberChannels == 1 ? buffers[1].mData?.assumingMemoryBound(to: Float.self) : nil
        return (DelayLine.Place(left: left, right: right, step: step), frames)
    }
}

/// The apps in CoreAudio's own list.
enum AudioProcesses {
    static func own() -> AudioObjectID? {
        var translate = AudioOutputs.address(kAudioHardwarePropertyTranslatePIDToProcessObject), pid = getpid(), id = AudioObjectID(kAudioObjectUnknown), size = UInt32(MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(AudioOutputs.system, &translate, UInt32(MemoryLayout<pid_t>.size), &pid, &size, &id) == noErr, id != kAudioObjectUnknown else { return nil }
        return id
    }
    /// Whether another app plays to it now.
    static func play(to output: Output) -> Bool {
        let own = own()
        return all().contains { $0 != own && AudioOutputs.isOn($0, kAudioProcessPropertyIsRunningOutput) && AudioOutputs.ids($0, kAudioProcessPropertyDevices, kAudioObjectPropertyScopeOutput).contains(output.id) }
    }
    /// The bundle ids of the apps that listen to a microphone now.
    static func recording() -> [String] {
        all().filter { AudioOutputs.isOn($0, kAudioProcessPropertyIsRunningInput) }.map { AudioOutputs.text($0, kAudioProcessPropertyBundleID) }
    }
    private static func all() -> [AudioObjectID] { AudioOutputs.ids(AudioOutputs.system, kAudioHardwarePropertyProcessObjectList) }
}
