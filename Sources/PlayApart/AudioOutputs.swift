// The Mac's sound outputs, through CoreAudio.
import CoreAudio
import Foundation
import PlayApartCore

enum AudioOutputs {
    static let system = AudioObjectID(kAudioObjectSystemObject)
    private static let probeSeconds = 5.0   // an AirPlay output can start late; 1 to 2 s seen

    static func address(_ selector: AudioObjectPropertySelector,
                                _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }
    static func text(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String {
        var where_ = address(selector), value: Unmanaged<CFString>?, size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(id, &where_, 0, nil, &size, &value) == noErr, let value else { return "" }
        return value.takeRetainedValue() as String
    }
    static func ids(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> [AudioObjectID] {
        var list = address(selector, scope), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &list, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(id, &list, 0, nil, &size, &ids) == noErr else { return [] }
        return Array(ids.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
    }
    static func isOn(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> Bool {
        var asked = address(selector), value: UInt32 = 0, size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(id, &asked, 0, nil, &size, &value) == noErr && value != 0
    }
    static func streams(_ id: AudioObjectID, _ scope: AudioObjectPropertyScope) -> Int { ids(id, kAudioDevicePropertyStreams, scope).count }
    static func rate(_ id: AudioObjectID) -> Double? {
        var asked = address(kAudioDevicePropertyNominalSampleRate), value = 0.0, size = UInt32(MemoryLayout<Double>.size)
        return AudioObjectGetPropertyData(id, &asked, 0, nil, &size, &value) == noErr ? value : nil
    }
    /// How many channels it plays; 0 when they are in several streams: the delay can take only one.
    static func channels(_ id: AudioObjectID) -> Int {
        guard streams(id, kAudioObjectPropertyScopeOutput) == 1 else { return 0 }
        var asked = address(kAudioDevicePropertyStreamConfiguration, kAudioObjectPropertyScopeOutput), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &asked, 0, nil, &size) == noErr, size > 0 else { return 0 }
        let bytes = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment); defer { bytes.deallocate() }
        guard AudioObjectGetPropertyData(id, &asked, 0, nil, &size, bytes) == noErr else { return 0 }
        return UnsafeMutableAudioBufferListPointer(bytes.assumingMemoryBound(to: AudioBufferList.self)).reduce(0) { $0 + Int($1.mNumberChannels) }
    }

    /// Without PlayApart's own device for the delayed sound: nobody can choose it.
    static func all() -> [Output] {
        ids(system, kAudioHardwarePropertyDevices).filter { streams($0, kAudioObjectPropertyScopeOutput) > 0 }.map {
            Output(id: $0, name: text($0, kAudioObjectPropertyName), uid: text($0, kAudioDevicePropertyDeviceUID), canBeChosen: canBeChosen($0))
        }.filter { !$0.uid.hasPrefix(SoundDelayer.uidStart) }
    }
    private static func canBeChosen(_ id: AudioObjectID) -> Bool {
        var can = address(kAudioDevicePropertyDeviceCanBeDefaultDevice, kAudioObjectPropertyScopeOutput), value: UInt32 = 0, size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(id, &can, 0, nil, &size, &value) == noErr && value != 0
    }
    static func currentID() -> UInt32? {
        var current = address(kAudioHardwarePropertyDefaultOutputDevice), id = AudioObjectID(0), size = UInt32(MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &current, 0, nil, &size, &id) == noErr, id != kAudioObjectUnknown else { return nil }
        return id
    }
    static func choose(_ output: Output) -> Bool {
        var current = address(kAudioHardwarePropertyDefaultOutputDevice), id = output.id
        return AudioObjectSetPropertyData(system, &current, 0, nil, UInt32(MemoryLayout<AudioObjectID>.size), &id) == noErr
    }
    /// Whether any app plays to it right now.
    static func isPlaying(_ output: Output) -> Bool {
        var running = address(kAudioDevicePropertyDeviceIsRunningSomewhere), value: UInt32 = 0, size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(output.id, &running, 0, nil, &size, &value) == noErr && value != 0
    }
    enum Start { case plays, silent, refused }
    /// Plays silence to it: a stuck AirPlay connection keeps its name in the list but refuses to start.
    static func start(_ output: Output) -> Start {
        let asked = DispatchSemaphore(value: 0)   // signalled each time the output asks for sound
        var player: AudioDeviceIOProcID?
        let made = AudioDeviceCreateIOProcIDWithBlock(&player, output.id, nil) { _, _, _, data, _ in
            for buffer in UnsafeMutableAudioBufferListPointer(data) { if let bytes = buffer.mData { memset(bytes, 0, Int(buffer.mDataByteSize)) } }
            asked.signal()
        }
        guard made == noErr, let player else { return .silent }   // the output has just gone: not stuck
        defer { AudioDeviceDestroyIOProcID(output.id, player) }
        guard AudioDeviceStart(output.id, player) == noErr else { return .refused }
        defer { AudioDeviceStop(output.id, player) }
        return asked.wait(timeout: .now() + probeSeconds) == .success ? .plays : .silent
    }
    static func onChange(on queue: DispatchQueue, _ changed: @escaping () -> Void) {
        for selector in [kAudioHardwarePropertyDevices, kAudioHardwarePropertyDefaultOutputDevice] {
            var watched = address(selector)
            AudioObjectAddPropertyListenerBlock(system, &watched, queue) { _, _ in changed() }
        }
    }
}
