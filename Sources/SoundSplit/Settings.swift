// The two chosen devices, kept in the app's preferences.
import Foundation
import SoundSplitCore

enum Settings {
    private static let speakerKey = "speaker", screenKey = "screen", keepsKey = "keepsConnected", habitKey = "soundHabit"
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
    private static func chosen(_ key: String) -> String? { UserDefaults.standard.string(forKey: key).flatMap { $0.isEmpty ? nil : $0 } }
    static var choice: Choice? { Choice(chosenSpeaker: speaker, chosenScreen: screen) }
}
