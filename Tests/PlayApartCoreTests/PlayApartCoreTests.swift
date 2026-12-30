import XCTest
@testable import PlayApartCore

private let screenName = "Big Screen"
private let choice = Choice(speaker: "Living Phone", screen: screenName), speakerOnly = Choice(speaker: choice.speaker, screen: nil)
private let speakers = Output(id: 1, name: "Built-in", uid: "BuiltInSpeakerDevice")
private let phone = Output(id: 2, name: choice.speaker, uid: "aa:bb-123-airplay")
private let phoneLater = Output(id: 9, name: choice.speaker, uid: "aa:bb-987-airplay")
private let phoneAsScreen = Output(id: 3, name: choice.speaker, uid: "aa:bb-123-screen")
private let tv = Output(id: 4, name: screenName, uid: "cc:dd-456-screen")
private let headphones = Output(id: 6, name: "Headphones", uid: "USB-1"), appOnly = Output(id: 7, name: "Meeting", uid: "Meeting", canBeChosen: false)
private let kitchen = Output(id: 8, name: "Kitchen", uid: "ee:ff-789-airplay")
private let tvAsSpeaker = Output(id: 5, name: screenName, uid: "cc:dd-456-airplay")
private let phoneSwitch = Control(title: choice.speaker, identifier: "sound-device-" + choice.speaker, isSwitch: true, isOn: false)
private let otherSwitch = Control(title: "Kitchen", identifier: "sound-device-Kitchen", isSwitch: true, isOn: false)
private let tvSwitch = Control(title: screenName, identifier: "screen-mirroring-device-AirPlay:CC:DD", isSwitch: true, isOn: false)
private let stopButton = Control(title: "Stop Mirroring", identifier: "screen-mirroring-device-AirPlay:CC:DD", isSwitch: false, isOn: false)
private let airplayButton = Control(title: "Airplay Audio", identifier: "controlcenter-airplay", isSwitch: true, isOn: true)
private let volumeSlider = Control(title: "sound volume", identifier: "controlcenter-volume-slider", isSwitch: false, isOn: false)
private let mirroringButton = Control(title: "Screen Mirroring", identifier: "controlcenter-screen-mirroring", isSwitch: true, isOn: true)
private let mirroringList = Control(title: "", identifier: "screen-mirroring-device-list", isSwitch: false, isOn: false)
private let darkWarning = "dark"
private let soundPage = Page.sound(device: choice.speaker), mirroringPage = Page.screenMirroring(device: screenName)

private func situation(_ outputs: [Output], current: Output? = nil, choice: Choice = choice) -> Situation {
    Situation(outputs: outputs, currentID: current?.id, choice: choice)
}

/// The goals that most tests need, by the menu's words.
extension Goal {
    static let soundOnSpeaker = Goal(.same, .speaker, chosen: .sound), soundOnScreen = Goal(.same, .screen, chosen: .sound)
    static let soundOnly = Goal(.nothing, .speaker, chosen: .picture)
    static func show(_ picture: Showing, _ sound: Sound? = .speaker) -> Goal { Goal(picture, sound, chosen: .picture) }
    static func soundOnlyOn(uid: String, name: String) -> Goal { Goal(.nothing, .output(uid: uid, name: name), chosen: .picture) }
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
        let all: [Step] = [.chooseSpeaker, .connectScreen, .chooseContent(.same), .moveSoundToSpeaker]
        XCTAssertEqual(steps(to: .soundOnSpeaker, from: situation([speakers, tv])), all)
        XCTAssertEqual(steps(to: .soundOnSpeaker, from: situation([speakers])), all)
    }
    func testAMissingTVIsConnected() {
        XCTAssertEqual(steps(to: .soundOnSpeaker, from: situation([speakers, phone])), [.connectScreen, .chooseContent(.same), .moveSoundToSpeaker])
        XCTAssertEqual(steps(to: .soundOnScreen, from: situation([speakers, phone])), [.connectScreen, .chooseContent(.same), .moveSoundToScreen])
    }
    func testOnlyMovingTheSoundNeedsNoPermission() {
        XCTAssertTrue([Step.chooseSpeaker, .connectScreen].allSatisfy(\.needsControlCenter))
        XCTAssertFalse([Step.moveSoundToSpeaker, .moveSoundToScreen].contains(where: \.needsControlCenter))
    }
}

/// Sound alone: on the speaker or another output of the Mac, with no picture on the TV.
final class SoundOnlyTests: XCTestCase {
    private let onHeadphones = Goal.soundOnlyOn(uid: headphones.uid, name: headphones.name)
    private let toHeadphones = Step.moveSoundTo(uid: headphones.uid, name: headphones.name)

