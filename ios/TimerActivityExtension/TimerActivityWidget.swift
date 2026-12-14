import ActivityKit
import SwiftUI
import WidgetKit

// MARK: - Activity Attributes

struct TimerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var categoryName: String
        var startTime: Date
    }
}

// MARK: - Lock Screen View

@available(iOS 16.1, *)
struct LockScreenView: View {
    let context: ActivityViewContext<TimerActivityAttributes>

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: "timer")
                .font(.title2)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(context.state.categoryName)
                    .font(.headline)
                Text(
                    timerInterval: context.state.startTime...Date.distantFuture,
                    countsDown: false
                )
                .font(.title.monospacedDigit().weight(.light))
            }
            Spacer()
        }
        .padding(16)
    }
}

// MARK: - Widget

@available(iOS 16.2, *)
struct TimerActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            LockScreenView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "timer").foregroundStyle(.orange)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(
                        timerInterval: context.state.startTime...Date.distantFuture,
                        countsDown: false
                    )
                    .font(.caption.monospacedDigit())
                    .frame(maxWidth: 60)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.categoryName).font(.headline)
                }
            } compactLeading: {
                Image(systemName: "timer").foregroundStyle(.orange)
            } compactTrailing: {
                Text(
                    timerInterval: context.state.startTime...Date.distantFuture,
                    countsDown: false
                )
                .font(.caption.monospacedDigit())
                .frame(maxWidth: 48)
            } minimal: {
                Image(systemName: "timer").foregroundStyle(.orange)
            }
        }
    }
}

// MARK: - Bundle Entry Point

@main
struct TimerActivityBundle: WidgetBundle {
    var body: some Widget {
        if #available(iOS 16.2, *) {
            TimerActivityWidget()
        }
    }
}
