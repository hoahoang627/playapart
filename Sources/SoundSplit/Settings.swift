// The two chosen devices, kept in the app's preferences.
import Foundation
import SoundSplitCore

enum Settings {
    private static let speakerKey = "speaker", screenKey = "screen", keepsKey = "keepsConnected"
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
    private static func chosen(_ key: String) -> String? { UserDefaults.standard.string(forKey: key).flatMap { $0.isEmpty ? nil : $0 } }
    static var choice: Choice? { Choice(chosenSpeaker: speaker, chosenScreen: screen) }
}