    func testWithoutAPictureOnlyTheSoundIsConnected() {
        XCTAssertEqual(steps(to: .soundOnly, from: situation([speakers])), [.chooseSpeaker, .moveSoundToSpeaker])
        XCTAssertEqual(steps(to: .soundOnly, from: situation([speakers, phone])), [.moveSoundToSpeaker])
        XCTAssertEqual(steps(to: onHeadphones, from: situation([speakers, headphones])), [toHeadphones])
    }
    func testAPictureIsStoppedAfterTheSoundHasLeftIt() {
        XCTAssertEqual(steps(to: .soundOnly, from: situation([speakers, phone, tv])), [.moveSoundToSpeaker, .disconnectScreen, .moveSoundToSpeaker])
        XCTAssertEqual(steps(to: .soundOnly, from: situation([speakers, tv])), [.chooseSpeaker, .moveSoundToSpeaker, .disconnectScreen, .moveSoundToSpeaker])
    }
    /// Moved to the Mac's own speakers first, the TV's output stayed in the list without a picture (macOS 27.3.1, 2026-12-30).
    func testThePictureStopsBeforeTheSoundLeavesAirPlay() {
        let connected = [speakers, headphones, phone, tv]
        XCTAssertEqual(steps(to: onHeadphones, from: situation(connected, current: tv)), [.disconnectScreen, toHeadphones])
        XCTAssertEqual(steps(to: onHeadphones, from: situation(connected, current: phone)), [.disconnectScreen, toHeadphones])
    }
    func testHeadphonesNeverGoToTheTV() {   // aloud, while the person only wants the picture off
        for current in [speakers, headphones] { XCTAssertEqual(steps(to: onHeadphones, from: situation([speakers, headphones, tv], current: current)), [.disconnectScreen, toHeadphones]) }
    }
    func testAnEmptyConnectionIsLookedAtAgain() {   // a new picture may use it
        let now = Situation(outputs: [speakers, headphones, phone, tv], currentID: phone.id, choice: choice, emptyScreen: tv.id)
        XCTAssertTrue(steps(to: .soundOnly, from: now).contains(.disconnectScreen)); XCTAssertTrue(steps(to: onHeadphones, from: now).contains(.disconnectScreen))
        let sound = goal(sound: .output(uid: headphones.uid, name: headphones.name), now, shows: .same)
        XCTAssertEqual(steps(to: sound, from: now), [toHeadphones], "a click on a sound doesn't touch the picture")
        XCTAssertFalse(Situation(outputs: [speakers], currentID: nil, choice: choice, emptyScreen: tv.id).hasEmptyScreen)
    }
    func testADeviceConnectedInTwoWaysHasTwoNames() {
        let cable = Output(id: 10, name: choice.speaker, uid: "USB-2"), now = situation([phone, cable]), titles = soundLines(now, shows: .same).map(\.title)
        XCTAssertEqual(titles.count, 2); XCTAssertEqual(Set(titles).count, 2)
        XCTAssertEqual(goal([Target.sound, titles[1]], now, shows: .same, habit: .speaker)?.sound, .output(uid: cable.uid, name: cable.name))
        XCTAssertEqual(goal([Target.sound, choice.speaker], now, shows: .same, habit: .speaker)?.sound, .speaker, "the plain name is the AirPlay speaker")
    }
    func testNoStepEverConnectsATV() {
        for goal in [Goal.soundOnly, onHeadphones] {
            for outputs in [[speakers], [speakers, phone], [speakers, tv], [speakers, phone, tv]] { XCTAssertFalse(steps(to: goal, from: situation(outputs)).contains(.connectScreen)) }
        }
    }
    func testOnlyStoppingThePictureNeedsPermission() {
        XCTAssertTrue(Step.disconnectScreen.needsControlCenter)
        XCTAssertFalse(toHeadphones.needsControlCenter)
    }
    func testTheOtherOutputs() {   // no TV, no output that macOS keeps off its own list, the speaker only once
        XCTAssertEqual(situation([speakers, phone, tv, tvAsSpeaker, headphones, appOnly, kitchen]).others, [speakers, headphones, kitchen])
    }
    func testTheRepairSaysWhatStops() { XCTAssertNotEqual(Texts.repairExplained(hasPicture: true), Texts.repairExplained(hasPicture: false)) }
}

