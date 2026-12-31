// Holds the Mac's sound back on its way to one output: a tap takes what the other apps play there, and PlayApart plays it later.
// macOS asks the person for that once. When PlayApart ends, also by a crash, macOS gives the apps their direct way back.
import AudioToolbox
import CoreAudio
import Foundation
import PlayApartCore
import os

final class SoundDelayer {
    enum News { case failed, nothingArrives(Bool) }
    static let name = "PlayApart delay", uidStart = Helper.app + ".delay."   // its own device in macOS's list: no output to choose
    private static let lookSeconds = 0.25, stopSeconds = 2.0
    private static let log = Logger(subsystem: Helper.app, category: "delay")
    private let queue = DispatchQueue(label: "playapart.delay")   // macOS can take seconds to start an output
    private let tell: (News) -> Void
    // On that queue only:
    private var output: Output?, seconds = 0.0, resting = false
    private var tap = AudioObjectID(kAudioObjectUnknown), about: AnyObject?, device = AudioObjectID(kAudioObjectUnknown), player: AudioDeviceIOProcID?
    private var line: DelayLine?, watch = DelayWatch(at: Date()), saidNothingArrives = false, looks: DispatchSourceTimer?, turns = 0, heard = 0, rate = 0.0

    /// "tell": called on the main thread. After "failed" the sound plays directly.
    init(tell: @escaping (News) -> Void) { self.tell = tell }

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
        guard start(output) else { stop(); Self.log.error("not started"); say(.failed); return }
        Self.log.notice("on: \(self.seconds, format: .fixed(precision: 2), privacy: .public) s")
        watch = DelayWatch(at: Date()); turns = 0; heard = 0
        let looks = DispatchSource.makeTimerSource(queue: queue)
        looks.schedule(deadline: .now() + Self.lookSeconds, repeating: Self.lookSeconds); looks.setEventHandler { [weak self] in self?.look() }
        self.looks?.cancel(); looks.resume(); self.looks = looks
    }
    @available(macOS 14.2, *) private func look() {
        guard let output else { return }
        let plays = AudioProcesses.play(to: output)
        if resting { if plays { resting = false; end(); play() }; return }
        guard let line else { return }
        if let now = AudioOutputs.rate(device), now != rate { end(); looks?.cancel(); return play() }   // the line counts samples
        let isHeard = line.heard != heard, isAsked = line.turns != turns
        heard = line.heard; turns = line.turns
        switch watch.see(othersPlay: plays, heard: isHeard, asked: isAsked, at: Date()) {
        case .stay: break
        case .hold, .listen:
            let holds = watch.holds
            Self.log.notice("holds: \(holds)")
            guard mute(holds) else { Self.log.error("not muted"); stop(); return say(.failed) }
            line.play(holds)   // after the direct way has ended: nothing is heard twice
        case .quiet: Self.log.notice("quiet: let go"); end(); resting = true   // the looks go on
        case .stopped:
            let isThere = AudioOutputs.all().contains(output)   // headphones that were pulled out are no fault
            Self.log.error("the output stopped asking, there: \(isThere)"); stop()
            if isThere { say(.failed) }
            return
        }
        if watch.nothingArrives != saidNothingArrives { saidNothingArrives = watch.nothingArrives; say(.nothingArrives(saidNothingArrives)) }
    }
    private func say(_ news: News) { DispatchQueue.main.async { self.tell(news) } }
    /// Whether the apps' direct way is closed.
    @available(macOS 14.2, *) private func mute(_ on: Bool) -> Bool {
        guard let about = about as? CATapDescription else { return false }
        about.muteBehavior = on ? .mutedWhenTapped : .unmuted
        var asked = AudioOutputs.address(kAudioTapPropertyDescription), value = Unmanaged.passUnretained(about)
        return AudioObjectSetPropertyData(tap, &asked, 0, nil, UInt32(MemoryLayout<Unmanaged<CATapDescription>>.size), &value) == noErr
    }
    private func stop() {
        if output != nil { Self.log.notice("off") }
        looks?.cancel(); looks = nil; end(); output = nil; seconds = 0; resting = false
        if saidNothingArrives { saidNothingArrives = false; say(.nothingArrives(false)) }
    }
    /// Takes everything down; the order matters: nobody may use the line any more when it is freed.
    private func end() {
        if let player { AudioDeviceStop(device, player); AudioDeviceDestroyIOProcID(device, player) }
        player = nil
        if device != kAudioObjectUnknown { AudioHardwareDestroyAggregateDevice(device); device = AudioObjectID(kAudioObjectUnknown) }
        if #available(macOS 14.2, *), tap != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tap); tap = AudioObjectID(kAudioObjectUnknown) }
        about = nil
        line?.free(); line = nil
    }
    @available(macOS 14.2, *) private func start(_ output: Output) -> Bool {
        guard let own = AudioProcesses.own() else { return false }   // else it would hear itself
        let about = CATapDescription(excludingProcesses: [own], deviceUID: output.uid, stream: 0)   // only what goes to this output
        about.isPrivate = true; about.muteBehavior = .unmuted; about.name = Self.name; self.about = about
        guard AudioHardwareCreateProcessTap(about, &tap) == noErr else { return false }
        let parts: [String: Any] = [
            kAudioAggregateDeviceNameKey: Self.name, kAudioAggregateDeviceUIDKey: Self.uidStart + UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true, kAudioAggregateDeviceIsStackedKey: false, kAudioAggregateDeviceMainSubDeviceKey: output.uid,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: output.uid]],
            // The tap runs on the output's own clock. Correcting for drift would only recalculate the sound: without it, it is an exact copy.
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: about.uuid.uuidString, kAudioSubTapDriftCompensationKey: false]]]
        let microphones = AudioOutputs.streams(output.id, kAudioObjectPropertyScopeInput)
        guard AudioHardwareCreateAggregateDevice(parts as CFDictionary, &device) == noErr,
              AudioOutputs.streams(device, kAudioObjectPropertyScopeInput) == microphones + 1, let rate = AudioOutputs.rate(device), rate > 0 else { return false }
        let line = DelayLine(rate: rate, seconds: seconds)
        self.line = line; self.rate = rate
        guard AudioDeviceCreateIOProcIDWithBlock(&player, device, nil, { _, input, _, output, _ in
            let outs = UnsafeMutableAudioBufferListPointer(output)
            for buffer in outs { if let bytes = buffer.mData { memset(bytes, 0, Int(buffer.mDataByteSize)) } }
            guard let from = Self.place(UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input)), after: microphones), let to = Self.place(outs) else { return }
            line.turn(from.place, to.place, frames: min(from.frames, to.frames))
        }) == noErr, let player else { return false }
        return leaveOut(microphones, player) && AudioDeviceStart(device, player) == noErr
    }
    /// The headset's own microphones: they come before the tap in the list of inputs. Nobody needs them here, and a Bluetooth
    /// headset would go over to the sound of a phone call. Their buffers come without data then.
    private func leaveOut(_ microphones: Int, _ player: AudioDeviceIOProcID) -> Bool {
        guard microphones > 0, let list = MemoryLayout<AudioHardwareIOProcStreamUsage>.offset(of: \.mStreamIsOn) else { return microphones == 0 }
        let all = microphones + 1, size = list + all * MemoryLayout<UInt32>.size
        let bytes = UnsafeMutableRawPointer.allocate(byteCount: max(size, MemoryLayout<AudioHardwareIOProcStreamUsage>.size), alignment: MemoryLayout<AudioHardwareIOProcStreamUsage>.alignment); defer { bytes.deallocate() }
        let usage = bytes.assumingMemoryBound(to: AudioHardwareIOProcStreamUsage.self)
        usage.pointee.mIOProc = unsafeBitCast(player, to: UnsafeMutableRawPointer.self); usage.pointee.mNumberStreams = UInt32(all)
        for stream in 0..<all { bytes.storeBytes(of: stream < microphones ? 0 : 1, toByteOffset: list + stream * MemoryLayout<UInt32>.size, as: UInt32.self) }
        var asked = AudioOutputs.address(kAudioDevicePropertyIOProcStreamUsage, kAudioObjectPropertyScopeInput)
        return AudioObjectSetPropertyData(device, &asked, 0, nil, UInt32(size), bytes) == noErr
    }
    /// The first two channels, in one buffer or each in its own.
    private static func place(_ buffers: UnsafeMutableAudioBufferListPointer, after skipped: Int = 0) -> (place: DelayLine.Place, frames: Int)? {
        guard buffers.count > skipped else { return nil }
        let first = buffers[skipped]
        guard first.mNumberChannels > 0, let left = first.mData?.assumingMemoryBound(to: Float.self) else { return nil }
        let step = Int(first.mNumberChannels), frames = Int(first.mDataByteSize) / MemoryLayout<Float>.size / step
        let right = step > 1 ? left + 1 : buffers.count > skipped + 1 && buffers[skipped + 1].mNumberChannels == 1 ? buffers[skipped + 1].mData?.assumingMemoryBound(to: Float.self) : nil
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
