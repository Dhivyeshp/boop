import BoopCore
import SwiftUI

/// The day at a glance: the date, what is planned, and what is due.
struct TodayView: View {
    @Environment(\.accent) private var accent
    @ObservedObject var calendar: CalendarMonitor
    let isVisible: Bool
    let askForEvents: () -> Void
    let askForTasks: () -> Void

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            HStack(alignment: .top, spacing: 14) {
                date(timeline.date)
                column { events(timeline.date) }
                column { tasks }
            }
        }
    }

    private func date(_ now: Date) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(now.formatted(.dateTime.weekday(.wide))).font(.system(size: 11, weight: .semibold)).foregroundStyle(accent)
            Text(now.formatted(.dateTime.day())).font(.system(size: 40, weight: .semibold, design: .rounded)).frame(height: 44)
            if calendar.readsEvents {
                Text(calendar.agenda.summary(at: now)).font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .frame(width: 92, alignment: .leading)
        .frame(maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func column<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .font(.system(size: 11))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(9)
            .background(GlassPane(shape: RoundedRectangle(cornerRadius: 14, style: .continuous), strength: 0.6))
    }

    @ViewBuilder private func events(_ now: Date) -> some View {
        let agenda = calendar.agenda, left = agenda.left(at: now)
        if !calendar.readsEvents {
            offer("Show today's events", askForEvents)
        } else if left.isEmpty && agenda.allDay.isEmpty {
            quiet("calendar", "Nothing more today")
        } else {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(agenda.allDay.enumerated()), id: \.offset) { _, event in
                        Text(event.title).fontWeight(.medium).foregroundStyle(.secondary).lineLimit(1)
                    }
                    ForEach(Array(left.enumerated()), id: \.offset) { _, event in
                        HStack(spacing: 6) {
                            Text(event.start <= now ? "Now" : event.start.formatted(date: .omitted, time: .shortened))
                                .foregroundStyle(event.start <= now ? accent : Color.secondary).monospacedDigit()
                                .lineLimit(1).fixedSize()
                            Text(event.title).fontWeight(.medium).lineLimit(1)
                            Spacer(minLength: 0)
                            JoinButton(event: event, now: now)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private var tasks: some View {
        if !calendar.readsTasks {
            offer("Show what is due", askForTasks)
        } else if calendar.tasks.isEmpty {
            quiet("checkmark.circle", "Nothing due")
        } else {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(calendar.tasks) { task in
                        Button { calendar.toggle(task) } label: {
                            HStack(spacing: 6) {
                                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle").foregroundStyle(task.isDone ? accent : Color.secondary)
                                Text(task.title).fontWeight(.medium).strikethrough(task.isDone).foregroundStyle(task.isDone ? Color.secondary : Color.white).lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(task.title)
                        .accessibilityValue(task.isDone ? "Done" : "Not done")
                    }
                }
            }
        }
    }

    private func offer(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 11, weight: .semibold)).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func quiet(_ symbol: String, _ text: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: symbol).font(.system(size: 17))
            Text(text)
        }
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Opens the video call, from ten minutes before it starts.
struct JoinButton: View {
    let event: UpcomingEvent
    let now: Date
    @Environment(\.openURL) private var open

    var body: some View {
        if let call = event.call, event.isJoinable(at: now) {
            Button { open(call) } label: {
                Text("Join").font(.system(size: 10, weight: .semibold)).foregroundStyle(.black)
                    .padding(.horizontal, 8).frame(height: 17).background(Capsule().fill(.white)).contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .help(call.host ?? "")
            .accessibilityLabel("Join \(event.title)")
        }
    }
}
