// Restarts macOS's AirPlay service, the way out of a stuck connection. macOS asks for an administrator's password itself;
// SoundSplit never sees it.
import Foundation
import SoundSplitCore

enum AirPlayReset {
    private static let runner = "/usr/bin/osascript", cancelled = "-128"   // AppleScript's number for "the person cancelled"
    private static let script = "do shell script \"/usr/bin/killall -9 AirPlayXPCHelper\" with prompt \"\(Texts.restartPrompt)\" with administrator privileges"

    /// Runs off the main thread and answers on it.
    static func run(then answer: @escaping (ResetResult) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let process = Process(), errors = Pipe()
            process.executableURL = URL(fileURLWithPath: runner)
            process.arguments = ["-e", script]
            process.standardOutput = FileHandle.nullDevice; process.standardError = errors
            var result = ResetResult.failed
            if (try? process.run()) != nil {
                let said = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                process.waitUntilExit()
                result = process.terminationStatus == 0 ? .restarted : said.contains(cancelled) ? .cancelled : .failed
            }
            DispatchQueue.main.async { answer(result) }
        }
    }
}