/// One app on the TV instead of everything on the Mac's screen.
final class OneAppTests: XCTestCase {
    private func table(_ file: String) throws -> [String: Any] {
        guard let table = NSDictionary(contentsOfFile: ContentWords.folder + file) as? [String: Any] else { throw XCTSkip("this macOS has no \(file)") }
        return table
    }
    func testAConnectedTVOnlyGetsTheChoice() { XCTAssertEqual(steps(to: .show(.oneApp), from: situation([speakers, phone, tv], current: phone)), [.chooseContent(.oneApp)]) }
    func testAMissingTVIsConnectedAndTheSoundGoesBack() {
        XCTAssertEqual(steps(to: .show(.oneApp), from: situation([speakers, phone], current: phone)), [.connectScreen, .chooseContent(.oneApp), .moveSoundToSpeaker])
    }
    func testAnotherSpeakerNeverShowsTheWholeScreenUnasked() {   // it isn't connected: choosing it drops the TV
        let now = situation([speakers, tv], current: tv)
        for picture in [Showing.oneApp, .secondScreen] {
            let goal = goal(sound: .speaker, now, shows: picture)
            XCTAssertEqual(steps(to: goal, from: now), [.chooseSpeaker, .connectScreen, .chooseContent(picture), .moveSoundToSpeaker] + (picture == .secondScreen ? [.moveWindow] : []), "and the film goes back there")
            let anew = situation([phone, Output(id: 11, name: screenName, uid: "cc:dd-999-screen")])
            XCTAssertEqual(recovery(from: .chooseContent(picture), to: goal, now: anew, before: now), [.disconnectScreen], "nothing was chosen: nothing is shown")
            XCTAssertEqual(recovery(from: .chooseContent(picture), to: goal, now: now, before: now), [])
        }
        XCTAssertEqual(steps(to: goal(sound: .speaker, now, shows: .same), from: now), [.chooseSpeaker, .connectScreen, .chooseContent(.same), .moveSoundToSpeaker])
    }
    func testASecondScreenGetsTheFrontWindowLast() {
        XCTAssertEqual(steps(to: .show(.secondScreen), from: situation([speakers, phone, tv], current: phone)), [.chooseContent(.secondScreen), .moveWindow])
        XCTAssertEqual(steps(to: .show(.secondScreen), from: situation([speakers, phone], current: phone)), [.connectScreen, .chooseContent(.secondScreen), .moveSoundToSpeaker, .moveWindow])
    }
    func testBackToTheWholeScreen() {
        XCTAssertEqual(steps(to: .show(.same), from: situation([speakers, phone, tv], current: phone)), [.chooseContent(.same)])
        XCTAssertEqual(steps(to: .show(.same), from: situation([speakers, phone], current: phone)), [.connectScreen, .chooseContent(.same), .moveSoundToSpeaker], "macOS may remember it as a second screen")
    }
    func testWhatNeedsControlCenter() {
        XCTAssertTrue([Step.chooseContent(.oneApp), .chooseContent(.secondScreen), .chooseContent(.same)].allSatisfy(\.needsControlCenter)); XCTAssertFalse(Step.moveWindow.needsControlCenter)
    }
    func testAnEmptyConnectionIsNoPicture() {   // left behind when the picture stopped
        let now = Situation(outputs: [speakers, phone, tv], currentID: phone.id, choice: choice, emptyScreen: tv.id)
        XCTAssertNil(now.screen)
        XCTAssertEqual(steps(to: .soundOnSpeaker, from: now), [.connectScreen, .chooseContent(.same), .moveSoundToSpeaker])
    }
    func testWordsOfAllLanguages() {
        let table: [String: Any] = ["en": ["Go": "Go", "Stay": "Stay"], "sv": ["Go": "Gå"], "note": "not a language"]
        XCTAssertEqual(ContentWords.all(["Go"], in: table), ["Go", "Gå"]); XCTAssertEqual(ContentWords.all(["Missing"], in: table), [])
        XCTAssertEqual(ContentWords.all(["Go"], in: ["en": ["Go": "Go"], "xx": ["Go": ""]]), ["Go"], "an empty one would fit every button without a text")
    }
    /// The button beside "Disconnect": taken for the other one it would stop the picture.
    func testTheButtonsAreMacOSsOwnAndNotDisconnect() throws {
        let page = try table(ContentWords.page), question = try table(ContentWords.question)
        guard !ContentWords.all([ContentWords.presses(for: .oneApp)!.choice], in: question).isEmpty else { throw XCTSkip("this macOS doesn't offer it") }
        let open = ContentWords.all(ContentWords.open, in: page), stop = ContentWords.all(["Disconnect", "Stop Mirroring"], in: page)
        XCTAssertGreaterThan(open.count, 10); XCTAssertGreaterThan(stop.count, 10)
        XCTAssertTrue(open.isDisjoint(with: stop), "\(open.intersection(stop))")
        let wholeScreen = ContentWords.all(["Entire Screen", "Start Mirroring", "Cancel"], in: question)
        let oneApp = ContentWords.presses(for: .oneApp)!, second = ContentWords.presses(for: .secondScreen)!, same = ContentWords.presses(for: .same)!
        for word in [same.choice, same.confirm] { XCTAssertGreaterThan(ContentWords.all([word], in: question).count, 10, word) }
        XCTAssertNil(ContentWords.presses(for: .nothing))
        for word in [oneApp.choice, oneApp.confirm, second.choice, second.confirm] {
            let words = ContentWords.all([word], in: question)
            XCTAssertGreaterThan(words.count, 10, word); XCTAssertTrue(words.isDisjoint(with: wholeScreen), "\(word) would show the whole screen")
        }
        XCTAssertTrue(ContentWords.all([oneApp.choice], in: question).isDisjoint(with: ContentWords.all([second.choice], in: question)))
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
        func title(_ outputs: [Output], _ shows: Showing = .same) -> String { soundLines(situation(outputs), shows: shows)[0].title }
        XCTAssertTrue(title([speakers, tv]).contains(darkWarning))
        XCTAssertNotEqual(title([speakers, tv]), title([speakers, tv], .oneApp), "you pick the app again")
        XCTAssertEqual(title([speakers, phone, tv]), choice.speaker); XCTAssertEqual(title([speakers]), choice.speaker)
    }
    func testEveryProblemHasAMessage() {
        XCTAssertNil(Texts.message(.done))
        for problem in [Outcome.needsPermission, .notFound(screenName), .notConnected(screenName), .notStopped(screenName), .noContentChoice(screenName), .windowNotMoved(screenName), .noWindow(screenName), .needsLid(screenName), .stuck, .stillStuck, .lost] { XCTAssertNotNil(Texts.message(problem)) }
    }
}

