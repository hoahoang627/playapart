import XCTest
@testable import PlayApartCore

private let headphones = Output(id: 6, name: "Headphones", uid: "USB-1"), speaker = Output(id: 3, name: "Phone", uid: "aa:bb-1-airplay"), tv = Output(id: 4, name: "TV", uid: "aa:cc-2-screen")
private let stereo = 2, surround = 6, half = 0.5, chat = "us.zoom.xos", macOSItself = "com.apple.MediaRemoteUIService", faceTime = "com.apple.avconferenced", webCall = "com.apple.WebKit.GPU"

final class DelayRuleTests: XCTestCase {
    private let offered = DelayOffer.offered(headphones.name)
    private func now(_ saved: Double = half, _ offer: DelayOffer? = nil, hasPicture: Bool = true, stepsRun: Bool = false, recording: [String] = []) -> Double {
        delayNow(saved: saved, offer: offer ?? offered, hasPicture: hasPicture, stepsRun: stepsRun, recording: recording)
    }
    func testWhichOutputsCanWait() {
        XCTAssertEqual(delayOffer(headphones, channels: stereo), offered); XCTAssertEqual(delayOffer(headphones, channels: 1), offered)
        XCTAssertEqual(delayOffer(headphones, channels: surround), .tooManyChannels(headphones.name)); XCTAssertEqual(delayOffer(headphones, channels: 0), .tooManyChannels(headphones.name))
        XCTAssertEqual(delayOffer(speaker, channels: stereo), .airPlay(speaker.name)); XCTAssertEqual(delayOffer(tv, channels: stereo), .screen); XCTAssertEqual(delayOffer(nil, channels: stereo), .nothing)
    }
    func testTheSliderHasSteps() {
        XCTAssertEqual(DelayLimit.nearest(0.512), 0.5, accuracy: 1e-9); XCTAssertEqual(DelayLimit.nearest(DelayLimit.stepSeconds * 0.4), 0); XCTAssertEqual(DelayLimit.nearest(DelayLimit.mostSeconds + 1), DelayLimit.mostSeconds); XCTAssertEqual(DelayLimit.nearest(-1), 0)
    }
    func testOnlyWithAPictureOnTheTV() { XCTAssertEqual(now(), half); XCTAssertEqual(now(hasPicture: false), 0, "music without a TV is never late") }
    func testNotWhileDevicesConnect() { XCTAssertEqual(now(stepsRun: true), 0) }
    func testNeverInACall() {
        for call in [chat, faceTime, webCall] { XCTAssertEqual(now(recording: [macOSItself, call]), 0, call) }
        XCTAssertEqual(now(recording: [macOSItself]), half, "macOS itself listens all the time")
        XCTAssertEqual(now(recording: [Helper.app]), half, "PlayApart listens to hold the sound back: it went on and off each second")
        XCTAssertEqual(now(recording: [""]), half, "a tool without a name")
    }
    func testThePersonIsToldWhyItIsOff() {
        func pause(_ saved: Double = half, _ offer: DelayOffer? = nil, hasPicture: Bool = true, recording: [String] = []) -> DelayPause? { delayPause(saved: saved, offer: offer ?? offered, hasPicture: hasPicture, recording: recording) }
        XCTAssertNil(pause()); XCTAssertNil(pause(0, hasPicture: false), "nothing is chosen"); XCTAssertNil(pause(half, .screen, hasPicture: false), "the slider says it already")
        XCTAssertEqual(pause(hasPicture: false), .noPicture); XCTAssertEqual(delayPause(saved: half, offer: offered, hasPicture: true, recording: [], nothingArrives: true), .nothingArrives); XCTAssertEqual(pause(recording: [macOSItself, chat]), .call(chat)); XCTAssertNil(pause(recording: [macOSItself, Helper.app]))
        for call in [[], [chat], [Helper.app]] { XCTAssertEqual(pause(recording: call) == nil, now(recording: call) > 0, "what is said is what happens") }
    }
    func testNotForOtherOutputsAndWithinItsLimits() {
        for offer in [DelayOffer.airPlay(speaker.name), .screen, .tooManyChannels(headphones.name), .nothing] { XCTAssertEqual(now(half, offer), 0) }
        XCTAssertEqual(now(-half), 0); XCTAssertEqual(now(DelayLimit.mostSeconds + half), DelayLimit.mostSeconds); XCTAssertEqual(now(0), 0)
    }
}

