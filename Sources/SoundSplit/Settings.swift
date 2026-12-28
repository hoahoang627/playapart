// The two chosen devices, kept in the app's preferences.
import Foundation
import SoundSplitCore

enum Settings {
    private static let speakerKey = "speaker", screenKey = "screen", keepsKey = "keepsConnected"
    static var speaker: String? {
        get { UserDefaults.standard.string(forKey: speakerKey) }
        set { UserDefaults.standard.set(newValue, forKey: speakerKey) }
    }
    static var screen: String? {
        get { UserDefaults.standard.string(forKey: screenKey) }
        set { UserDefaults.standard.set(newValue, forKey: screenKey) }
    }
    /// On until the person switches it off.
    static var keepsConnected: Bool {
        get { UserDefaults.standard.object(forKey: keepsKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: keepsKey) }
    }
    static var choice: Choice? { Choice(speaker: speaker, screen: screen) }
}
