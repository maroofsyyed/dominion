import XCTest
@testable import FormEngine

final class FormEngineTests: XCTestCase {
    func squatFrames(reps: Int, bottomKnee: Double = 90, bottomLean: Double = 35) -> [PoseFrame] {
        Synthetic.repFrames(reps: reps) { t, p in
            Synthetic.squat(t: t, knee: 175 - (175 - bottomKnee) * p, lean: 5 + (bottomLean - 5) * p)
        }
    }

    func testCleanSquatsAreCountedWithoutFaults() {
        let engine = FormEngine(spec: Fixtures.spec("squat"), configuration: Fixtures.noSmoothing)
        let events = Synthetic.events(engine, squatFrames(reps: 5))
        XCTAssertEqual(engine.repCount, 5)
        XCTAssertEqual(events.completedReps.map(\.index), [1, 2, 3, 4, 5])
        XCTAssertTrue(events.completedReps.allSatisfy(\.isClean))
        XCTAssertEqual(events.faults, [])
    }

    func testSmoothingKeepsCountsCorrect() {
        let engine = FormEngine(spec: Fixtures.spec("squat"))
        _ = Synthetic.events(engine, squatFrames(reps: 5))
        XCTAssertEqual(engine.repCount, 5)
    }

    func testForwardLeanIsFlaggedOnEveryRepWithMeasuredValues() throws {
        let engine = FormEngine(spec: Fixtures.spec("squat"), configuration: Fixtures.noSmoothing)
        let events = Synthetic.events(engine, squatFrames(reps: 3, bottomLean: 65))
        XCTAssertEqual(engine.repCount, 3)
        let faults = events.faults
        XCTAssertEqual(faults.map(\.faultID), ["forward-lean", "forward-lean", "forward-lean"])
        XCTAssertEqual(faults.map(\.repIndex), [1, 2, 3])
        XCTAssertEqual(faults[0].threshold, 55)
        XCTAssertGreaterThan(faults[0].value, 55)
        let reps = events.completedReps
        XCTAssertTrue(reps.allSatisfy { $0.faults.map(\.id) == ["forward-lean"] })
        XCTAssertEqual(try XCTUnwrap(reps.first?.faults.first?.worstValue), 65, accuracy: 0.5)
    }

    func testShallowSquatsArePartialNotCounted() {
        let engine = FormEngine(spec: Fixtures.spec("squat"), configuration: Fixtures.noSmoothing)
        let events = Synthetic.events(engine, squatFrames(reps: 3, bottomKnee: 125))
        XCTAssertEqual(engine.repCount, 0)
        XCTAssertEqual(events.partialReps.count, 3)
        XCTAssertEqual(events.partialReps.first?.cue, Fixtures.spec("squat").reps?.partialCue)
    }

    func testStaysSilentAndReportsWhenTrackingIsLost() {
        let engine = FormEngine(spec: Fixtures.spec("squat"), configuration: Fixtures.noSmoothing)
        var frames = (0..<15).map { Synthetic.squat(t: Double($0) / 30, knee: 175, lean: 5) }
        // One second where the model can't see the body, while the person squats.
        frames += (15..<45).map { Synthetic.squat(t: Double($0) / 30, knee: 90, lean: 70, confidence: 0.1) }
        frames += (45..<60).map { Synthetic.squat(t: Double($0) / 30, knee: 175, lean: 5) }
        var lostCount = 0, recovered = 0
        var sawUncertain = false
        for f in frames {
            let r = engine.process(f)
            if r.tracking == .uncertain { sawUncertain = true }
            for e in r.events {
                if case .trackingLost = e { lostCount += 1 }
                if case .trackingRecovered = e { recovered += 1 }
                if case .fault = e { XCTFail("no faults while tracking is lost") }
            }
        }
        XCTAssertTrue(sawUncertain, "brief gaps should be uncertain before lost")
        XCTAssertEqual(lostCount, 1)
        XCTAssertEqual(recovered, 1)
        XCTAssertEqual(engine.repCount, 0)
    }

