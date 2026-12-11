import Foundation

/// Pre-workout screening and between-set pain check-ins. Dominion is a fitness coach, not a medical
/// device: these questions decide whether to suggest checking with a professional first and when to
/// stop an exercise. They never diagnose.
public enum SafetyGuard {
    public struct Question: Sendable, Equatable, Identifiable {
        public var id: String
        public var text: String
    }

    /// Asked once at onboarding and again if answers may have changed. Modelled on the widely used
    /// physical-activity readiness questionnaire format, in our own words.
    public static let screeningQuestions: [Question] = [
        Question(id: "heart", text: "Has a doctor ever said you have a heart condition or high blood pressure?"),
        Question(id: "chest-pain", text: "Do you feel pain in your chest at rest, in daily activities, or when you exercise?"),
        Question(id: "dizziness", text: "Do you lose balance because of dizziness, or have you lost consciousness in the last year?"),
        Question(id: "joint", text: "Do you have a bone, joint or soft-tissue problem that exercise could make worse?"),
        Question(id: "injury", text: "Are you recovering from an injury or surgery?"),
        Question(id: "pregnancy", text: "Are you pregnant or have you given birth in the last six months?"),
        Question(id: "other", text: "Is there any other reason you've been told to limit physical activity?"),
    ]

    public enum ScreeningOutcome: Sendable, Equatable {
        case clear
        /// Suggest checking with a healthcare professional before training. The person may still
        /// choose to continue; the app records that they acknowledged it.
        case checkWithProfessional(questionIDs: [String])
    }

    public static func screen(_ answers: [String: Bool]) -> ScreeningOutcome {
        let flagged = screeningQuestions.map(\.id).filter { answers[$0] == true }
        return flagged.isEmpty ? .clear : .checkWithProfessional(questionIDs: flagged)
    }

    public static let screeningAdvice =
        "Based on your answers, check with a doctor or physiotherapist before starting a new exercise routine. Dominion coaches technique; it can't assess medical conditions."

    /// Asked after each set: "How did that feel?"
    public enum PainResponse: String, Sendable, CaseIterable {
        case fine
        /// Muscle effort or mild discomfort that fades.
        case discomfort
        /// Sharp, joint or lingering pain.
        case pain
    }

    public enum PainAction: Sendable, Equatable {
        case carryOn
        case easeOff(message: String)
        case stop(message: String)
    }

    public static func checkIn(_ response: PainResponse, exercise: ExerciseSpec) -> PainAction {
        switch response {
        case .fine:
            return .carryOn
        case .discomfort:
            return .easeOff(message: "Ease off on the next set: fewer reps or a smaller range. If it turns into pain, stop.")
        case .pain:
            return .stop(message: "Let's stop \(exercise.name.lowercased()) for today. Pain is a signal to rest. If it doesn't settle, see a healthcare professional.")
        }
    }
}

/// The person's screening answers, stored on the device. Kept so the app asks only once and can
/// show what was answered; never sent anywhere.
public struct ScreeningRecord: Codable, Sendable, Equatable {
    public var answers: [String: Bool]
    public var date: Date
    /// True when the person saw the "check with a professional" advice and chose to continue.
    public var acknowledgedAdvice: Bool

    public init(answers: [String: Bool], date: Date = Date(), acknowledgedAdvice: Bool = false) {
        self.answers = answers
        self.date = date
        self.acknowledgedAdvice = acknowledgedAdvice
    }

    public var outcome: SafetyGuard.ScreeningOutcome { SafetyGuard.screen(answers) }

    /// Every question answered, and advice acknowledged if any answer was yes.
    public var isComplete: Bool {
        guard SafetyGuard.screeningQuestions.allSatisfy({ answers[$0.id] != nil }) else { return false }
        if case .checkWithProfessional = outcome { return acknowledgedAdvice }
        return true
    }
}
