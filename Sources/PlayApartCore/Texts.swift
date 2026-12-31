// What the menu says.
import Foundation

public enum Outcome: Equatable {
    case done
    case needsPermission
    case notFound(String)     // the device wasn't offered in Control Center
    case notConnected(String) // chosen, but macOS didn't connect it in time
    case notStopped(String)   // the picture is still there
    case windowNotMoved(String)  // the second screen is there
    case noWindow(String)        // that app has none to move
    case needsLid(String)        // the screen is the Mac's only one and would go dark
    case noContentChoice(String) // macOS's choice of what the screen shows didn't open
    case stuck                // connected by name, but macOS can't start sound on it
    case stillStuck           // the same after AirPlay was restarted
    case lost                 // Control Center doesn't look as expected
}

extension Outcome {
    /// Nothing new was chosen for the screen.
    var isBeforeTheChoice: Bool {
        switch self {
        case .needsPermission, .noWindow, .needsLid, .noContentChoice, .lost: return true
        case .done, .notFound, .notConnected, .notStopped, .windowNotMoved, .stuck, .stillStuck: return false
        }
    }
}

public enum ResetResult { case restarted, cancelled, failed }

private let personCancelled = "-128"              // AppleScript's number for it
private let wasNotRunning = "No matching processes" // killall's words: macOS starts the service again when it is needed

public func resetResult(status: Int32, said: String) -> ResetResult {
    if status == 0 || said.contains(wasNotRunning) { return .restarted }
    return said.contains(personCancelled) ? .cancelled : .failed
}

public enum Texts {
    public static let chooseBoth = "Choose your speaker and your TV, or no TV, in Settings"
    public static let noScreen = "No TV, only sound"
    public static let settings = "Settings…"
    public static let settingsTitle = "PlayApart Settings"
    public static let speakerLabel = "Sound on"
    public static let screenLabel = "Picture on"
    public static let chooseDevice = "Choose…"
    public static let openAtLogin = "Open PlayApart when the Mac starts"
    public static let loginRefused = "macOS didn't allow it. Switch on PlayApart in System Settings › General › Login Items."
    public static let permissionLabel = "Connect AirPlay devices"
    public static let permissionGiven = "Allowed"
    public static let permissionMissing = "Not allowed"
    public static let permissionButton = "Allow…"
    public static let restartLabel = "If there is no sound"
    public static let restartButton = "Restart AirPlay…"
    public static let restartExplained = "Restarts the Mac's AirPlay when a connection is stuck. The picture stops for a moment. The menu does this by itself when it is needed."
    public static let keepLabel = "Keep them connected"
    public static let keepExplained = "Reconnects a picture that drops, once and only if the TV says it is on, and moves the sound back to your speaker when macOS takes it along to the TV. What you change in Control Center stays as you leave it."
    public static let helperLabel = "Restart AirPlay without a password"
    public static let repair = "Repair", notNow = "Not Now"
    public static func repairExplained(hasPicture: Bool) -> String {
        "PlayApart can restart the Mac's AirPlay and connect everything again. " + (hasPicture ? "The picture goes dark for about 20 seconds." : "It takes about 20 seconds.")
    }
    public static func deadSpeaker(_ name: String) -> String { "No sound reaches “\(name)” any more" }
    public static let restartPrompt = "PlayApart wants to restart the Mac's AirPlay."
    public static let quit = "Quit PlayApart"
    public static let working = "Connecting…"
    // The menu: two lists to choose from
    public static func showOn(_ screen: String) -> String { "Show on \(screen)" }
    public static let playOn = "Play sound on"
    static let nothing = "Nothing", wholeDesktop = "Whole desktop", oneApp = "Only one app"
    static func oneApp(_ name: String?) -> String { "\(oneApp): \(name ?? "none yet")" }
    /// With the lid closed, a click can change nothing that one sees.
    public static func onlyScreen(_ screen: String) -> String { "“\(screen)” is the Mac's only screen now. To use both, open the lid" }
    // The held-back sound
    public static let delayLabel = "Sound delay"
    static let off = "Off"
    static func seconds(_ seconds: Double) -> String { String(format: "%.2f s", locale: Locale(identifier: "en_US_POSIX"), seconds) }
    public static func delay(_ seconds: Double) -> String { seconds > 0 ? Self.seconds(seconds) : off }
    static func later(_ seconds: Double) -> String { seconds > 0 ? bracket + Self.seconds(seconds) + " later)" : "" }
    public static func delayExplained(_ offer: DelayOffer, isPossible: Bool) -> String {
        guard isPossible else { return "This needs macOS 14.2 or later." }
        switch offer {
        case .offered(let name): return "The TV shows the picture a little later than “\(name)” plays the sound. Start a film on the TV and move the slider until voices match the lips. PlayApart remembers it for “\(name)” and uses it only while there is a picture on the TV, never during a call. macOS asks you once to allow it, and shows a violet dot beside the clock while it is on."
        case .airPlay(let name): return "“\(name)” plays through AirPlay, and most apps wait for that by themselves. The slider is for headphones, Bluetooth and the Mac's own speakers: choose one of them in the menu first."
        case .screen: return "The TV plays the sound together with the picture. The slider is for headphones, Bluetooth and the Mac's own speakers."
        case .tooManyChannels(let name): return "PlayApart can't hold the sound of “\(name)” back yet: it can do that only for outputs with one or two channels."
        case .nothing: return "The Mac has no sound output now."
        }
    }
    /// Under the slider, in place of the explanation. "name": what the person calls the app.
    public static func delayPaused(_ pause: DelayPause, name: String?) -> String {
        switch pause {
        case .noPicture: return "Saved. It starts when there is a picture on the TV."
        case .nothingArrives: return "Off for now: an app plays, but its sound doesn't reach PlayApart. If you hear it, allow PlayApart in System Settings › Privacy & Security › Screen & System Audio Recording."
        case .call(let id): return "Off for now: \(name ?? id) is using the microphone, and nobody can talk with a delay."
        }
    }
    public static let delayGetsNothing = "The sound isn't delayed: it doesn't reach PlayApart. Settings say more"   // a menu line: short
    public static let delayNotStarted = "The sound couldn't be held back, so it plays directly. Move the slider to try once more"
    public static let noApps = "No app to show"
    static let bracket = " ("
    static func notByAirPlay(_ name: String) -> String { name + bracket + "not by AirPlay)" }
    /// Behind a speaker that isn't connected: macOS drops the screen when it is.
    static func meanwhile(_ shows: Showing) -> String { bracket + (shows == .oneApp ? "you pick the app again)" : "the TV goes dark for a moment)") }
    public static func message(_ outcome: Outcome) -> String? {
        switch outcome {
        case .done: return nil
        case .needsPermission: return "PlayApart needs your permission first: choose Settings, then Allow"
        case .notFound(let name): return "“\(name)” isn't in the Mac's list. Is it on, and on the same network?"
        case .notConnected(let name): return "The Mac couldn't connect to “\(name)”. Try again"
        case .notStopped(let name): return "The picture on “\(name)” didn't stop. Stop it in Control Center › Screen Mirroring"
        case .lost: return "PlayApart couldn't find its way in Control Center. Close it and try again"
        case .windowNotMoved(let name): return "“\(name)” is a second screen now, but the window didn't go there. Drag it over the edge of the Mac's screen"
        case .noWindow(let name): return "PlayApart couldn't reach a window of “\(name)”. Click that window once, then choose it again"
        case .needsLid(let name): return "Open the Mac's lid first. “\(name)” goes dark for a moment, and the Mac would fall asleep"
        case .noContentChoice(let name): return "macOS didn't open its choice. In Control Center › Screen Mirroring, choose what “\(name)” shows"
        case .stuck: return "The Mac's AirPlay is stuck. Choose it again to restart AirPlay"
        case .stillStuck: return "AirPlay is still stuck. Switch the speaker off and on, or restart the Mac"
        }
    }
}

