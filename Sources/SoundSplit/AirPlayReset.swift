// Restarts macOS's AirPlay service, the way out of a stuck connection. The admin helper does it when the person has allowed
// it; else macOS asks for an administrator's password itself, and SoundSplit never sees it.
import Foundation
import SoundSplitCore

enum AirPlayReset {
    private static let runner = "/usr/bin/osascript"
    private static let script = "do shell script \"/usr/bin/killall -9 AirPlayXPCHelper\" with prompt \"\(Texts.restartPrompt)\" with administrator privileges"

    /// Runs off the main thread and answers on it.
    static func run(then answer: @escaping (ResetResult) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async { let result = restart(); DispatchQueue.main.async { answer(result) } }
    }
    /// Waits for it: not on the main thread.
    static func restart() -> ResetResult {
        if AdminHelper.restartAirPlay() { return .restarted }
        let process = Process(), errors = Pipe()
        process.executableURL = URL(fileURLWithPath: runner)
        process.arguments = ["-e", script]
        process.standardOutput = FileHandle.nullDevice; process.standardError = errors
        var result = ResetResult.failed
        if (try? process.run()) != nil {
            let said = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            process.waitUntilExit()
            result = resetResult(status: process.terminationStatus, said: said)
        }
        return result
    }
}
