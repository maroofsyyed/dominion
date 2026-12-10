import FormEngine
import SwiftUI

struct ExercisePickerView: View {
    let library: ExerciseLibrary
    @State private var category: ExerciseCategory = .calisthenics
    @State private var selected: ExerciseSpec?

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
                            Button { selected = spec } label: { ExerciseRow(spec: spec) }
                                .buttonStyle(.plain)
                        }
                    }
                }
                .padding(Theme.padding)
            }
            .background(Theme.background)
            .fullScreenCover(item: $selected) { spec in
                WorkoutView(spec: spec)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Dominion")
                .font(Theme.display(40))
            Text("Pick a move. Prop your phone up, step back, and I'll coach your form.")
                .font(Theme.body)
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(.top, 12)
    }
}

private struct ExerciseRow: View {
    let spec: ExerciseSpec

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
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(Theme.textSecondary)
        }
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner))
        .contentShape(Rectangle())
    }

    private var detail: String {
        let view = spec.cameraView == .side ? "Side view" : spec.cameraView == .front ? "Front view" : "Any view"
        let mode = spec.mode == .reps ? "Reps" : "Hold \(Int(spec.hold?.targetSeconds ?? 30)) s"
        return "\(mode) · \(view) · \(spec.faults.count) form checks"
    }
}
