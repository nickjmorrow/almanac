import AlmanacKit
import SharedUI
import SwiftUI
import WidgetKit

// The widgets sit in SharedUI's WidgetFrame, which draws the element's ground, the frame and the element's sign. What's here is
// the content under it: the event timeline in the plate's inks (PlateInk), its type a drawing's, not a text role.

enum Plate {
    /// Almanac's widgets are water: the frame's ring, sign and ground.
    static let element = PlateElement.water

    static func serif(_ size: CGFloat, italic: Bool = false) -> Font {
        let font = Font.drawing(size: size, design: .serif)
        return italic ? font.italic() : font
    }
}

/// The section label under the eyebrow: small italic muted serif.
struct SectionLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(Plate.serif(13, italic: true))
            .foregroundStyle(PlateInk.muted)
            .lineLimit(1)
    }
}

/// A brass hairline down the left ending in a small hollow triangle, with events hanging off it.
struct EventTimeline: View {
    /// Lines below the section label (the heading's own day label already left out).
    let lines: [WidgetContent.Line]
    /// Every upcoming event on the heading's day, shown or not; those left out are counted in "and N more".
    var firstDayCount = 0
    var emptyText = "Nothing coming up"

    /// Center of the line from the timeline's left edge (x 28 in the mockup, text column at 20).
    static let lineX: CGFloat = 8

    var body: some View {
        ZStack(alignment: .topLeading) {
            spine
            if lines.isEmpty {
                Text(emptyText)
                    .font(Plate.serif(11, italic: true))
                    .foregroundStyle(PlateInk.muted)
                    .lineLimit(1)
                    .padding(.leading, 18)
                    .padding(.top, 9)
            } else {
                FittingStack(spacing: 2, firstDayCount: firstDayCount) {
                    ForEach(lines, id: \.self) { line in
                        switch line {
                        case .day(let label):
                            DayDivider(text: label).layoutValue(key: IsDayLabel.self, value: true)
                        case .event(let row):
                            EventNode(row: row).layoutValue(key: IsFirstDayEvent.self, value: firstDayRows.contains(row))
                        }
                    }
                    // One "and N more" per count the stack can leave out; it shows the one that matches.
                    ForEach(moreCounts, id: \.self) { count in
                        MoreLine(count: count).layoutValue(key: MoreCount.self, value: count)
                    }
                }
                .padding(.top, 2)
            }
        }
    }

    /// The heading day's events: every line before the first day label.
    private var firstDayRows: Set<WidgetContent.Row> {
        let firstLabel = lines.firstIndex { if case .day = $0 { true } else { false } } ?? lines.endIndex
        return Set(lines[..<firstLabel].compactMap { if case .event(let row) = $0 { row } else { nil } })
    }

    /// The counts "and N more" can show: the day's events past those in `lines`, up to all but the first.
    private var moreCounts: [Int] {
        let fewest = max(firstDayCount - firstDayRows.count, 1)
        return fewest < firstDayCount ? Array(fewest..<firstDayCount) : []
    }

    private var spine: some View {
        GeometryReader { geo in
            let x = Self.lineX
            let bottom = geo.size.height - 6
            ZStack {
                Path { path in
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: bottom))
                }
                .stroke(PlateInk.brass, lineWidth: 0.8)
                Path { path in
                    path.move(to: CGPoint(x: x, y: bottom))
                    path.addLine(to: CGPoint(x: x - 4, y: bottom + 6))
                    path.addLine(to: CGPoint(x: x + 4, y: bottom + 6))
                    path.closeSubpath()
                }
                .stroke(PlateInk.brass, style: StrokeStyle(lineWidth: 0.8, lineJoin: .miter))
            }
        }
    }
}

/// One event: a node on the line, the start time in brass serif and the title under it in bone sans.
private struct EventNode: View {
    let row: WidgetContent.Row
    @Environment(\.widgetRenderingMode) private var mode

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            ZStack {
                // The ground hides the line behind the node; on a tinted home screen there's no ground and a fill
                // would draw as a solid disc, so the node stays hollow there.
                Circle().fill(mode == .fullColor ? Plate.element.ground.color : .clear)
                Circle().stroke(PlateInk.brass, lineWidth: 1)
                Circle().fill(PlateInk.brass).frame(width: 2, height: 2)
            }
            .frame(width: 6, height: 6)
            .frame(width: EventTimeline.lineX * 2)
            // The node sits 2pt below the time's baseline, between the time and the title.
            .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] - 2 }
            VStack(alignment: .leading, spacing: -1) {
                time
                    .foregroundStyle(PlateInk.brass)
                    .lineLimit(1)
                // No line limit: the stack gives the title the height it can spare, and it ends in "…" there.
                Text(row.title)
                    .font(.drawing(size: 10.5))
                    .foregroundStyle(PlateInk.bone)
            }
            .truncationMode(.tail)
        }
    }
}

extension EventNode {
    /// "11:00" in the serif with a smaller "AM" after it, so the column stays as compact as the mockup's.
    private var time: Text {
        let parts = row.time.split(whereSeparator: \.isWhitespace)
        let font = Plate.serif(11).monospacedDigit()
        // Only a clock time ("11:00 AM") gets the small suffix; "All day" stays as it is.
        guard parts.count > 1, let clock = parts.first, clock.contains(where: \.isNumber) else {
            return Text(row.time).font(font)
        }
        let suffix = parts.dropFirst().joined(separator: " ")
        return Text("\(String(clock))\u{2009}\(Text(suffix).font(Plate.serif(8)))").font(font)
    }
}