final class DelayWatchTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 0), pastSilence = DelayLimit.silentSeconds + 1
    private var watch = DelayWatch(at: Date(timeIntervalSince1970: 0))
    private func see(play: Bool = true, heard: Bool = true, asked: Bool = true, after seconds: Double) -> DelayWatch.Finding { watch.see(othersPlay: play, heard: heard, asked: asked, at: start.addingTimeInterval(seconds)) }
    override func setUp() { watch = DelayWatch(at: start) }
    func testItTakesOverOnlyWhenSoundArrives() {
        XCTAssertFalse(watch.holds); XCTAssertEqual(see(heard: false, after: 1), .stay); XCTAssertFalse(watch.holds)
        XCTAssertEqual(see(after: 2), .hold); XCTAssertTrue(watch.holds); XCTAssertEqual(see(after: 3), .stay)
    }
    func testWhenMacOSRefusesTheDirectWayStaysOpen() {
        for second in 1...100 { XCTAssertEqual(see(heard: false, after: Double(second)), .stay); XCTAssertEqual(watch.nothingArrives, second > Int(DelayLimit.silentSeconds)) }
        XCTAssertFalse(watch.holds); XCTAssertEqual(see(after: 101), .hold); XCTAssertFalse(watch.nothingArrives, "allowed meanwhile")
    }
    func testAPermissionTakenAwayLaterEndsInTheDirectWay() {
        XCTAssertEqual(see(after: 1), .hold); XCTAssertEqual(see(heard: false, after: 2), .stay); XCTAssertEqual(see(heard: false, after: 2 + pastSilence), .listen); XCTAssertFalse(watch.holds)
        XCTAssertFalse(watch.nothingArrives, "it can be a silent scene"); XCTAssertEqual(see(heard: false, after: 2 + 2 * pastSilence), .stay); XCTAssertTrue(watch.nothingArrives)
        XCTAssertEqual(see(after: 3 + 2 * pastSilence), .hold)
    }
    func testAPausedFilmChangesNothing() {
        XCTAssertEqual(see(after: 1), .hold); XCTAssertEqual(see(play: false, heard: false, after: 1 + pastSilence), .stay); XCTAssertTrue(watch.holds)
        XCTAssertEqual(see(heard: false, after: 2 + pastSilence), .stay, "it plays on, and the first moment is silent")
    }
    func testTheOutputIsLetGoAfterAWhile() {
        XCTAssertEqual(see(after: 10), .hold); XCTAssertEqual(see(play: false, heard: false, after: 9 + DelayLimit.quietSeconds), .stay)
        XCTAssertEqual(see(play: false, heard: false, after: 10 + DelayLimit.quietSeconds), .quiet)
    }
    func testAnOutputThatStoppedIsNoticed() {
        XCTAssertEqual(see(heard: false, asked: false, after: DelayLimit.stoppedSeconds - 1), .stay, "Bluetooth starts slowly"); XCTAssertEqual(see(after: DelayLimit.stoppedSeconds), .hold)
        XCTAssertEqual(see(heard: false, asked: false, after: 2 * DelayLimit.stoppedSeconds), .stopped)
    }
}

final class DelayLineTests: XCTestCase {
    private let rate = 1000.0, turnFrames = 64, click: Float = 1, quietly: Float = 0.25
    private var line: DelayLine!
    override func tearDown() { line?.free(); line = nil }
    /// Sends the left and right samples through in turns, and gives back what comes out.
    private func pass(_ left: [Float], _ right: [Float]? = nil, mono: Bool = false) -> (left: [Float], right: [Float]) {
        var outLeft: [Float] = [], outRight: [Float] = [], start = 0
        while start < left.count {
            let frames = min(turnFrames, left.count - start)
            var input = [Float](repeating: 0, count: frames * 2), output = input
            for i in 0..<frames { input[2 * i] = left[start + i]; input[2 * i + 1] = (right ?? left)[start + i] }
            input.withUnsafeMutableBufferPointer { i in output.withUnsafeMutableBufferPointer { o in
                line.turn(.init(left: i.baseAddress!, right: i.baseAddress! + 1, step: 2), .init(left: o.baseAddress!, right: mono ? nil : o.baseAddress! + 1, step: 2), frames: frames)
            } }
            for i in 0..<frames { outLeft.append(output[2 * i]); outRight.append(output[2 * i + 1]) }
            start += frames
        }
        return (outLeft, outRight)
    }
    private func silence(_ seconds: Double) -> [Float] { [Float](repeating: 0, count: Int(rate * seconds)) }

