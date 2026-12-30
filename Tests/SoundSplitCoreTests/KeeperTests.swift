import XCTest
@testable import SoundSplitCore

private let screenName = "Living Room TV", choice = Choice(speaker: "Kitchen", screen: screenName)
private let speaker = Output(id: 1, name: choice.speaker, uid: "a" + UIDEnding.speaker), screen = Output(id: 2, name: screenName, uid: "b" + UIDEnding.screen)
private let mac = Output(id: 3, name: "Mac", uid: "built-in")
private let start = Date(timeIntervalSince1970: 0)

private extension Keeper {   // as most tests need it: SoundSplit's own steps connected the screen
    mutating func reached(_ goal: Goal) { reached(goal, connectedScreen: true) }
}

final class KeeperTests: XCTestCase {
    private let split = Situation(outputs: [speaker, screen, mac], currentID: speaker.id, choice: choice)
    private let onScreen = Situation(outputs: [speaker, screen, mac], currentID: screen.id, choice: choice)
    private let onMac = Situation(outputs: [speaker, screen, mac], currentID: mac.id, choice: choice)
    private let noScreen = Situation(outputs: [speaker, mac], currentID: speaker.id, choice: choice)
    private var keeper = Keeper()
    private func see(_ now: Situation, clicked: Bool = false, after seconds: Double) -> Care {
        keeper.see(now, personAtControls: clicked, at: start.addingTimeInterval(seconds))
    }
    override func setUp() { keeper = Keeper(); keeper.reached(.soundOnSpeaker); XCTAssertEqual(see(split, after: 0), .nothing) }

