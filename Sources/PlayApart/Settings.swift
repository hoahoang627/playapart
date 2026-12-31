// The two chosen devices, kept in the app's preferences.
import Foundation
import PlayApartCore

enum Settings {
    private static let speakerKey = "speaker", screenKey = "screen", keepsKey = "keepsConnected", habitKey = "soundHabit", delaysKey = "soundDelays", heardKey = "delayedSoundHeard"
    static var speaker: String? {
        get { chosen(speakerKey) }
        set { UserDefaults.standard.set(newValue, forKey: speakerKey) }
    }
    /// Choice.noScreen: the person wants only sound; nil: not chosen yet.
    static var screen: String? {
        get { chosen(screenKey) }
        set { UserDefaults.standard.set(newValue, forKey: screenKey) }
    }
    /// On until the person switches it off.
    static var keepsConnected: Bool {
        get { UserDefaults.standard.object(forKey: keepsKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: keepsKey) }
    }
    /// What the person last chose for the sound; until then the speaker, which is what the app is for.
    static var habit: SoundHabit {
        get { chosen(habitKey).flatMap(SoundHabit.init) ?? .speaker }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: habitKey) }
    }
    /// Seconds for each output, by its uid. 0 isn't kept.
    static func delay(for output: Output?) -> Double { output.flatMap { (UserDefaults.standard.dictionary(forKey: delaysKey) ?? [:])[$0.uid] as? Double } ?? 0 }
    /// Sound has arrived to be held back, so macOS allows it.
    static var wasHeard: Bool { get { UserDefaults.standard.bool(forKey: heardKey) } set { UserDefaults.standard.set(newValue, forKey: heardKey) } }
    static func setDelay(_ seconds: Double, for output: Output) {
        var all = UserDefaults.standard.dictionary(forKey: delaysKey) ?? [:]
        all[output.uid] = seconds > 0 ? min(seconds, DelayLimit.mostSeconds) : nil
        UserDefaults.standard.set(all, forKey: delaysKey)
    }
    private static func chosen(_ key: String) -> String? { UserDefaults.standard.string(forKey: key).flatMap { $0.isEmpty ? nil : $0 } }
    static var choice: Choice? { Choice(chosenSpeaker: speaker, chosenScreen: screen) }
}
