import FormEngine
import SwiftUI

struct ExercisePickerView: View {
    let library: ExerciseLibrary
    @State private var category: ExerciseCategory = .calisthenics
    @State private var selected: ExerciseSpec?
    @State private var latest: [String: SetRecord] = [:]
    @State private var editingAnswers = false
    @State private var historySpec: ExerciseSpec?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    Picker("Category", selection: $category) {
                        Text("Calisthenics").tag(ExerciseCategory.calisthenics)
                        Text("Yoga").tag(ExerciseCategory.yoga)
                    }
                    .pickerStyle(.segmented)

                    LazyVStack(spacing: 12) {
                        ForEach(library.exercises(in: category)) { spec in
                            Button { selected = spec } label: { ExerciseRow(spec: spec, last: latest[spec.id]) }
                                .buttonStyle(.plain)
                                .overlay(alignment: .trailing) {
                                    if latest[spec.id] != nil {
                                        Button { historySpec = spec } label: {
                                            Image(systemName: "chart.line.uptrend.xyaxis")
                                                .font(.body.weight(.semibold))
                                                .foregroundStyle(Theme.accent)
                                                .frame(width: 44, height: 44)
                                                .background(Theme.surfaceRaised, in: Circle())
                                        }
                                        .buttonStyle(.plain)
                                        .padding(.trailing, 36)   // sits left of the chevron
                                        .accessibilityLabel("\(spec.name) progress")
                                    }
                                }
                        }
                    }
                }
                .padding(Theme.padding)
            }
            .background(Theme.background)
            .fullScreenCover(item: $selected, onDismiss: loadHistory) { spec in
                WorkoutView(spec: spec)
            }
            .sheet(isPresented: $editingAnswers) {
                OnboardingView(startAtQuestions: true) { record in
                    AppData.screening = record
                    editingAnswers = false
                }
            }
            .sheet(item: $historySpec) { spec in
                HistoryView(spec: spec)
            }
            .task { loadHistory() }
        }
    }

    /// One small file read per exercise, off the per-frame path, when the list appears.
    private func loadHistory() {
        var out: [String: SetRecord] = [:]
        for spec in library.exercises {
            if let record = AppData.history.latest(for: spec.id) { out[spec.id] = record }
        }
        latest = out
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Dominion")
                    .font(Theme.display(40))
                Spacer()
                Button { editingAnswers = true } label: {
                    Image(systemName: "heart.text.square")
                        .font(.title3)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Update your health answers")
            }
            Text("Pick a move. Prop your phone up, step back, and I'll coach your form.")
                .font(Theme.body)
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(.top, 12)
    }
}

private struct ExerciseRow: View {
    let spec: ExerciseSpec
    let last: SetRecord?

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: spec.mode == .reps ? "repeat" : "timer")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 44, height: 44)
                .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 3) {
                Text(spec.name).font(Theme.body.weight(.semibold))
                Text(detail).font(Theme.caption).foregroundStyle(Theme.textSecondary)
                if let last {
                    Text(lastLine(last)).font(Theme.caption).foregroundStyle(Theme.accent)
                }
            }
            .padding(.trailing, last == nil ? 0 : 52)   // room for the progress button
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(Theme.textSecondary)
        }
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner))
        .contentShape(Rectangle())
    }

    private func lastLine(_ record: SetRecord) -> String {
        let when = RelativeDateTimeFormatter().localizedString(for: record.date, relativeTo: Date())
        let what = spec.mode == .reps ? "\(record.reps) reps" : "\(Int(record.holdSeconds.rounded())) s hold"
        return "Last: \(what), \(when)"
    }

    private var detail: String {
        let view = spec.cameraView == .side ? "Side view" : spec.cameraView == .front ? "Front view" : "Any view"
        let mode = spec.mode == .reps ? "Reps" : "Hold \(Int(spec.hold?.targetSeconds ?? 30)) s"
        return "\(mode) · \(view) · \(spec.faults.count) form checks"
    }
}