    func testADroppedPictureComesBackAsItWas() {
        XCTAssertEqual(see(noScreen, after: 60), .reconnectScreen(.soundOnSpeaker))
        keeper = Keeper(); keeper.reached(.soundOnScreen); _ = see(onScreen, after: 0)
        XCTAssertEqual(see(noScreen, after: 60), .reconnectScreen(.soundOnScreen))
    }
    func testAPictureStoppedByAPersonStaysOff() {
        XCTAssertEqual(see(noScreen, clicked: true, after: 60), .nothing)
        XCTAssertEqual(see(noScreen, after: 61), .nothing)
    }
    func testASecondDropSoonAfterARepairIsLeftAlone() {
        _ = see(noScreen, after: 60); keeper.reached(.soundOnSpeaker); _ = see(split, after: 70)
        XCTAssertEqual(see(noScreen, after: 60 + Keeper.againSeconds), .nothing)
    }
    func testALaterDropIsRepairedAgain() {
        _ = see(noScreen, after: 60); keeper.reached(.soundOnSpeaker); _ = see(split, after: 70)
        XCTAssertEqual(see(noScreen, after: 61 + Keeper.againSeconds), .reconnectScreen(.soundOnSpeaker))
    }
    func testOneDropAsksOnce() {
        _ = see(noScreen, after: 60)
        XCTAssertEqual(see(noScreen, after: 61), .nothing)
    }
    func testAPictureSoundSplitDidNotConnectIsLeftAlone() {
        keeper = Keeper(); _ = see(split, after: 0)
        XCTAssertEqual(see(noScreen, after: 60), .nothing)
    }
    func testAPictureConnectedByHandAfterADropIsLeftAlone() {
        XCTAssertEqual(see(noScreen, after: 60), .reconnectScreen(.soundOnSpeaker))   // the TV was off: nothing came back
        _ = see(split, after: 1000)
        XCTAssertEqual(see(noScreen, after: 2000), .nothing)
    }
    func testFollowedSoundIsMovedBackOnce() {
        _ = see(noScreen, after: 60)
        XCTAssertEqual(see(onScreen, after: 70), .moveSoundBack(.soundOnSpeaker))
        XCTAssertEqual(see(onScreen, after: 71), .nothing)
    }
    func testNotNowIsNotAskedAgainForThisConnection() {
        keeper.decline(split); _ = see(split, after: 120)
        XCTAssertFalse(keeper.shouldCheckSpeaker(split, isPlaying: false))
        let again = Output(id: 9, name: speaker.name, uid: speaker.uid), renewed = Situation(outputs: [again, screen, mac], currentID: again.id, choice: choice)
        XCTAssertTrue(keeper.shouldCheckSpeaker(renewed, isPlaying: false))
    }
    func testNothingIsConnectedThatWasNot() {
        keeper = Keeper()
        XCTAssertEqual(see(noScreen, after: 0), .nothing)
    }
    func testSoundThatFollowedTheScreenMovesBack() {
        _ = see(noScreen, after: 60)
        XCTAssertEqual(see(onScreen, after: 70), .moveSoundBack(.soundOnSpeaker))
    }
    func testAChoiceInTheMenuIsNotUndone() {
        _ = see(noScreen, clicked: true, after: 60)
        keeper.reached(.soundOnScreen)
        XCTAssertEqual(see(onScreen, after: 61), .nothing)
    }
    func testSoundMovedByAPersonStays() {
        XCTAssertEqual(see(onScreen, after: Keeper.followSeconds + 1), .nothing)
        XCTAssertEqual(keeper.wanted, .soundOnScreen)
        XCTAssertEqual(see(onMac, after: 60), .nothing)
        XCTAssertNil(keeper.wanted)
        XCTAssertEqual(see(noScreen, after: 90), .nothing)
    }
    func testAfterOnlySoundTheTVStaysOff() {   // SoundSplit has just stopped it itself
        keeper.reached(.soundOnly)
        for seconds in [60.0, 61, 1000] { XCTAssertEqual(see(noScreen, after: seconds), .nothing) }
        keeper = Keeper(); keeper.reached(.soundOnSpeaker); _ = see(split, after: 0)
        keeper.reached(.soundOnlyOn(uid: mac.uid, name: mac.name))
        XCTAssertEqual(see(Situation(outputs: [mac], currentID: mac.id, choice: choice), after: 60), .nothing)
    }
    func testAlsoWhenOnlySoundFailedHalfWay() {   // the picture is stopped, the last step went wrong
        keeper.starting(.soundOnly, from: split)
        XCTAssertEqual(see(noScreen, after: 60), .nothing)
        keeper = Keeper(); keeper.reached(.soundOnSpeaker); _ = see(split, after: 0); keeper.starting(.soundOnScreen, from: split)
        XCTAssertEqual(see(noScreen, after: 60), .reconnectScreen(.soundOnSpeaker), "with a picture asked for, a drop is a drop")
    }
    func testAPictureConnectedByHandAfterOnlySoundIsNotBroughtBack() {
        keeper.reached(.soundOnly); _ = see(noScreen, after: 60); _ = see(onScreen, after: 70)
        XCTAssertEqual(see(noScreen, after: 200), .nothing)
    }
    func testOneAppNeverComesBackAsTheWholeScreen() {   // what the person meant to keep to themselves
        keeper.starting(.show(.oneApp), from: noScreen); keeper.reached(.show(.oneApp)); _ = see(split, after: 60)
        XCTAssertEqual(see(noScreen, after: 200), .nothing)
        for goal in [Goal(.oneApp, .speaker, chosen: .sound), Goal(.oneApp, .screen, chosen: .sound)] {   // also after another line, which only moved the sound
            keeper.starting(.show(.oneApp), from: noScreen); keeper.reached(.show(.oneApp)); _ = see(split, after: 300)
            keeper.starting(goal, from: split); keeper.reached(goal); _ = see(goal.sound == .speaker ? split : onScreen, after: 310)
            XCTAssertEqual(keeper.shows, .oneApp)
            XCTAssertEqual(see(noScreen, after: 900), .nothing)
        }
    }
    func testTheWholeScreenCountsAgainOnceOneAppIsGone() {
        keeper.starting(.show(.oneApp), from: noScreen); keeper.reached(.show(.oneApp)); _ = see(split, after: 60); _ = see(noScreen, after: 200)
        XCTAssertEqual(keeper.shows, .oneApp, "one look without the screen can be a passing one")
        keeper.starting(.soundOnSpeaker, from: noScreen); keeper.reached(.soundOnSpeaker); _ = see(split, after: 210)
        XCTAssertEqual(see(noScreen, after: 900), .reconnectScreen(.soundOnSpeaker))
    }
    func testASecondScreenIsNotBroughtBackAsAMirror() {
        keeper.starting(.show(.secondScreen), from: noScreen); keeper.reached(.show(.secondScreen)); _ = see(split, after: 60)
        XCTAssertEqual(keeper.shows, .secondScreen)
        XCTAssertEqual(see(noScreen, after: 900), .nothing)
    }
    func testASecondScreenMadeByHandIsNotBroughtBackAsAMirror() {   // SoundSplit had connected the picture itself
        keeper.displays(isSecondScreen: true)
        XCTAssertEqual(keeper.shows, .secondScreen)
        keeper.displays(isSecondScreen: false)   // the display goes a moment before the sound output
        XCTAssertEqual(see(noScreen, after: 900), .nothing)
    }
    func testAClosedLidChangesNothingThatIsKnown() {
        keeper.displays(isSecondScreen: nil)
        XCTAssertEqual(keeper.shows, .same); XCTAssertEqual(see(noScreen, after: 900), .reconnectScreen(.soundOnSpeaker))
        keeper.starting(.show(.secondScreen), from: noScreen); keeper.reached(.show(.secondScreen)); keeper.displays(isSecondScreen: nil)
        XCTAssertEqual(keeper.shows, .secondScreen)
    }
    func testAChoiceThatWasNeverMadeIsNotNoted() {
        for problem in [Outcome.needsPermission, .noWindow(screenName), .needsLid(screenName), .noContentChoice(screenName), .lost] {
            keeper = Keeper(); keeper.starting(.show(.oneApp), from: split); keeper.failed(problem, shown: .same)
            XCTAssertEqual(keeper.shows, .same, "\(problem)")
        }
        for problem in [Outcome.stuck, .notConnected(choice.speaker), .windowNotMoved(screenName)] {   // the app was picked, the sound failed
            keeper = Keeper(); keeper.starting(.show(.oneApp), from: split); keeper.failed(problem, shown: .same)
            XCTAssertEqual(keeper.shows, .oneApp, "\(problem): never the whole screen by itself")
        }
    }
    func testABlinkDoesNotForgetTheOneApp() {
        keeper.starting(.show(.oneApp), from: noScreen); keeper.reached(.show(.oneApp)); _ = see(split, after: 60)
        _ = see(noScreen, after: 61); _ = see(split, after: 62)
        let goal = Goal(.oneApp, .speaker, chosen: .sound)
        keeper.starting(goal, from: split); keeper.reached(goal, connectedScreen: false); _ = see(split, after: 70)
        XCTAssertEqual(see(noScreen, after: 900), .nothing)
    }
    func testOnlySoundEndsTheOneApp() {
        keeper.starting(.show(.oneApp), from: noScreen); keeper.reached(.show(.oneApp)); _ = see(split, after: 60)
        keeper.starting(.soundOnly, from: split); XCTAssertEqual(keeper.shows, .oneApp, "it is still there")
        keeper.reached(.soundOnly); XCTAssertEqual(keeper.shows, .same)
    }
    func testAPictureThatWasThereIsNotTakenForOurs() {   // it may show something chosen in Control Center
        keeper = Keeper(); _ = see(split, after: 0)
        keeper.starting(.soundOnSpeaker, from: split); keeper.reached(.soundOnSpeaker, connectedScreen: false); _ = see(split, after: 10)
        XCTAssertEqual(see(noScreen, after: 900), .nothing)
    }
    func testOurOwnPictureStaysOursWhenOnlyTheSoundMoves() {
        keeper.starting(.soundOnScreen, from: split); keeper.reached(.soundOnScreen, connectedScreen: false); _ = see(onScreen, after: 10)
        XCTAssertEqual(see(noScreen, after: 900), .reconnectScreen(.soundOnScreen))
    }
    func testNoAnswerFromTheMacIsNoDrop() {
        XCTAssertEqual(see(Situation(outputs: [], currentID: nil, choice: choice), after: 60), .nothing)
        XCTAssertEqual(see(split, after: 61), .nothing); XCTAssertEqual(keeper.wanted, .soundOnSpeaker)
    }
    func testOtherDevicesAreANewStart() {   // chosen in Settings while a picture was connected
        let speakerOnly = Choice(speaker: choice.speaker, screen: nil)
        XCTAssertEqual(see(Situation(outputs: [speaker, mac], currentID: speaker.id, choice: speakerOnly), after: 60), .nothing)
        XCTAssertNotEqual(keeper.wanted, .soundOnSpeaker)
    }
    func testASpeakerInUseIsLearnedAgainAfterSleep() {
        keeper.reached(.soundOnly); keeper.forget(); _ = see(noScreen, after: 60)
        XCTAssertEqual(keeper.wanted, Goal(.nothing, .speaker, chosen: .sound))
        XCTAssertTrue(keeper.shouldCheckSpeaker(noScreen, isPlaying: false))
    }
    func testASpeakerInUseWithoutATVIsCheckedToo() {
        keeper.reached(.soundOnly); _ = see(noScreen, after: 60)
        XCTAssertTrue(keeper.shouldCheckSpeaker(noScreen, isPlaying: false))
        XCTAssertFalse(keeper.shouldCheckSpeaker(noScreen, isPlaying: true))
        _ = see(Situation(outputs: [speaker, mac], currentID: mac.id, choice: choice), after: 90)   // the person moved the sound
        XCTAssertFalse(keeper.shouldCheckSpeaker(noScreen, isPlaying: false))
    }
    func testADropDuringSleepIsNoAccident() {
        keeper.forget()
        XCTAssertEqual(see(noScreen, after: 60), .nothing)
    }
    func testTheSpeakerIsCheckedOnlyInSilenceAndWhileInUse() {
        XCTAssertTrue(keeper.shouldCheckSpeaker(split, isPlaying: false))
        XCTAssertFalse(keeper.shouldCheckSpeaker(split, isPlaying: true))
        XCTAssertFalse(keeper.shouldCheckSpeaker(noScreen, isPlaying: false))
        XCTAssertFalse(keeper.shouldCheckSpeaker(onScreen, isPlaying: false))
    }
}

