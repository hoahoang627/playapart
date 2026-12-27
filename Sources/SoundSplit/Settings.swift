// The two chosen devices, kept in the app's preferences.
import Foundation
import SoundSplitCore

enum Settings {
    private static let speakerKey = "speaker", screenKey = "screen"
    static var speaker: String? {
        get { UserDefaults.standard.string(forKey: speakerKey) }
        set { UserDefaults.standard.set(newValue, forKey: speakerKey) }
    }
    static var screen: String? {
        get { UserDefaults.standard.string(forKey: screenKey) }
        set { UserDefaults.standard.set(newValue, forKey: screenKey) }
    }
    static var choice: Choice? { Choice(speaker: speaker, screen: screen) }
}
