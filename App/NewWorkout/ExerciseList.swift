import SwiftUI

/// The added exercises: hold and drag to reorder, the pencil to edit.
struct ExerciseList: View {
    @Binding var form: Form
    @State private var tickHeight = 0.0 // drag height of the last reorder haptic

    var body: some View {
        ScrollView {
            VStack(spacing: rowSpacing) {
                ForEach(form.items) { exercise in
                    ExerciseRow(exercise: exercise) { form.edit(exercise) }
                    .fade(at: form.items.firstIndex { $0.id == exercise.id } ?? 0)
                }
                .reorderable() // hold and drag
            }
            .frame(maxWidth: .infinity) // an empty list is not narrow: the buttons over it keep the full width
            .disabled(form.pending != nil) // an edit now would be overwritten by the pending exercise
            .reorderContainer(for: Exercise.self, isEnabled: form.editing == nil) { difference in
                withAnimation { form.items.move(ids: difference.sources, before: difference.destination.position) }
            }
            .onDropSessionUpdated { session in // outside the container: inside, it does not fire, and reorderDestination is nil here
                if session.phase == .entering || abs(session.location.y - tickHeight) >= rowHeight + rowSpacing { // one row passed
                    tickHeight = session.location.y
                }
            }
            .sensoryFeedback(.selection, trigger: tickHeight) // a tick on lift, then one for each row passed
            .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 110) // room to scroll the last card above the buttons
        }
        .scrollIndicators(.hidden)
    }
}

struct ExerciseRow: View {
    let exercise: Exercise
    let edit: () -> Void

    var detail: String {
        var parts = [exercise.timeSecs > 0 ? spoken(exercise.timeSecs) : "\(exercise.reps) reps",
                        "\(exercise.sets) \(exercise.sets == 1 ? "set" : "sets")"]
        if exercise.restSecs > 0 {
            parts.append("rest \(spoken(exercise.restSecs))")
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "line.3.horizontal").font(.system(size: 18)).foregroundStyle(.secondary).frame(width: 28)
            RowText(title: exercise.name, detail: detail)
            Spacer(minLength: 0)
            CircleButton(icon: "pencil", label: "Edit \(exercise.name)", size: 44, action: edit)
        }
        .padding(.leading, 18).padding(.trailing, 14).rowCard()
    }
}

extension Array where Element: Identifiable {
    /// Moves the elements with `ids` (in that order) in front of `before`, or to the end.
    mutating func move(ids: [Element.ID], before: ReorderDifference<Element.ID, ReorderableSingleCollectionIdentifier>.Destination.Position) {
        let moved = ids.compactMap { id in first { $0.id == id } }
        removeAll { element in ids.contains { $0 == element.id } }
        if case .before(let id) = before, let index = firstIndex(where: { $0.id == id }) {
            insert(contentsOf: moved, at: index)
        } else {
            append(contentsOf: moved)
        }
    }
}
