import XCTest
@testable import SoundSplitCore

private let choice = Choice(speaker: "Living Phone", screen: "Big Screen")
private let speakers = Output(id: 1, name: "Built-in", uid: "BuiltInSpeakerDevice")
private let phone = Output(id: 2, name: choice.speaker, uid: "aa:bb-123-airplay")
private let phoneLater = Output(id: 9, name: choice.speaker, uid: "aa:bb-987-airplay")
private let phoneAsScreen = Output(id: 3, name: choice.speaker, uid: "aa:bb-123-screen")
private let tv = Output(id: 4, name: choice.screen, uid: "cc:dd-456-screen")
private let tvAsSpeaker = Output(id: 5, name: choice.screen, uid: "cc:dd-456-airplay")
private let phoneSwitch = Control(title: choice.speaker, identifier: "sound-device-" + choice.speaker, isSwitch: true, isOn: false)
private let otherSwitch = Control(title: "Kitchen", identifier: "sound-device-Kitchen", isSwitch: true, isOn: false)
private let tvSwitch = Control(title: choice.screen, identifier: "screen-mirroring-device-AirPlay:CC:DD", isSwitch: true, isOn: false)
private let stopButton = Control(title: "Stop Mirroring", identifier: "screen-mirroring-device-AirPlay:CC:DD", isSwitch: false, isOn: false)
private let airplayButton = Control(title: "Airplay Audio", identifier: "controlcenter-airplay", isSwitch: true, isOn: true)
private let volumeSlider = Control(title: "sound volume", identifier: "controlcenter-volume-slider", isSwitch: false, isOn: false)
private let mirroringButton = Control(title: "Screen Mirroring", identifier: "controlcenter-screen-mirroring", isSwitch: true, isOn: true)
private let mirroringList = Control(title: "", identifier: "screen-mirroring-device-list", isSwitch: false, isOn: false)
private let darkWarning = "dark"
private let soundPage = Page.sound(device: choice.speaker), mirroringPage = Page.screenMirroring(device: choice.screen)

private func situation(_ outputs: [Output], current: Output? = nil) -> Situation {
    Situation(outputs: outputs, currentID: current?.id, choice: choice)
}

final class SituationTests: XCTestCase {
    func testPlaces() {
        XCTAssertEqual(situation([speakers, phone, tv], current: phone).place, .speaker)
        XCTAssertEqual(situation([speakers, phone, tv], current: tv).place, .screen)
        XCTAssertEqual(situation([speakers, phone, tv], current: speakers).place, .elsewhere)
        XCTAssertEqual(situation([]).place, .elsewhere)
    }
    func testANewConnectionsUidIsStillThePhone() { XCTAssertEqual(situation([phoneLater]).speaker, phoneLater) }
    func testThePhoneAsAScreenIsNotTheSoundReceiver() { XCTAssertNil(situation([phoneAsScreen]).speaker) }
    func testTheTVForSoundOnlyIsNotAConnectedPicture() { XCTAssertNil(situation([tvAsSpeaker]).screen) }
}

final class StepsTests: XCTestCase {
    func testBothConnectedOnlyMovesTheSound() {
        XCTAssertEqual(steps(to: .soundOnSpeaker, from: situation([speakers, phone, tv])), [.moveSoundToSpeaker])
        XCTAssertEqual(steps(to: .soundOnScreen, from: situation([speakers, phone, tv])), [.moveSoundToScreen])
    }
    func testTheReceiverIsChosenBeforeTheTVAndTheSoundMovesLast() {
        let all: [Step] = [.chooseSpeaker, .connectScreen, .moveSoundToSpeaker]
        XCTAssertEqual(steps(to: .soundOnSpeaker, from: situation([speakers, tv])), all)
        XCTAssertEqual(steps(to: .soundOnSpeaker, from: situation([speakers])), all)
    }
    func testAMissingTVIsConnected() {
        XCTAssertEqual(steps(to: .soundOnSpeaker, from: situation([speakers, phone])), [.connectScreen, .moveSoundToSpeaker])
        XCTAssertEqual(steps(to: .soundOnScreen, from: situation([speakers, phone])), [.connectScreen, .moveSoundToScreen])
    }
    func testOnlyMovingTheSoundNeedsNoPermission() {
        XCTAssertTrue([Step.chooseSpeaker, .connectScreen].allSatisfy(\.needsControlCenter))
        XCTAssertFalse([Step.moveSoundToSpeaker, .moveSoundToScreen].contains(where: \.needsControlCenter))
    }
}