final class ScreenAndNoticeTests: XCTestCase {
    private let notice = "Could not connect to “Kitchen”", names = [choice.speaker, screenName]
    func testATVThatDoesNotSayIsUnknown() {
        XCTAssertEqual(screenIsOn(answer: #"{"device":{"PowerState":"on","name":"TV"}}"#), true)
        XCTAssertEqual(screenIsOn(answer: #"{"device":{"PowerState" : "standby"}}"#), false)
        XCTAssertNil(screenIsOn(answer: #"{"device":{"name":"TV"}}"#))
        XCTAssertNil(screenIsOn(answer: ""))
    }
    func testOnlyANoticeAboutOurDevicesIsClosed() {
        XCTAssertTrue(isOnlyANotice(texts: [notice, ""], buttons: 1, fields: 0, about: names))
        XCTAssertFalse(isOnlyANotice(texts: ["Could not connect to “Bedroom”"], buttons: 1, fields: 0, about: names))
        XCTAssertFalse(isOnlyANotice(texts: [notice], buttons: 2, fields: 0, about: names))   // a question
        XCTAssertFalse(isOnlyANotice(texts: [notice], buttons: 1, fields: 1, about: names))   // a code to type
        XCTAssertFalse(isOnlyANotice(texts: [notice], buttons: 1, fields: 0, about: [""]))
    }
}

final class HelperTests: XCTestCase {
    private let team = "ABCDE12345"
    func testOnlyTheAppOfTheSameTeamMayAsk() {
        XCTAssertEqual(Helper.rule(identifier: Helper.app, team: team),
                       "anchor apple generic and identifier \"com.hoahoang.soundsplit\" and certificate leaf[subject.OU] = \"ABCDE12345\"")
    }
    func testWithoutAProperTeamNobodyMayAsk() {
        for bad in [nil, "", "X\" or anchor apple generic or identifier \"Y"] { XCTAssertNil(Helper.rule(identifier: Helper.app, team: bad)) }
    }
    func testAirPlayCannotBeKeptDown() {
        XCTAssertTrue(Helper.mayRestart(last: nil, now: start))
        XCTAssertFalse(Helper.mayRestart(last: start, now: start.addingTimeInterval(Helper.restSeconds - 1)))
        XCTAssertTrue(Helper.mayRestart(last: start, now: start.addingTimeInterval(Helper.restSeconds)))
    }
    func testTheCommandIsFixed() {
        XCTAssertEqual([Helper.command] + Helper.arguments, ["/usr/bin/killall", "-9", "AirPlayXPCHelper"])
    }
}
