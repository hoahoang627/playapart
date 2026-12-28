import XCTest
@testable import SoundSplitCore

private let choice = Choice(speaker: "Kitchen", screen: "Living Room TV")
private let speaker = Output(id: 1, name: choice.speaker, uid: "a" + UIDEnding.speaker), screen = Output(id: 2, name: choice.screen, uid: "b" + UIDEnding.screen)
private let mac = Output(id: 3, name: "Mac", uid: "built-in")
private let start = Date(timeIntervalSince1970: 0)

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
        XCTAssertEqual(see(onScreen, after: 70), .moveSoundBack)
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
        XCTAssertEqual(see(onScreen, after: 70), .moveSoundBack)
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
    private let notice = "Could not connect to “Kitchen”", names = [choice.speaker, choice.screen]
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