final class ControlCenterTests: XCTestCase {
    func testClosedIsOpened() { XCTAssertEqual(nextMove(to: soundPage, seeing: [], looksOnPage: 0), .openOrClose) }
    func testFirstPageLeadsToTheDetails() {
        XCTAssertEqual(nextMove(to: soundPage, seeing: [airplayButton, mirroringButton], looksOnPage: 0), .openPage)
        XCTAssertEqual(nextMove(to: soundPage, seeing: [volumeSlider], looksOnPage: 0), .openPage)
        XCTAssertEqual(nextMove(to: mirroringPage, seeing: [airplayButton, mirroringButton], looksOnPage: 0), .openPage)
    }
    func testTheOpenPageWithTheDeviceIsReady() {
        // The sound page still shows the volume slider, which also opens it: the page itself must win.
        XCTAssertEqual(nextMove(to: soundPage, seeing: [volumeSlider, otherSwitch, phoneSwitch], looksOnPage: 0), .ready)
        XCTAssertEqual(nextMove(to: mirroringPage, seeing: [tvSwitch, stopButton], looksOnPage: 0), .ready)
    }
    func testAListThatIsFillingIsWaitedForThenGivenUp() {
        XCTAssertEqual(nextMove(to: soundPage, seeing: [volumeSlider, otherSwitch], looksOnPage: 0), .wait)
        XCTAssertEqual(nextMove(to: soundPage, seeing: [volumeSlider, otherSwitch], looksOnPage: mostLooksOnPage), .giveUp)
    }
    func testAMirroringListStillEmptyIsWaitedFor() {
        XCTAssertEqual(nextMove(to: mirroringPage, seeing: [mirroringList], looksOnPage: 0), .wait)
    }
    func testAListWithADevicesIdentifierIsNotItsSwitch() {
        XCTAssertFalse(soundPage.isTarget(Control(title: phoneSwitch.title, identifier: phoneSwitch.identifier, isSwitch: false, isOn: false)))
        XCTAssertFalse(mirroringPage.isTarget(Control(title: tvSwitch.title, identifier: tvSwitch.identifier, isSwitch: false, isOn: false)))
    }
    func testTheOtherPageIsClosed() { XCTAssertEqual(nextMove(to: mirroringPage, seeing: [volumeSlider, phoneSwitch], looksOnPage: 0), .openOrClose) }
    func testStopMirroringIsNeverTheTarget() { XCTAssertFalse(mirroringPage.isTarget(stopButton)) }
}

final class TextsTests: XCTestCase {
    func testTheWarningShowsOnlyWhenTheTVWillGoDark() {
        XCTAssertTrue(Texts.soundOnSpeaker(situation([speakers, tv])).contains(darkWarning))
        XCTAssertFalse(Texts.soundOnSpeaker(situation([speakers, phone, tv])).contains(darkWarning))
        XCTAssertFalse(Texts.soundOnSpeaker(situation([speakers])).contains(darkWarning))
    }
    func testStateNamesTheOutput() {
        XCTAssertTrue(Texts.state(situation([speakers], current: speakers)).contains(speakers.name))
        XCTAssertTrue(Texts.state(situation([phone, tv], current: phone)).contains(phone.name))
    }
    func testEveryProblemHasAMessage() {
        XCTAssertNil(Texts.message(.done))
        for problem in [Outcome.needsPermission, .notFound(choice.screen), .notConnected(choice.screen), .stuck, .lost] { XCTAssertNotNil(Texts.message(problem)) }
    }
}

final class ChoiceTests: XCTestCase {
    func testBothDevicesAreNeededAndMustDiffer() {
        XCTAssertEqual(Choice(speaker: Optional(choice.speaker), screen: Optional(choice.screen)), choice)
        XCTAssertNil(Choice(speaker: choice.speaker, screen: nil))
        XCTAssertNil(Choice(speaker: nil, screen: choice.screen))
        XCTAssertNil(Choice(speaker: Optional(""), screen: Optional(choice.screen)))
        XCTAssertNil(Choice(speaker: Optional(choice.screen), screen: Optional(choice.screen)))
    }
    func testOfferedDevices() {
        let mac = "This Mac"
        XCTAssertEqual(offered(nearby: [choice.speaker, choice.screen, mac], chosen: nil, thisMac: mac), [choice.screen, choice.speaker])
        XCTAssertEqual(offered(nearby: [], chosen: choice.speaker, thisMac: mac), [choice.speaker], "the chosen device stays while it is off")
        XCTAssertEqual(offered(nearby: [], chosen: nil, thisMac: nil), [])
    }
}

