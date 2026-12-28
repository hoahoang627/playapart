// The admin helper: its name, what it can be asked, and who may ask. It runs as root, so it takes no words from outside:
// one request, no arguments, one fixed command.
import Foundation
import Security

@objc public protocol HelperRequests {
    func restartAirPlay(_ answer: @escaping (Bool) -> Void)
}

public enum Helper {
    public static let service = "com.hoahoang.soundsplit.helper"   // also its launchd plist's name and label (build.sh)
    public static let plist = service + ".plist"
    public static let app = "com.hoahoang.soundsplit"
    public static let command = "/usr/bin/killall", arguments = ["-9", "AirPlayXPCHelper"]   // a plain kill is ignored (2026-12-27)
    /// Between two restarts. Any program of the person's can start SoundSplit and have it ask; so it can't do that in a loop
    /// that leaves no time to connect (20 s, 2026-12-28).
    public static let restSeconds = 60.0

    /// Only code with this identifier, signed by the same developer team. Nil without a team (a build signed ad hoc): then
    /// nobody may ask. The team comes from a signature; anything but letters and digits would change the rule's meaning.
    public static func rule(identifier: String, team: String?) -> String? {
        guard let team, !team.isEmpty, team.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return nil }
        return "anchor apple generic and identifier \"\(identifier)\" and certificate leaf[subject.OU] = \"\(team)\""
    }
    /// The team that signed the running program: the app and its helper trust only each other's.
    public static func ownTeam() -> String? {
        var code: SecCode?, onDisk: SecStaticCode?, info: CFDictionary?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code, SecCodeCopyStaticCode(code, [], &onDisk) == errSecSuccess, let onDisk,
              SecCodeCopySigningInformation(onDisk, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess else { return nil }
        return (info as? [CFString: Any])?[kSecCodeInfoTeamIdentifier] as? String
    }
    public static func mayRestart(last: Date?, now: Date) -> Bool { last.map { now.timeIntervalSince($0) >= restSeconds } ?? true }
}
