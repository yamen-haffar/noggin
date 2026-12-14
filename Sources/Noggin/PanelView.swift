// The double-tap panel: health + energy bars, today's numbers,
// focus / break buttons, and the weekly report.
import SwiftUI

@MainActor
final class SessionModel: ObservableObject {
    enum Kind { case none, focus, rest }
    @Published var kind: Kind = .none
    @Published var end: Date?

    func remaining() -> String {
        guard let end else { return "0:00" }
        let s = max(0, Int(end.timeIntervalSinceNow.rounded(.up)))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

struct PanelView: View {
    @ObservedObject var stats: StatsStore
    @ObservedObject var session: SessionModel
    let startFocus: () -> Void
    let startBreak: () -> Void
    let endSession: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Noggin").font(.system(size: 16, weight: .semibold, design: .rounded))
                Spacer()
                Text(nowText).font(.system(size: 11)).foregroundColor(.secondary).lineLimit(1)
            }

            Meter(title: "Brain health", value: stats.health,
                  color: stats.health < 30 ? Palette.sickLine : Palette.health)
            Meter(title: "Energy", value: stats.energy, color: Palette.energy)

            HStack(spacing: 0) {
                Figure(label: "Work today", value: formatDuration(stats.today.work), color: Palette.work)
                Figure(label: "Wasted today", value: formatDuration(stats.today.waste), color: Palette.waste)
            }

            sessionRow

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("This week").font(.system(size: 11, weight: .semibold)).foregroundColor(.secondary)
                ForEach(Array(stats.days.suffix(7).reversed())) { day in
                    WeekRow(day: day, scale: weekScale)
                }
            }

            Text("Tracking never leaves this Mac.")
                .font(.system(size: 10)).foregroundColor(.secondary)
        }
        .padding(16)
        .frame(width: 300)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }

    private var nowText: String {
        if stats.paused { return "Tracking paused" }
        switch stats.nowKind {
        case .work: return "Working · \(stats.nowLabel)"
        case .waste: return "Wasting · \(stats.nowLabel)"
        case .idle: return "Away"
        case .neutral: return stats.nowLabel
        }
    }

    private var weekScale: Double {
        max(3600, stats.days.suffix(7).map { $0.work + $0.waste }.max() ?? 0)
    }

    @ViewBuilder private var sessionRow: some View {
        switch session.kind {
        case .none:
            HStack(spacing: 8) {
                Button(action: startFocus) { Label("Focus 25 min", systemImage: "scope") }
                Button(action: startBreak) { Label("Break 5 min", systemImage: "cup.and.saucer") }
            }
            .buttonStyle(.bordered)
        case .focus, .rest:
            HStack {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    Text("\(session.kind == .focus ? "Focus" : "Break") · \(session.remaining()) left")
                        .font(.system(size: 13, weight: .medium, design: .rounded).monospacedDigit())
                }
                Spacer()
                Button("End", action: endSession).buttonStyle(.bordered)
            }
        }
    }
}

struct Meter: View {
    let title: String
    let value: Double
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.system(size: 11, weight: .medium))
                Spacer()
                Text("\(Int(value.rounded()))%").font(.system(size: 11).monospacedDigit()).foregroundColor(.secondary)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.black.opacity(0.07))
                    Capsule().fill(color).frame(width: max(6, g.size.width * value / 100))
                }
            }
            .frame(height: 7)
        }
    }
}

struct Figure: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(size: 18, weight: .semibold, design: .rounded)).foregroundColor(color)
            Text(label).font(.system(size: 10)).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct WeekRow: View {
    let day: DayRecord
    let scale: Double

    var body: some View {
        HStack(spacing: 8) {
            Text(label).font(.system(size: 11)).frame(width: 64, alignment: .leading)
            GeometryReader { g in
                HStack(spacing: 1) {
                    Rectangle().fill(Palette.work).frame(width: max(0, g.size.width * day.work / scale))
                    Rectangle().fill(Palette.waste).frame(width: max(0, g.size.width * day.waste / scale))
                    Spacer(minLength: 0)
                }
            }
            .frame(height: 6)
            .background(Color.black.opacity(0.05))
            .clipShape(Capsule())
            Text("\(formatDuration(day.work)) / \(formatDuration(day.waste))")
                .font(.system(size: 10).monospacedDigit()).foregroundColor(.secondary)
                .frame(width: 84, alignment: .trailing)
        }
    }

    private var label: String {
        if day.date == StatsStore.dayKey() { return "Today" }
        let parse = DateFormatter()
        parse.locale = Locale(identifier: "en_US_POSIX")
        parse.dateFormat = "yyyy-MM-dd"
        guard let date = parse.date(from: day.date) else { return day.date }
        let show = DateFormatter()
        show.dateFormat = "EEE d"
        return show.string(from: date)
    }
}
