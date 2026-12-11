import FormEngine
import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// End-of-set spoken review. Uses Apple's on-device foundation model (iOS 26+) to phrase the set's
/// measured facts; falls back to deterministic template feedback when the model is unavailable or
/// misses the latency budget. The model never sees pixels, only `CoachPrompt` facts.
@MainActor
final class SetReviewer {
    struct Review: Equatable {
        enum Source { case model, template }
        var text: String
        var source: Source
    }

    /// From docs/ARCHITECTURE.md: first spoken word within 1.5 s of the set ending. Generation gets
    /// 1.2 s so speech start-up still fits.
    var budget: Duration = .milliseconds(1200)

    private var prepared: AnyObject?

    init() {
        prepareSession()
    }

    var isModelAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability { return true }
        }
        #endif
        return false
    }

    func review(_ summary: SetSummary, exercise: ExerciseSpec, setNumber: Int, previous: SetSummary?,
                progress: SessionProgress = .empty, plan: SessionPlan? = nil) async -> Review {
        let template = Review(text: summary.templateFeedback(), source: .template)
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), let session = prepared as? LanguageModelSession {
            prepared = nil
            defer { prepareSession() }
            let prompt = CoachPrompt.setReview(summary, exercise: exercise, setNumber: setNumber, previous: previous,
                                               progress: progress, plan: plan)
            let budget = self.budget
            let text: String? = await withTaskGroup(of: String?.self) { group in
                // Two short sentences fit well under 80 tokens; the cap bounds latency and heat.
                let options = GenerationOptions(maximumResponseTokens: 80)
                group.addTask { try? await session.respond(to: prompt, options: options).content }
                group.addTask {
                    try? await Task.sleep(for: budget)
                    return nil
                }
                let first = await group.next() ?? nil
                group.cancelAll()
                return first
            }
            if let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
                return Review(text: text, source: .model)
            }
        }
        #endif
        return template
    }

    /// A fresh, prewarmed session per set keeps the context small and the first token fast.
    private func prepareSession() {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), isModelAvailable {
            let session = LanguageModelSession(instructions: CoachPrompt.instructions)
            session.prewarm(promptPrefix: nil)
            prepared = session
        }
        #endif
    }
}