final class ChoiceTests: XCTestCase {
    func testBothDevicesAreNeededAndMustDiffer() {
        XCTAssertEqual(Choice(chosenSpeaker: choice.speaker, chosenScreen: screenName), choice)
        XCTAssertNil(Choice(chosenSpeaker: choice.speaker, chosenScreen: nil))
        XCTAssertNil(Choice(chosenSpeaker: nil, chosenScreen: screenName))
        XCTAssertNil(Choice(chosenSpeaker: "", chosenScreen: screenName))
        XCTAssertNil(Choice(chosenSpeaker: screenName, chosenScreen: screenName))
    }
    func testNoTVIsAChoiceToo() {
        XCTAssertEqual(Choice(chosenSpeaker: choice.speaker, chosenScreen: Choice.noScreen), speakerOnly)
        XCTAssertNil(Choice(chosenSpeaker: nil, chosenScreen: Choice.noScreen))
        XCTAssertNil(Choice(chosenSpeaker: "", chosenScreen: Choice.noScreen))
        XCTAssertNil(Choice(chosenSpeaker: choice.speaker, chosenScreen: ""), "an empty name is no choice")
        XCTAssertEqual(offered(nearby: [choice.speaker], chosen: Choice.noScreen, thisMac: nil), [choice.speaker], "it is no device")
        XCTAssertEqual(speakerOnly.names, [choice.speaker])
    }
    func testOfferedDevices() {
        let mac = "This Mac"
        XCTAssertEqual(offered(nearby: [choice.speaker, screenName, mac], chosen: nil, thisMac: mac), [screenName, choice.speaker])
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
    private let withTV = situation([speakers, headphones, tv], current: tv), withoutTV = situation([speakers, headphones], current: headphones)
    private let onHeadphones = Goal.soundOnlyOn(uid: headphones.uid, name: headphones.name), toHeadphones = Step.moveSoundTo(uid: headphones.uid, name: headphones.name)

    func testAScreenThatWentDarkIsPutBack() {
        XCTAssertEqual(recovery(from: .chooseSpeaker, to: .soundOnSpeaker, now: situation([speakers]), before: withTV), [.connectScreen])
        XCTAssertEqual(recovery(from: .chooseSpeaker, to: .soundOnSpeaker, now: situation([speakers, tv]), before: withTV), [])
        XCTAssertEqual(recovery(from: .chooseSpeaker, to: .show(.same), now: situation([speakers]), before: withoutTV), [.connectScreen], "the speaker is off, but the picture was asked for")
        for picture in [Showing.oneApp, .secondScreen, .nothing] { XCTAssertEqual(recovery(from: .chooseSpeaker, to: .show(picture), now: situation([speakers]), before: withTV), [], "never the whole screen instead") }
    }
    func testAStuckSpeakerGivesTheSoundBackToTheScreen() {
        XCTAssertEqual(recovery(from: .moveSoundToSpeaker, to: .soundOnSpeaker, now: situation([phone, tv]), before: withTV), [.moveSoundToScreen])
        XCTAssertEqual(recovery(from: .moveSoundToSpeaker, to: .soundOnSpeaker, now: situation([phone]), before: withTV), [])
    }
    func testOnlySoundNeverBringsThePictureBack() {   // the person has just said that they don't want it
        for goal in [Goal.soundOnly, onHeadphones] {
            for step in [Step.chooseSpeaker, .moveSoundToSpeaker, .moveSoundToScreen, .disconnectScreen] {
                XCTAssertFalse(recovery(from: step, to: goal, now: situation([speakers]), before: withTV).contains(.connectScreen))
            }
        }
    }
    func testNobodyIsLeftInSilence() {
        XCTAssertEqual(recovery(from: .moveSoundToSpeaker, to: .soundOnly, now: situation([phone, tv]), before: withTV), [.moveSoundToScreen], "a dead speaker, the TV still there")
        XCTAssertEqual(recovery(from: .moveSoundToSpeaker, to: .soundOnly, now: situation([phone, headphones]), before: withoutTV), [toHeadphones], "back to the headphones")
        XCTAssertEqual(recovery(from: .disconnectScreen, to: onHeadphones, now: situation([headphones, tv]), before: withTV), [toHeadphones], "the picture stays, the sound goes where it is wanted")
        XCTAssertEqual(recovery(from: toHeadphones, to: onHeadphones, now: situation([tv]), before: withTV), [])
    }
    func testAFailedChoiceOfOneAppShowsNothing() {   // the TV was connected only for that, and shows everything until then
        for step in [Step.connectScreen, .chooseContent(.oneApp)] {
            XCTAssertEqual(recovery(from: step, to: .show(.oneApp), now: withTV, before: withoutTV), [.disconnectScreen])
            XCTAssertEqual(recovery(from: step, to: .show(.oneApp), now: withTV, before: withTV), [], "it was there before")
        }
    }
    func testAFailedScreenIsNotTriedForEver() { XCTAssertEqual(recovery(from: .connectScreen, to: .soundOnSpeaker, now: situation([phone]), before: withTV), []) }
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
        let saved = Texts.advice(speaker: choice.speaker, screen: screenName), same = Texts.advice(speaker: screenName, screen: screenName)
        let missing = Texts.advice(speaker: nil, screen: screenName)
        XCTAssertEqual(Set([saved, same, missing]).count, 3)
        XCTAssertEqual(Texts.advice(speaker: nil, screen: nil), missing, "nothing chosen twice isn't one device chosen twice")
        XCTAssertEqual(Texts.advice(speaker: "", screen: Choice.noScreen), missing)
        XCTAssertEqual(Texts.advice(speaker: choice.speaker, screen: nil), missing)
        XCTAssertEqual(Texts.advice(speaker: choice.speaker, screen: Choice.noScreen), saved)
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

/// The menu did nothing on macOS 27.3 (2026-12-27): PlayApart waited for a question macOS no longer shows, and named a page that isn't there.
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
        for problem in [Outcome.notFound(screenName), .notConnected(screenName), .notStopped(screenName), .stuck, .lost] { XCTAssertEqual(reaction(to: problem), .showMessage) }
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

/// The menu: what the screen shows, and where the sound goes. A click on one leaves the other as it is.
final class MenuTests: XCTestCase {
    private let connected = [speakers, headphones, phone, tv], films = OpenApp(id: 100, name: "films"), mail = OpenApp(id: 200, name: "Mail")
    private func pictures(_ now: Situation, shows: Showing = .same, there: OpenApp? = nil, habit: SoundHabit = .speaker) -> [Line] { pictureLines(now, shows: shows, there: there, habit: habit) }
    private func apps(_ now: Situation, shows: Showing = .same, open: [OpenApp]? = nil, there: OpenApp? = nil) -> [Line] { appLines(now, shows: shows, apps: open ?? [mail, films], there: there, habit: .speaker) }

    func testOneTickInEachGroupAndItIsTheTruth() {
        for shows in [Showing.same, .secondScreen, .oneApp] {
            let on = pictures(situation(connected, current: phone), shows: shows).filter(\.isOn)
            XCTAssertEqual(on.map(\.goal.picture), shows == .oneApp ? [] : [shows], "that one app is mirrored, nobody knows")
            XCTAssertEqual(pictures(situation([speakers, phone], current: phone), shows: shows).filter(\.isOn).map(\.goal.picture), [.nothing], "no picture without the TV")
        }
        for (output, sound) in [(phone, Sound.speaker), (tv, .screen), (headphones, .output(uid: headphones.uid, name: headphones.name))] {
            XCTAssertEqual(soundLines(situation(connected, current: output), shows: .same).filter(\.isOn).map(\.goal.sound), [sound])
        }
    }
    func testAPictureLineLeavesTheSoundWhereItIs() {
        for output in connected {
            let now = situation(connected, current: output)
            for line in pictures(now) where line.goal.picture != .nothing { XCTAssertEqual(line.goal.sound, now.sound, "\(line.title) from \(output.name)") }
        }
        let now = situation([speakers, headphones], current: headphones), sound = Sound.output(uid: headphones.uid, name: headphones.name)
        for line in pictures(now) { XCTAssertEqual(line.goal.sound, sound, "headphones stay headphones, also when the TV is connected") }
    }
    func testASoundLineLeavesThePictureAsItIs() {
        let screenSteps: [Step] = [.connectScreen, .disconnectScreen, .chooseSpeaker, .moveWindow]
        for shows in [Showing.same, .secondScreen, .oneApp] {
            let now = situation(connected, current: phone)
            for line in soundLines(now, shows: shows) { XCTAssertFalse(steps(to: line.goal, from: now).contains { screenSteps.contains($0) || $0.needsControlCenter }, line.title) }
        }
        for shows in [Showing.same, .secondScreen, .oneApp] { XCTAssertTrue(soundLines(situation(connected, current: phone), shows: shows).allSatisfy { $0.goal.picture == shows && $0.goal.chosen == .sound }) }
        for line in soundLines(situation([speakers, headphones], current: speakers), shows: .oneApp) {
            XCTAssertEqual(line.goal.picture, .nothing); XCTAssertFalse(steps(to: line.goal, from: situation([speakers, headphones], current: speakers)).contains(.connectScreen), "no TV is connected for a sound")
        }
    }
    func testOneClickFromNothingBringsPictureAndSpeaker() {   // what most people want when they come home
        let now = situation([speakers], current: speakers), line = pictures(now).first { $0.goal.picture == .same }!
        XCTAssertEqual(steps(to: line.goal, from: now), [.chooseSpeaker, .connectScreen, .chooseContent(.same), .moveSoundToSpeaker])
        XCTAssertEqual(goal(picture: .same, now, habit: .screen).sound, .screen)
        XCTAssertEqual(goal(picture: .same, now, habit: .other).sound, .output(uid: speakers.uid, name: speakers.name))
    }
    func testOnlyASoundChoiceIsAHabit() {
        XCTAssertEqual(habit(after: goal(sound: .speaker, situation(connected), shows: .same)), .speaker); XCTAssertEqual(habit(after: goal(sound: .screen, situation(connected), shows: .same)), .screen)
        XCTAssertEqual(habit(after: goal(sound: .output(uid: speakers.uid, name: speakers.name), situation(connected), shows: .same)), .other)
        for line in pictures(situation(connected, current: tv)) { XCTAssertNil(habit(after: line.goal), line.title) }
    }
    func testNothingTakesTheSoundOffTheTV() {
        XCTAssertEqual(goal(picture: .nothing, situation(connected, current: tv), habit: .screen).sound, .speaker)
        let alone = situation([speakers, tv], current: tv), goal = goal(picture: .nothing, alone, habit: .speaker)
        XCTAssertNil(goal.sound, "no speaker is connected for that: macOS takes the Mac's own")
        XCTAssertEqual(steps(to: goal, from: alone), [.disconnectScreen])
    }
    func testTheThirdLineSaysWhichAppIsThere() {
        let now = situation(connected, current: phone), third: (Showing, OpenApp?) -> Line = { self.pictures(now, shows: $0, there: $1)[2] }
        XCTAssertEqual(third(.same, nil).title, Texts.oneApp); XCTAssertEqual(third(.same, films).title, Texts.oneApp, "it fills the Mac's screen, not the TV's own")
        XCTAssertEqual(third(.secondScreen, films).title, Texts.oneApp(films.name)); XCTAssertTrue(third(.secondScreen, films).isOn)
        XCTAssertEqual(third(.secondScreen, nil).title, Texts.oneApp(nil), "an empty one"); XCTAssertTrue(third(.secondScreen, nil).isOn)
        XCTAssertEqual(third(.oneApp, nil).title, Texts.oneApp, "which window is mirrored, macOS doesn't say")
        XCTAssertEqual(pictures(situation([speakers, phone]), shows: .secondScreen, there: films)[2].title, Texts.oneApp, "the TV is off")
    }
    func testThePersonPicksTheApp() {   // PlayApart never guesses it
        let now = situation(connected, current: phone), lines = apps(now)
        XCTAssertEqual(lines.map(\.title), [films.name, mail.name], "by name"); XCTAssertEqual(lines.map(\.app), [films.id, mail.id]); XCTAssertFalse(lines.contains(where: \.isOn))
        for line in lines { XCTAssertEqual(steps(to: line.goal, from: now).last, .moveWindow); XCTAssertEqual(line.goal.sound, now.sound); XCTAssertNil(habit(after: line.goal)) }
        XCTAssertEqual(apps(situation([speakers], current: speakers)).map(\.title), [films.name, mail.name], "also before the TV is connected")
        XCTAssertEqual(apps(now, open: []), []); XCTAssertTrue(pictures(now).allSatisfy { $0.app == nil })
    }
    func testTheAppOnTheTVHasTheTick() {
        let now = situation(connected, current: phone), lines = apps(now, shows: .secondScreen, there: films)
        XCTAssertEqual(lines.map(\.isOn), [true, false])
        XCTAssertEqual(steps(to: lines[0].goal, from: now), [], "a click on how it is changes nothing"); XCTAssertTrue(lines[0].goal.changesNothing); XCTAssertNil(habit(after: lines[0].goal))
        XCTAssertTrue(steps(to: lines[1].goal, from: now).contains(.moveWindow)); XCTAssertFalse(lines[1].goal.changesNothing)
        XCTAssertEqual(apps(now, shows: .secondScreen, open: [mail], there: films).map(\.title), [films.name, mail.name], "listed also when its window looks unusual")
        XCTAssertFalse(apps(now, there: films).contains(where: \.isOn), "the TV shows everything"); XCTAssertFalse(apps(situation([phone]), shows: .secondScreen, there: films).contains(where: \.isOn), "the TV is off")
    }
    func testTwoAppsWithOneNameAreTwo() {
        let twin = OpenApp(id: mail.id, name: films.name), lines = apps(situation(connected), shows: .secondScreen, open: [films, twin], there: twin)
        XCTAssertEqual(lines.filter(\.isOn).map(\.app), [twin.id]); XCTAssertEqual(lines.count, 2)
    }
    func testTheTVIsASoundOnlyWhileItIsConnected() {
        XCTAssertTrue(soundLines(situation(connected), shows: .same).contains { $0.goal.sound == .screen })
        XCTAssertFalse(soundLines(situation([speakers, phone]), shows: .same).contains { $0.goal.sound == .screen })
        XCTAssertEqual(soundLines(situation([speakers]), shows: .same)[0].title, choice.speaker, "the speaker also while it is off")
    }
    func testWithoutATVThereIsOnlySound() {
        let now = situation([speakers, phone], current: phone, choice: speakerOnly)
        XCTAssertEqual(pictures(now), []); XCTAssertEqual(soundLines(now, shows: .same).map(\.isOn), [true, false])
    }
    func testTheWordsOfGo() {
        let now = situation([speakers, headphones]), without = situation([speakers], choice: speakerOnly)
        func said(_ words: [String], _ now: Situation) -> Goal? { goal(words, now, shows: .same, habit: .speaker) }
        for (word, picture) in Target.pictures { XCTAssertEqual(said([Target.tv, word], now)?.picture, picture); XCTAssertNil(said([Target.tv, word], without)) }
        XCTAssertEqual(said([Target.sound, headphones.name], now)?.sound, .output(uid: headphones.uid, name: headphones.name))
        XCTAssertEqual(said([Target.sound, choice.speaker], situation([speakers, tv]))?.sound, .speaker, "also with a remark behind its name")
        for words in [[], [Target.tv], ["elsewhere", "same"], [Target.tv, "elsewhere"], [Target.sound, "Nowhere"]] { XCTAssertNil(said(words, now), "\(words)") }
    }
}

/// macOS remembers that a TV was a second screen and connects it like that again (macOS 27.3.1, 2026-12-30): an empty desktop.
final class RememberedScreenTests: XCTestCase {
    func testTheWholeDesktopIsChosenWheneverTheTVConnects() {
        for outputs in [[speakers], [speakers, phone], [speakers, tv]] {   // nothing there; only the speaker; the TV drops when the speaker connects
            for goal in [Goal.show(.same), Goal(.same, .speaker, chosen: .sound)] {
                let plan = steps(to: goal, from: situation(outputs)), connected = plan.firstIndex(of: .connectScreen), chosen = plan.firstIndex(of: .chooseContent(.same))
                guard outputs != [speakers, tv] || plan.contains(.connectScreen) else { continue }
                XCTAssertNotNil(chosen, "\(plan)"); XCTAssertLessThan(connected ?? .max, chosen ?? .min, "\(plan)")
            }
        }
    }
    func testItIsChosenOnlyWhenTheTVCameBackAsASecondScreen() {
        XCTAssertEqual(arrival(isSecondScreen: true, isMirrored: false), .secondScreen); XCTAssertEqual(arrival(isSecondScreen: true, isMirrored: true), .secondScreen, "two other displays show the same")
        XCTAssertEqual(arrival(isSecondScreen: false, isMirrored: true), .showsEverything); XCTAssertEqual(arrival(isSecondScreen: false, isMirrored: false), .notYet)
        XCTAssertEqual(arrival(isSecondScreen: nil, isMirrored: false), .showsEverything, "the lid is closed")
    }
    func testWhenItCantBeChosenTheSoundStillGoesWhereItWasWanted() {
        let before = situation([speakers, phone], current: phone), now = situation([speakers, phone, tv], current: tv), failed = Step.chooseContent(.same)
        XCTAssertEqual(recovery(from: failed, to: Goal(.same, .speaker, chosen: .picture), now: now, before: before), [.moveSoundToSpeaker])
        XCTAssertEqual(recovery(from: failed, to: Goal(.same, .output(uid: speakers.uid, name: speakers.name), chosen: .picture), now: now, before: before), [.moveSoundTo(uid: speakers.uid, name: speakers.name)])
        XCTAssertEqual(recovery(from: failed, to: Goal(.same, .screen, chosen: .picture), now: now, before: before), [])
        XCTAssertEqual(recovery(from: failed, to: Goal(.same, .speaker, chosen: .picture), now: now, before: now), [], "it was there before: nothing moved")
    }
}

final class FrontWatchTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 0), atOnce = 0.0, soon = FrontWatch.lookSeconds, again = FrontWatch.againSeconds + FrontWatch.lookSeconds
    private lazy var watch = FrontWatch(at: start)
    private func see(_ isSeen: Bool, isOnlyScreen: Bool = true, after seconds: Double) -> FrontWatch.Move { watch.see(isSeen: isSeen, isOnlyScreen: isOnlyScreen, at: start.addingTimeInterval(seconds)) }
    func testTheFilmIsAskedForAtOnce() {
        XCTAssertEqual(see(false, after: atOnce), .ask); XCTAssertEqual(see(false, after: soon), .wait, "macOS is changing the desktop")
        XCTAssertEqual(see(false, after: again), .ask); XCTAssertEqual(see(false, after: again + soon), .wait)
        XCTAssertEqual(see(false, after: 2 * again), .askAgain, "asking twice didn't help"); XCTAssertEqual(see(true, after: 3 * again), .wait)
    }
    func testADesktopThatComesALittleLaterIsNoticed() { XCTAssertEqual(see(true, after: atOnce), .wait); XCTAssertEqual(see(false, after: soon), .ask) }
    func testAfterAWhileThePersonMayGoAnywhere() { for seen in [true, false] { XCTAssertEqual(see(seen, after: FrontWatch.watchSeconds), .finished) } }
    func testWhoOpensTheLidKeepsTheKeyboard() { XCTAssertEqual(see(false, after: atOnce), .ask); XCTAssertEqual(see(false, isOnlyScreen: false, after: again), .finished) }
}