extension Texts {
    /// Under the permission. "asked": the person has pressed the button already.
    public static func permission(given: Bool, asked: Bool, route: PermissionRoute) -> String {
        if given { return "PlayApart may press the AirPlay buttons in Control Center, and OK on macOS's messages about your two devices. It moves a window to the TV when you choose that, and keeps it in front there." }
        guard asked else { return "macOS lets an app connect AirPlay devices only by pressing Control Center's buttons, and only when you allow it." }
        switch route {
        case .question: return "Switch on PlayApart in the list macOS shows. Then come back here: this line changes by itself."
        case .settingsPage: return permissionSteps
        }
    }
    private static let permissionSteps = """
        In the page that opened, \(PermissionWords.page):
        1. Click + and choose PlayApart. If it isn't shown, click \(permissionButton) here to copy where it is. Then press Command-Shift-G in the list, paste with Command-V and press Return.
        2. Choose “\(PermissionWords.wholeMac)”.
        3. Confirm each warning, then click “\(PermissionWords.confirm)”.
        4. Come back here: this line changes by itself.
        macOS warns you because this lets an app control the whole Mac. PlayApart uses it only for the AirPlay buttons in Control Center, for OK on macOS's messages about your two devices, and to move a window to the TV when you choose that and keep it in front there.
        """
    public static func helper(allowed: Bool, asked: Bool) -> String {
        if allowed { return "A small helper restarts AirPlay for PlayApart. It can do nothing else." }
        if asked { return "In the page that opened, \(PermissionWords.loginItems), switch on PlayApart under \(PermissionWords.backgroundApps). macOS asks for your password once." }
        return "Without it, macOS asks for your password each time AirPlay has to be restarted."
    }
    /// Under the two device choices.
    public static func advice(speaker: String?, screen: String?) -> String {
        if Choice(chosenSpeaker: speaker, chosenScreen: screen) != nil { return "Saved. Click the icon in the menu bar to connect." }
        if let speaker, !speaker.isEmpty, speaker == screen { return "Choose two different devices." }
        return "Any AirPlay TV and AirPlay speaker on your network. Not in the list? Check that it is on, and that PlayApart is allowed under System Settings › Privacy & Security › Local Network."
    }
    public static func note(_ result: ResetResult) -> String {
        switch result {
        case .restarted: return "AirPlay restarted. Wait a few seconds, then click the icon in the menu bar to connect again."
        case .cancelled: return "Nothing was restarted."
        case .failed: return "AirPlay couldn't be restarted. Restart the Mac instead."
        }
    }
}

/// How AirPlay devices announce themselves. Also in Info.plist's NSBonjourServices (build.sh).
public enum AirPlayService: String, CaseIterable {
    case airplay = "_airplay._tcp"
    case sound = "_raop._tcp"        // the only one of speakers from before AirPlay 2; its names are "<id>@<name>"
    private static let idEnd: Character = "@"

    public func deviceName(announced: String) -> String {
        guard self == .sound, let end = announced.firstIndex(of: Self.idEnd) else { return announced }
        return String(announced[announced.index(after: end)...])
    }
}

/// The devices to offer: those on the network now and the one already chosen, by name, without this Mac itself.
public func offered(nearby: Set<String>, chosen: String?, thisMac: String?) -> [String] {
    var names = nearby
    if let chosen, !chosen.isEmpty, chosen != Choice.noScreen { names.insert(chosen) }
    if let thisMac { names.remove(thisMac) }
    return names.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
}