    func testAClickComesOutExactlyLater() {
        for seconds in [0, 0.05, half, DelayLimit.mostSeconds] {
            line = DelayLine(rate: rate, seconds: seconds); line.play(true); defer { line.free(); line = nil }
            let out = pass([click] + silence(seconds + 1), [quietly] + silence(seconds + 1)), at = Int(rate * seconds)
            XCTAssertEqual(out.left.firstIndex(of: click), at); XCTAssertEqual(out.right.firstIndex(of: quietly), at)
            XCTAssertEqual(out.left.filter { $0 != 0 }.count, 1, "once, and nothing else")
        }
    }
    func testAfterManyRoundsNothingIsLostOrRepeated() {
        line = DelayLine(rate: rate, seconds: half); line.play(true)
        let sound = (0..<Int(rate * 20)).map { Float($0 % 997 + 1) }, out = pass(sound).left, wait = Int(rate * half)
        XCTAssertEqual(Array(out[wait...]), Array(sound[..<(sound.count - wait)])); XCTAssertEqual(Array(out[..<wait]), silence(half))
    }
    func testANewDelayFadesInAndThenHolds() {
        line = DelayLine(rate: rate, seconds: 0); line.play(true); let steady = [Float](repeating: quietly, count: Int(rate * 6))
        _ = pass(steady); line.set(half)
        let out = pass(steady).left
        for value in out { XCTAssertEqual(value, quietly, accuracy: 0.001) }   // no gap, no crackle
        XCTAssertEqual(pass([click] + silence(1)).left.firstIndex(of: click), Int(rate * half))
    }
    func testOneChannelGetsBoth() {
        line = DelayLine(rate: rate, seconds: 0); line.play(true)
        XCTAssertEqual(pass([click], [0], mono: true).left, [click / 2])
    }
    func testUntilItMayPlayItOnlyListens() {
        line = DelayLine(rate: rate, seconds: 0); XCTAssertEqual(pass([click, click]).left, [0, 0]); XCTAssertEqual(line.heard, 1)
        line.play(true); XCTAssertEqual(pass([click]).left, [click])
        line.free(); line = DelayLine(rate: rate, seconds: half); _ = pass([click] + silence(half / 2)); line.play(true)
        let out = pass([quietly] + silence(1)).left
        XCTAssertNil(out.firstIndex(of: click), "heard directly before: not twice"); XCTAssertEqual(out.firstIndex(of: quietly), Int(rate * half))
        line.play(false); _ = pass([click]); line.play(true); XCTAssertNil(pass(silence(1)).left.firstIndex { $0 != 0 }, "nor after a while of listening")
    }
    func testItSaysWhetherSoundArrives() {
        line = DelayLine(rate: rate, seconds: half); line.play(true); _ = pass(silence(1)); XCTAssertEqual(line.heard, 0); XCTAssertGreaterThan(line.turns, 0)
        _ = pass([click]); XCTAssertEqual(line.heard, 1)
    }
}

final class DelayWordsTests: XCTestCase {
    private let sat = Choice(speaker: speaker.name, screen: tv.name)
    func testTheMenuSaysThatTheSoundComesLater() {
        let now = Situation(outputs: [headphones, tv], currentID: headphones.id, choice: sat), lines = soundLines(now, shows: .same, delay: half)
        XCTAssertEqual(lines.filter(\.isOn).map(\.title), [headphones.name + Texts.later(half)]); XCTAssertEqual(lines.filter { $0.title.contains(Texts.seconds(half)) }.count, 1, "only the one that plays")
        XCTAssertEqual(soundLines(now, shows: .same).filter(\.isOn).map(\.title), [headphones.name])
        XCTAssertEqual(lines.map(\.goal), soundLines(now, shows: .same).map(\.goal), "a click does the same")
    }
    func testTheSliderSaysWhyItIsGrey() {
        let offers: [DelayOffer] = [.offered(headphones.name), .airPlay(speaker.name), .screen, .tooManyChannels(headphones.name), .nothing]
        XCTAssertEqual(Set(offers.map { Texts.delayExplained($0, isPossible: true) }).count, offers.count); XCTAssertEqual(Set(offers.map { Texts.delayExplained($0, isPossible: false) }).count, 1)
        XCTAssertEqual(Texts.delay(0), Texts.off); XCTAssertEqual(Texts.delay(half), "0.50 s")
    }
}