final class KeyboardTests: XCTestCase {
    private let writing: Int32 = 100, film: Int32 = 200
    private func back(_ before: Int32?, sent: Int32?, wasOnScreen: Bool = false, isSecondScreen: Bool? = true, done: Bool = true) -> Int32? { returnsTo(before, sent: sent, wasOnScreen: wasOnScreen, isSecondScreen: isSecondScreen, done: done) }
    func testThePersonGoesOnWhereTheyWere() {
        XCTAssertEqual(back(writing, sent: film), writing); XCTAssertNil(back(film, sent: film), "they were in it")
        for only in [nil, false] as [Bool?] { XCTAssertNil(back(writing, sent: film, isSecondScreen: only), "it would cover the film") }
        XCTAssertNil(back(nil, sent: film)); XCTAssertNil(back(writing, sent: nil))
    }
    func testTheAppThatWasOnTheTVStaysAway() { XCTAssertNil(back(writing, sent: film, wasOnScreen: true), "the TV would show it again") }
    func testAfterAFailureEverythingIsAsBefore() {
        for only in [nil, false, true] as [Bool?] { XCTAssertEqual(back(writing, sent: film, wasOnScreen: true, isSecondScreen: only, done: false), writing) }
    }
}

final class MostOfTheScreenTests: XCTestCase {
    private let screen = CGRect(x: 1470, y: 0, width: 1920, height: 1080), menuBar = 30.0
    func testAFilmThatLeftFullScreenIsStillThere() {
        XCTAssertTrue(isMostOf(screen, screen)); XCTAssertTrue(isMostOf(screen, CGRect(x: screen.minX, y: menuBar, width: screen.width, height: screen.height - menuBar)))
        XCTAssertFalse(isMostOf(screen, CGRect(x: screen.minX, y: 0, width: screen.width / 2, height: screen.height)), "half of it")
        XCTAssertFalse(isMostOf(screen, CGRect(x: 0, y: 0, width: screen.minX, height: screen.height)), "on the Mac's own screen"); XCTAssertFalse(isMostOf(screen, .null))
    }
}