final class ApproachTests: XCTestCase {
    func testASwitchThatIsOnIsNeverPressed() {
        for isConnected in [true, false] { XCTAssertNotEqual(approach(isConnected: isConnected, switchIsOn: true), .press) }
    }
    func testOnlyAMissingDeviceIsPressed() {
        XCTAssertEqual(approach(isConnected: false, switchIsOn: false), .press)
        XCTAssertEqual(approach(isConnected: true, switchIsOn: false), .nothingToDo)
    }
    func testOnButMissingAfterTheWaitIsStuck() {
        XCTAssertEqual(failure(after: .onlyWait, device: choice.speaker), .stuck)
        XCTAssertEqual(failure(after: .press, device: choice.speaker), .notConnected(choice.speaker))
    }
}

final class RecoveryTests: XCTestCase {
    func testAScreenThatWentDarkIsPutBack() {
        XCTAssertEqual(recovery(from: .chooseSpeaker, now: situation([speakers]), screenWasOn: true), [.connectScreen])
        XCTAssertEqual(recovery(from: .chooseSpeaker, now: situation([speakers, tv]), screenWasOn: true), [])
        XCTAssertEqual(recovery(from: .chooseSpeaker, now: situation([speakers]), screenWasOn: false), [])
    }
    func testAStuckSpeakerGivesTheSoundBackToTheScreen() {
        XCTAssertEqual(recovery(from: .moveSoundToSpeaker, now: situation([phone, tv]), screenWasOn: true), [.moveSoundToScreen])
        XCTAssertEqual(recovery(from: .moveSoundToSpeaker, now: situation([phone]), screenWasOn: true), [])
    }
    func testAFailedScreenIsNotTriedForEver() { XCTAssertEqual(recovery(from: .connectScreen, now: situation([phone]), screenWasOn: true), []) }
}

final class AirPlayServiceTests: XCTestCase {
    func testAnOlderSpeakersNameLosesItsId() { XCTAssertEqual(AirPlayService.sound.deviceName(announced: "0123456789AB@" + choice.speaker), choice.speaker) }
    func testAnAtSignInTheNameStays() {
        let name = "Radio @ home"
        XCTAssertEqual(AirPlayService.sound.deviceName(announced: "0123456789AB@" + name), name)
        XCTAssertEqual(AirPlayService.airplay.deviceName(announced: name), name)
    }
}

final class SettingsTextsTests: XCTestCase {
    func testTheAdviceFollowsTheChoice() {
        let saved = Texts.advice(speaker: choice.speaker, screen: choice.screen), same = Texts.advice(speaker: choice.screen, screen: choice.screen)
        let missing = Texts.advice(speaker: "", screen: choice.screen)
        XCTAssertEqual(Set([saved, same, missing]).count, 3)
        XCTAssertEqual(Texts.advice(speaker: "", screen: ""), missing, "nothing chosen twice isn't one device chosen twice")
        XCTAssertEqual(Texts.advice(speaker: choice.speaker, screen: ""), missing)
    }
    func testWhatTheRestartCommandAnswered() {
        let failed: Int32 = 1
        XCTAssertEqual(resetResult(status: 0, said: ""), .restarted)
        XCTAssertEqual(resetResult(status: failed, said: "execution error: No matching processes were found (1)"), .restarted)
        XCTAssertEqual(resetResult(status: failed, said: "execution error: User canceled. (-128)"), .cancelled)
        XCTAssertEqual(resetResult(status: failed, said: "execution error: something else (1)"), .failed)
    }
    func testEveryRestartResultHasItsNote() {
        XCTAssertEqual(Set([ResetResult.restarted, .cancelled, .failed].map(Texts.note)).count, 3)
    }
}

