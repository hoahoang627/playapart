// macOS leaves a "Could not connect to …" message for each try that failed. SoundSplit says so itself: it presses their OK.
import AppKit
import ApplicationServices
import SoundSplitCore

enum AirPlayMessages {
    private static let sender = "com.apple.AirPlayUIAgent"
    private static let most = 20            // messages at a time
    private static let pause: UInt32 = 500_000   // µs until the next one shows
    private static let answerSeconds: Float = 1

    static func close(about choice: Choice) {
        guard Permission.isGiven, let app = NSRunningApplication.runningApplications(withBundleIdentifier: sender).first else { return }
        let root = AXUIElementCreateApplication(app.processIdentifier); AXUIElementSetMessagingTimeout(root, answerSeconds)
        for _ in 0..<most {
            guard let button = ControlCenter.children(root).lazy.compactMap({ okButton(in: $0, choice) }).first else { return }
            ControlCenter.press(button); usleep(pause)
        }
    }
    private static func okButton(in window: AXUIElement, _ choice: Choice) -> AXUIElement? {
        var texts: [String] = [], buttons: [AXUIElement] = [], fields = 0
        ControlCenter.walk(window) { element in
            switch ControlCenter.text(element, kAXRoleAttribute) {
            case kAXStaticTextRole: texts.append(ControlCenter.text(element, kAXValueAttribute))
            case kAXButtonRole: buttons.append(element)
            case kAXTextFieldRole, kAXComboBoxRole: fields += 1
            default: break
            }
            return true
        }
        return isOnlyANotice(texts: texts, buttons: buttons.count, fields: fields, about: [choice.speaker, choice.screen]) ? buttons.first : nil
    }
}