/// Saved on people's Macs under the app's first name: a new spelling would lose their choice, or ask for the permission again.
final class FirstNameTests: XCTestCase {
    private let onlySound = "soundsplit:no-screen", id = "com.hoahoang.soundsplit"
    func testWhatIsSavedStaysReadable() { XCTAssertEqual(Choice.noScreen, onlySound); XCTAssertNil(Choice(chosenSpeaker: "Phone", chosenScreen: onlySound)?.screen); XCTAssertEqual(Helper.app, id) }
}

final class LogTests: XCTestCase {
    func testTheLogNamesNoDevice() {
        XCTAssertEqual(kind(Step.moveSoundTo(uid: headphones.uid, name: headphones.name)), "moveSoundTo"); XCTAssertEqual(kind(Outcome.noWindow(phone.name)), "noWindow")
        XCTAssertEqual(kind("\(Step.moveSoundTo(uid: headphones.uid, name: headphones.name))"), "moveSoundTo", "a step that is text already")
        XCTAssertEqual(kind(Outcome.done), "done")
    }
}

final class WindowTests: XCTestCase {
    private let bar = 30.0, wide = 1920.0, high = 1080.0, seen = 1.0
    func testBarsAndStandInsAreNoWindows() {
        XCTAssertTrue(isRealWindow(width: wide, height: high, alpha: seen)); XCTAssertTrue(isRealWindow(width: WindowSize.leastWidth, height: WindowSize.leastHeight, alpha: seen))
        XCTAssertTrue(isRealWindow(width: WindowSize.standIn, height: WindowSize.standIn + 1, alpha: seen))
        XCTAssertFalse(isRealWindow(width: wide, height: bar, alpha: seen)); XCTAssertFalse(isRealWindow(width: bar, height: high, alpha: seen))
        XCTAssertFalse(isRealWindow(width: WindowSize.standIn, height: WindowSize.standIn, alpha: seen)); XCTAssertFalse(isRealWindow(width: wide, height: high, alpha: 0))
    }
}