/// The menu did nothing on macOS 27.3 (2026-12-27): SoundSplit waited for a question macOS no longer shows, and named a page that isn't there.
final class PermissionTests: XCTestCase {
    private let oldPage = "Accessibility", guidePath = "../../docs/guide.md"
    private let macOSWords = "/System/Library/ExtensionKit/Extensions/SecurityPrivacyExtension.appex/Contents/Resources/Localizable.loctable"
    private let loginItemsWords = "/System/Library/ExtensionKit/Extensions/LoginItems.appex/Contents/Resources/Localizable.loctable"
    private let pageSince = "ACCESSIBILITY_ADD_BYPASS"   // a name only macOS 27.3 and later have
    private let words = ["ACCESSIBILITY": PermissionWords.page, "ACCESSIBILITY_ADD_BYPASS": PermissionWords.wholeMac, "ACCESSIBILITY_BYPASS_ALLOW": PermissionWords.confirm]

    func testWithoutAQuestionTheSettingsPageIsOpened() {
        XCTAssertEqual(permissionRoute(knowsSingleApps: true), .settingsPage)
        XCTAssertEqual(permissionRoute(knowsSingleApps: false), .question)
    }
    func testAMenuChoiceWithoutPermissionLeadsToAsking() {
        XCTAssertEqual(reaction(to: .needsPermission), .askForPermission)
        XCTAssertEqual(reaction(to: .done), .nothing)
        for problem in [Outcome.notFound(choice.screen), .notConnected(choice.screen), .stuck, .lost] { XCTAssertEqual(reaction(to: problem), .showMessage) }
    }
    func testAMenuChoiceLeavesTheClipboardAlone() {
        var chosen = PermissionProgress(), pressed = PermissionProgress()
        XCTAssertEqual(chosen.next(route: .settingsPage, pressed: false), [.request, .openPage])
        XCTAssertEqual(pressed.next(route: .settingsPage, pressed: true), [.request, .copyPlace, .openPage])
    }
    func testTheQuestionComesOnceThenThePage() {
        var progress = PermissionProgress()
        XCTAssertFalse(progress.asked)
        XCTAssertEqual(progress.next(route: .question, pressed: true), [.request])
        XCTAssertTrue(progress.asked)
        XCTAssertEqual(progress.next(route: .question, pressed: false), [.openPage])
    }
    func testTheStepsNameEveryButton() {
        let steps = Texts.permission(given: false, asked: true, route: .settingsPage)
        for name in words.values { XCTAssertTrue(steps.contains(name), name) }
        XCTAssertFalse(steps.contains(oldPage))
        XCTAssertFalse(Texts.message(.needsPermission)!.contains(oldPage))
    }
    func testTheGuideNamesEveryButton() throws {
        let guide = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent(guidePath), encoding: .utf8)
        for name in words.values { XCTAssertTrue(guide.contains("**\(name)**"), name) }
    }
    /// The first steps we wrote named buttons macOS doesn't have (2026-12-27).
    func testTheNamesAreMacOSsOwn() throws {
        guard let data = FileManager.default.contents(atPath: macOSWords),
              let all = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let english = all["en"] as? [String: Any], english[pageSince] != nil else { throw XCTSkip("this macOS doesn't have the page") }
        for (key, name) in words { XCTAssertEqual(english[key] as? String, name) }
    }
    func testTheHelpersPageAndListAreMacOSsOwn() throws {
        let steps = Texts.helper(allowed: false, asked: true), guide = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent(guidePath), encoding: .utf8)
        for name in [PermissionWords.loginItems, PermissionWords.backgroundApps] { XCTAssertTrue(steps.contains(name), name); XCTAssertTrue(guide.contains("**\(name)**"), name) }
        guard let data = FileManager.default.contents(atPath: loginItemsWords), let all = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let english = all["en"] as? [String: Any], english[PermissionWords.backgroundApps] != nil else { throw XCTSkip("this macOS names them differently") }
        for name in [PermissionWords.loginItems, PermissionWords.backgroundApps] { XCTAssertEqual(english[name] as? String, name) }
    }
    func testTheLineSaysWhereYouAre() {
        for route in [PermissionRoute.question, .settingsPage] {
            let given = Texts.permission(given: true, asked: true, route: route)
            XCTAssertEqual(given, Texts.permission(given: true, asked: false, route: route))
            XCTAssertEqual(Set([given, Texts.permission(given: false, asked: true, route: route), Texts.permission(given: false, asked: false, route: route)]).count, 3)
        }
    }
}
