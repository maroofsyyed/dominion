import XCTest
@testable import FormEngine

final class RepCounterTests: XCTestCase {
    let squatLike = RepSpec(metric: "knee", start: 155, peak: 100, minDuration: 0.4)

    func run(_ counter: inout RepCounter, _ values: [Double], fps: Double = 30) -> [RepCounter.Event] {
        var events: [RepCounter.Event] = []
        for (i, v) in values.enumerated() {
            if let e = counter.update(value: v, at: Double(i) / fps) { events.append(e) }
        }
        return events
    }

    func sweep(from a: Double, to b: Double, frames: Int) -> [Double] {
        (0...frames).map { a + (b - a) * Double($0) / Double(frames) }
    }

    func rep(top: Double = 175, bottom: Double = 90) -> [Double] {
        Array(repeating: top, count: 10) + sweep(from: top, to: bottom, frames: 30) + sweep(from: bottom, to: top, frames: 30)
    }

    func testCountsFullReps() {
        var c = RepCounter(spec: squatLike)
        let events = run(&c, rep() + rep() + rep() + [175])
        XCTAssertEqual(c.count, 3)
        XCTAssertEqual(events.filter { if case .completed = $0 { return true } else { return false } }.count, 3)
    }

    func testDoesNotCountUntilStartPositionSeen() {
        var c = RepCounter(spec: squatLike)
        // Starts already squatting: the first ascent is setup, not a rep.
        _ = run(&c, sweep(from: 90, to: 175, frames: 30))
        XCTAssertEqual(c.count, 0)
        XCTAssertEqual(c.phase, .start)
    }

    func testShallowRepIsReportedAsPartial() {
        var c = RepCounter(spec: squatLike)
        let events = run(&c, rep(bottom: 125) + [175])
        XCTAssertEqual(c.count, 0)
        guard case let .partial(progress, extreme)? = events.last else { return XCTFail("expected partial, got \(events)") }
        XCTAssertEqual(progress, (125 - 155) / (100 - 155.0), accuracy: 0.02)
        XCTAssertEqual(extreme, 125, accuracy: 0.5)
    }

    func testSmallWobblesAreIgnored() {
        var c = RepCounter(spec: squatLike)
        let wobble = (0..<120).map { 172 + 6 * sin(Double($0) / 3) }
        let events = run(&c, [175] + wobble)
        XCTAssertEqual(events, [])
        XCTAssertEqual(c.count, 0)
    }

    func testBouncingAtTheBottomIsOneRep() {
        var c = RepCounter(spec: squatLike)
        let bounce = sweep(from: 90, to: 105, frames: 5) + sweep(from: 105, to: 90, frames: 5)
        let values = [175.0] + sweep(from: 175, to: 90, frames: 30) + bounce + bounce + sweep(from: 90, to: 175, frames: 30)
        _ = run(&c, values)
        XCTAssertEqual(c.count, 1)
    }

    func testIncreasingMetricWorks() {
        // Glute bridge: hip angle rises from 135 to 175.
        var c = RepCounter(spec: RepSpec(metric: "hip", start: 140, peak: 165))
        let values = [135.0] + sweep(from: 135, to: 175, frames: 30) + sweep(from: 175, to: 135, frames: 30)
        _ = run(&c, values + values)
        XCTAssertEqual(c.count, 2)
    }

    func testTooFastRepsAreRejected() {
        var c = RepCounter(spec: RepSpec(metric: "knee", start: 155, peak: 100, minDuration: 0.5))
        // A 0.2 s "rep" is a tracking glitch, not a squat.
        let values = [175.0] + sweep(from: 175, to: 90, frames: 3) + sweep(from: 90, to: 175, frames: 3)
        _ = run(&c, values)
        XCTAssertEqual(c.count, 0)
    }

    func testRepDurationAndTimeToPeak() {
        var c = RepCounter(spec: squatLike)
        let events = run(&c, rep() + [175])
        guard case let .completed(duration, toPeak, extreme)? = events.last else { return XCTFail() }
        // Timed from the last frame at the start threshold (155) to the first frame back at it.
        XCTAssertEqual(duration, 47.0 / 30, accuracy: 0.05)
        XCTAssertEqual(toPeak, 20.0 / 30, accuracy: 0.05)
        XCTAssertEqual(extreme, 90, accuracy: 0.01)
    }
}
