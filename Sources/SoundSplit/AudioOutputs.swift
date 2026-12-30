// The Mac's sound outputs, through CoreAudio.
import CoreAudio
import Foundation
import SoundSplitCore

enum AudioOutputs {
    private static let system = AudioObjectID(kAudioObjectSystemObject)
    private static let probeSeconds = 5.0   // an AirPlay output can start late; 1 to 2 s seen

    private static func address(_ selector: AudioObjectPropertySelector,
                                _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }
    private static func text(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String {
        var where_ = address(selector), value: Unmanaged<CFString>?, size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(id, &where_, 0, nil, &size, &value) == noErr, let value else { return "" }
        return value.takeRetainedValue() as String
    }
    private static func hasOutput(_ id: AudioObjectID) -> Bool {
        var streams = address(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeOutput), size: UInt32 = 0
        return AudioObjectGetPropertyDataSize(id, &streams, 0, nil, &size) == noErr && size > 0
    }

    static func all() -> [Output] {
        var devices = address(kAudioHardwarePropertyDevices), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &devices, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &devices, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.prefix(Int(size) / MemoryLayout<AudioObjectID>.size).filter(hasOutput).map {
            Output(id: $0, name: text($0, kAudioObjectPropertyName), uid: text($0, kAudioDevicePropertyDeviceUID), canBeChosen: canBeChosen($0))
        }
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