/// A later day's label inside the list: no node, just the italic muted serif beside the line.
private struct DayDivider: View {
    let text: String

    var body: some View {
        Text(text)
            .font(Plate.serif(10.5, italic: true))
            .foregroundStyle(PlateInk.muted)
            .lineLimit(1)
            .padding(.leading, EventTimeline.lineX * 2 + 2)
            .padding(.top, 1)
    }
}

/// "and 2 more" under the last event that fits, beside the line.
private struct MoreLine: View {
    let count: Int

    var body: some View {
        Text("and \(count) more")
            .font(Plate.serif(10, italic: true))
            .foregroundStyle(PlateInk.muted)
            .lineLimit(1)
            .padding(.leading, EventTimeline.lineX * 2 + 2)
    }
}

/// Vertical brass hairline between sections, with a dot at each end.
struct PlateDivider: View {
    var body: some View {
        GeometryReader { geo in
            let x = geo.size.width / 2
            ZStack {
                Path { path in
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: geo.size.height))
                }
                .stroke(PlateInk.brass.opacity(0.6), lineWidth: 0.6)
                Path { path in
                    for y in [0, geo.size.height] {
                        path.addEllipse(in: CGRect(x: x - 1.3, y: y - 1.3, width: 2.6, height: 2.6))
                    }
                }
                .fill(PlateInk.brass)
            }
        }
        .frame(width: 3)
    }
}

extension WidgetContent {
    /// The section label: the first row's day ("Today", "Tomorrow", "Tue, Nov 3").
    var heading: String {
        rows.first?.startsDay ?? "Today"
    }

    /// The lines under the heading, at most `maxEvents` events, without the heading's own day label.
    func timelineLines(maxEvents: Int) -> [Line] {
        var result: [Line] = []
        var events = 0
        for line in lines {
            if case .event = line {
                guard events < maxEvents else { break }
                events += 1
            }
            result.append(line)
        }
        if case .day = result.first { result.removeFirst() }
        // A trailing day label with no event under it says nothing.
        if case .day = result.last { result.removeLast() }
        return result
    }
}

struct IsDayLabel: LayoutValueKey {
    static let defaultValue = false
}

struct IsFirstDayEvent: LayoutValueKey {
    static let defaultValue = false
}

/// On an "and N more" line: its N. Zero on every other line.
struct MoreCount: LayoutValueKey {
    static let defaultValue = 0
}

/// Stacks lines top-down and fills any widget size. First it fits as many lines as it can with each event's title on
/// one line; a day label is only shown when the event under it fits too. When some of the heading day's events are left
/// out, the "and N more" line for that count goes last, and lines come off the end until it fits. Then the height left
/// over goes to the shown titles in order, each wrapping as far as it needs before it ends in "…".
struct FittingStack: Layout {
    var spacing: CGFloat
    /// Every upcoming event on the heading's day, shown or not.
    var firstDayCount = 0

    func sizeThatFits(proposal: ProposedViewSize, subviews _: Subviews, cache _: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        let width = bounds.width
        let lines = subviews.indices.filter { subviews[$0][MoreCount.self] == 0 }
        // Each line at its smallest (a title on one line) and at its full height (the whole title).
        let least = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: 0)).height }
        let full = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        // Whatever the count, the "more" lines all have the same height.
        let moreHeight = subviews.indices.first { subviews[$0][MoreCount.self] > 0 }.map { least[$0] } ?? 0

        // The lines that fit at their smallest, top-down.
        var shown: [Int] = []
        var y = bounds.minY
        for (position, index) in lines.enumerated() {
            var needed = least[index]
            if subviews[index][IsDayLabel.self], position + 1 < lines.count {
                needed += spacing + least[lines[position + 1]]
            }
            guard y + needed <= bounds.maxY else { break }
            shown.append(index)
            y += least[index] + spacing
        }
        func hidden() -> Int { max(firstDayCount - shown.count { subviews[$0][IsFirstDayEvent.self] }, 0) }
        // Room for "and N more" when any of the day's events is left out: take lines off the end, but always keep
        // the first event.
        while hidden() > 0, y + moreHeight > bounds.maxY, shown.count > 1, let last = shown.popLast() {
            y -= least[last] + spacing
            if let label = shown.last, subviews[label][IsDayLabel.self] {
                shown.removeLast()
                y -= least[label] + spacing
            }
        }
        let left = hidden()
        let showsMore = left > 0 && !shown.isEmpty && y + moreHeight <= bounds.maxY

        // The height left over goes to the titles in order: each as many more lines as fit.
        // `y` ends with a gap that only counts when "and N more" follows.
        var spare = bounds.maxY - y - (showsMore ? moreHeight : -spacing)
        var heights: [Int: CGFloat] = [:]
        for index in shown {
            var height = least[index]
            if spare > 0, full[index] > least[index] {
                let offered = min(full[index], least[index] + spare)
                // Never more than offered, so a rounded-up line can't push what's below past the edge.
                let measured = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: offered)).height
                height = min(max(measured, least[index]), offered)
                spare -= height - least[index]
            }
            heights[index] = height
        }

        var top = bounds.minY
        for index in subviews.indices {
            let count = subviews[index][MoreCount.self]
            let height = count == 0 ? heights[index] : (showsMore && count == left ? moreHeight : nil)
            guard let height else {
                // Out of the way; the widget clips it.
                subviews[index].place(at: CGPoint(x: bounds.minX, y: bounds.maxY + 1_000), proposal: .zero)
                continue
            }
            subviews[index].place(at: CGPoint(x: bounds.minX, y: top), proposal: ProposedViewSize(width: width, height: height))
            top += height + spacing
        }
    }
}
