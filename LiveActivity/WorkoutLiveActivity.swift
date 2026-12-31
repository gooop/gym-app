import ActivityKit
import SwiftUI
import WidgetKit

@main
struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivity.self) { context in
            HStack(spacing: 12) {
                Icon(state: context.state)
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.state.name).lineLimit(1)
                    if let setLabel = context.state.setLabel {
                        Text(setLabel).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Value(state: context.state).frame(maxWidth: 90, alignment: .trailing)
            }
            .font(.title2.weight(.semibold))
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Icon(state: context.state).font(.title)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Value(state: context.state).font(.title).frame(maxWidth: 90, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.name).font(.headline).lineLimit(1)
                }
            } compactLeading: {
                Icon(state: context.state)
            } compactTrailing: {
                Value(state: context.state).frame(maxWidth: 44) // timer text takes all the width it can get
            } minimal: {
                Icon(state: context.state)
            }
        }
    }
}

private func color(for state: WorkoutActivity.ContentState) -> Color {
    state.isRest ? .green : .orange
}

private struct Icon: View {
    let state: WorkoutActivity.ContentState

    var body: some View {
        Image(systemName: state.timer == nil ? "dumbbell.fill" : "timer")
            .foregroundStyle(color(for: state))
            .accessibilityLabel(state.name)
    }
}

private struct Value: View {
    let state: WorkoutActivity.ContentState

    var body: some View {
        Group {
            if let timer = state.timer {
                Text(timerInterval: timer)
            } else {
                Text("×\(state.reps)").accessibilityLabel("\(state.reps) reps")
            }
        }
        .monospacedDigit().multilineTextAlignment(.trailing).lineLimit(1)
        .foregroundStyle(color(for: state))
    }
}