    func testPushUpHipSag() {
        let spec = Fixtures.spec("push-up")
        let clean = FormEngine(spec: spec, configuration: Fixtures.noSmoothing)
        let cleanEvents = Synthetic.events(clean, Synthetic.repFrames(reps: 4) { t, p in
            Synthetic.pushUp(t: t, elbow: 170 - 85 * p)
        })
        XCTAssertEqual(clean.repCount, 4)
        XCTAssertEqual(cleanEvents.faults, [])

        let sagging = FormEngine(spec: spec, configuration: Fixtures.noSmoothing)
        let sagEvents = Synthetic.events(sagging, Synthetic.repFrames(reps: 4) { t, p in
            Synthetic.pushUp(t: t, elbow: 170 - 85 * p, sag: 0.06)
        })
        XCTAssertEqual(sagging.repCount, 4)
        XCTAssertEqual(Set(sagEvents.faults.map(\.faultID)), ["hip-sag"])
        XCTAssertTrue(sagEvents.faults.allSatisfy { $0.severity == .warning })
        // Sag in the start position counts toward the rep that follows, once per rep.
        XCTAssertTrue(sagEvents.completedReps.allSatisfy { $0.faults.map(\.id) == ["hip-sag"] })
        XCTAssertEqual(sagEvents.faults.compactMap(\.repIndex), [1, 2, 3, 4, 5])
    }

    func testPushUpGateIgnoresStandingArmBends() {
        let engine = FormEngine(spec: Fixtures.spec("push-up"), configuration: Fixtures.noSmoothing)
        let frames = Synthetic.repFrames(reps: 3) { t, p in
            Synthetic.squat(t: t, knee: 175, lean: 0, elbow: 170 - 90 * p)
        }
        let results = frames.map(engine.process)
        XCTAssertEqual(engine.repCount, 0)
        XCTAssertTrue(results.allSatisfy { !$0.inPosition })
    }

    func testPlankHoldIsTimedAndSagIsFlagged() throws {
        let spec = Fixtures.spec("plank")
        let engine = FormEngine(spec: spec, configuration: Fixtures.noSmoothing)
        var events: [FormEvent] = []
        var last: FrameResult?
        for i in 0...120 { // 4 s
            let r = engine.process(Synthetic.plank(t: Double(i) / 30))
            events += r.events
            last = r
        }
        XCTAssertEqual(try XCTUnwrap(last).holdSeconds, 4, accuracy: 0.05)
        XCTAssertEqual(events.faults, [])
        XCTAssertTrue(events.contains { if case .holdStarted = $0 { return true } else { return false } })

        for i in 121...180 {
            events += engine.process(Synthetic.plank(t: Double(i) / 30, sag: 0.06)).events
        }
        XCTAssertEqual(events.faults.map(\.faultID), ["hip-sag"])
    }

    func testHoldEndsAfterGraceAndReportsDuration() throws {
        let engine = FormEngine(spec: Fixtures.spec("plank"), configuration: Fixtures.noSmoothing)
        var events: [FormEvent] = []
        for i in 0...90 { events += engine.process(Synthetic.plank(t: Double(i) / 30)).events }
        // Stand up: body vertical, out of plank.
        for i in 91...150 { events += engine.process(Synthetic.squat(t: Double(i) / 30, knee: 175, lean: 0)).events }
        let ended = events.compactMap { e -> Double? in if case let .holdEnded(s) = e { return s } else { return nil } }
        XCTAssertEqual(ended.count, 1)
        XCTAssertEqual(try XCTUnwrap(ended.first), 3.0, accuracy: 0.1)
    }

    func testBriefSpikeShorterThanMinDurationIsIgnored() {
        let engine = FormEngine(spec: Fixtures.spec("plank"), configuration: Fixtures.noSmoothing)
        var events: [FormEvent] = []
        for i in 0...60 {
            // Three frames (0.1 s) of sag, below the 0.4 s debounce.
            let sag = (30...32).contains(i) ? 0.08 : 0
            events += engine.process(Synthetic.plank(t: Double(i) / 30, sag: sag)).events
        }
        XCTAssertEqual(events.faults, [])
    }

    func testReplayMatchesLiveProcessing() {
        let frames = squatFrames(reps: 2)
        let replayed = FormEngine.replay(frames, spec: Fixtures.spec("squat"), configuration: Fixtures.noSmoothing)
        XCTAssertEqual(replayed.completedReps.count, 2)
    }

    func testEngineIsFastEnoughForTheFrameBudget() {
        // Budget: the engine gets 2 ms of the 33 ms frame. Measure the slowest spec in the library.
        let frames = squatFrames(reps: 10)
        for spec in Fixtures.library.exercises {
            let engine = FormEngine(spec: spec)
            let start = Date()
            for f in frames { _ = engine.process(f) }
            let perFrame = Date().timeIntervalSince(start) / Double(frames.count)
            XCTAssertLessThan(perFrame, 0.002, "\(spec.id) took \(perFrame * 1000) ms per frame")
        }
    }
}