final class SecondScreenTests: XCTestCase {
    private let film: Int32 = 100, mail: Int32 = 200, start = Date(timeIntervalSince1970: 0), soon = LidWatch.lookAgainSeconds + 0.5,   // the app's own second look, a little late
                later = LidWatch.passingSeconds + 1
    private var lid = LidWatch()
    private func see(_ isSecondScreen: Bool?, _ app: Int32? = nil, after seconds: Double) -> Int32? { lid.see(isSecondScreen: isSecondScreen, filledBy: app, at: start.addingTimeInterval(seconds)) }
    override func setUp() { lid = LidWatch() }

    func testTheDisplaysSayWhetherItIsASecondScreen() {
        for known in [Showing.same, .secondScreen, .oneApp] {
            XCTAssertEqual(shown(known, isSecondScreen: true), .secondScreen); XCTAssertEqual(shown(known, isSecondScreen: nil), known, "with the lid closed nobody can tell")
        }
        XCTAssertEqual(shown(.secondScreen, isSecondScreen: false), .same, "changed in Control Center"); XCTAssertEqual(shown(.oneApp, isSecondScreen: false), .oneApp)
    }
    func testTheMacsOwnScreenIsNeverTakenForTheTV() {
        let mac: UInt32 = 1, tv: UInt32 = 56, monitor: UInt32 = 3
        XCTAssertEqual(appeared([mac, tv], after: [mac], builtIn: [mac]), tv)
        XCTAssertNil(appeared([mac, tv], after: [tv], builtIn: [mac]), "it copied the Mac before: the TV was the only active display")
        XCTAssertNil(appeared([mac, monitor, tv], after: [mac], builtIn: [mac]), "two new ones"); XCTAssertNil(appeared([mac], after: [mac], builtIn: [mac]))
    }
    func testTheFilmComesForwardOnceForEachClosing() {
        XCTAssertNil(see(true, film, after: 0))
        XCTAssertEqual(see(nil, after: 1000), film)
        XCTAssertNil(see(nil, film, after: 1001), "once: the person may go to another window then"); XCTAssertNil(see(nil, after: 1100))
        XCTAssertNil(see(true, film, after: 2000)); XCTAssertEqual(see(nil, after: 3000), film, "and at the next closing")
    }
    func testOneMissedLookWhileTheDisplaysChangeIsForgiven() {
        for missed in [true, false] {
            lid = LidWatch(); _ = see(true, film, after: 0); XCTAssertNil(see(missed, after: 1000))
            XCTAssertEqual(see(nil, after: 1000 + soon), film)
        }
    }
    func testAnAppThatLeftTheTVStaysWhereItIs() {
        for gone in [true, false] {   // out of full screen; or the TV was disconnected or mirrors again
            lid = LidWatch(); _ = see(true, film, after: 0); XCTAssertNil(see(gone, after: 1000))
            XCTAssertNil(see(nil, after: 1000 + later))
        }
    }
    func testTheAppThatIsThereNow() {
        _ = see(true, film, after: 0); _ = see(true, mail, after: 10)
        XCTAssertEqual(see(nil, after: 1000), mail)
    }
    func testNothingComesForwardWhenTheLidWasClosedFromTheStart() { XCTAssertNil(see(nil, film, after: 0)); XCTAssertNil(see(nil, after: 10)) }
    func testTheMacIsNotLeftWithoutAnyScreen() {
        let onTV = situation([speakers, tv], current: tv), plan = steps(to: goal(sound: .speaker, onTV, shows: .secondScreen), from: onTV)
        XCTAssertTrue(needsLid(plan, from: onTV, isOnlyScreen: true)); XCTAssertFalse(needsLid(plan, from: onTV, isOnlyScreen: false))
        XCTAssertFalse(needsLid([.moveSoundToSpeaker], from: situation([phone, tv]), isOnlyScreen: true)); XCTAssertFalse(needsLid([.chooseSpeaker], from: situation([speakers]), isOnlyScreen: true), "no TV to lose")
    }
}
