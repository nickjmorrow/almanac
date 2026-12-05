import AlmanacKit
import SwiftUI

// The widget is the home-screen plate at a fixed size: its navy, brass and bone are the plate's own palette, which
// SharedUI's Almanac theme doesn't carry yet, and its type is sized to the plate, not to a text role.
// swiftlint:disable shared_ui_color_literal shared_ui_fixed_font_size shared_ui_literal_radius

/// The "engraved plate" home-screen theme shared by the home-screen widgets: tokens, frame and the event timeline.
enum Plate {
    static let ink = Color(red: 0x16 / 255, green: 0x1B / 255, blue: 0x2E / 255)
    static let brass = Color(red: 0xC9 / 255, green: 0xA8 / 255, blue: 0x5C / 255)
    static let bone = Color(red: 0xE8 / 255, green: 0xDC / 255, blue: 0xC0 / 255)
    static let muted = Color(red: 0x8D / 255, green: 0x8A / 255, blue: 0x80 / 255)

    /// Inset of the hairline frame from the widget edge.
    static let inset: CGFloat = 7
    /// Left edge of the text column.
    static let leading: CGFloat = 20

    static func serif(_ size: CGFloat, italic: Bool = false) -> Font {
        let font = Font.system(size: size, weight: .regular, design: .serif)
        return italic ? font.italic() : font
    }
}

/// Brass hairline rounded rectangle inset 7pt, with a dot on each side 23pt from the top and bottom.
struct PlateFrame: View {
    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .inset(by: Plate.inset)
                    .stroke(Plate.brass, lineWidth: 0.6)
                    .opacity(0.55)
                Path { path in
                    for x in [Plate.inset, size.width - Plate.inset] {
                        for y in [23, size.height - 23] {
                            path.addEllipse(in: CGRect(x: x - 1.3, y: y - 1.3, width: 2.6, height: 2.6))
                        }
                    }
                }
                .fill(Plate.brass)
            }
        }
    }
}

/// Small-caps label: system sans 8.5pt, uppercase, tracked, brass.
struct Eyebrow<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 4) { content }
            .font(.system(size: 8.5))
            .tracking(1.8)
            .textCase(.uppercase)
            .foregroundStyle(Plate.brass)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }
}

/// The section label under the eyebrow: small italic muted serif.
struct SectionLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(Plate.serif(13, italic: true))
            .foregroundStyle(Plate.muted)
            .lineLimit(1)
    }
}

/// A brass hairline down the left ending in a small hollow triangle, with events hanging off it.
struct EventTimeline: View {
    /// Lines below the section label (the heading's own day label already left out).
    let lines: [WidgetContent.Line]
    var emptyText = "Nothing coming up"

    /// Center of the line from the timeline's left edge (x 28 in the mockup, text column at 20).
    static let lineX: CGFloat = 8

    var body: some View {
        ZStack(alignment: .topLeading) {
            spine
            if lines.isEmpty {
                Text(emptyText)
                    .font(Plate.serif(11, italic: true))
                    .foregroundStyle(Plate.muted)
                    .lineLimit(1)
                    .padding(.leading, 18)
                    .padding(.top, 9)
            } else {
                FittingStack(spacing: 2) {
                    ForEach(lines, id: \.self) { line in
                        switch line {
                        case .day(let label):
                            DayDivider(text: label).layoutValue(key: IsDayLabel.self, value: true)
                        case .event(let row):
                            EventNode(row: row)
                        }
                    }
                }
                .padding(.top, 2)
            }
        }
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
                .stroke(Plate.brass, lineWidth: 0.8)
                Path { path in
                    path.move(to: CGPoint(x: x, y: bottom))
                    path.addLine(to: CGPoint(x: x - 4, y: bottom + 6))
                    path.addLine(to: CGPoint(x: x + 4, y: bottom + 6))
                    path.closeSubpath()
                }
                .stroke(Plate.brass, style: StrokeStyle(lineWidth: 0.8, lineJoin: .miter))
            }
        }
    }
}

/// One event: a node on the line, the start time in brass serif and the title under it in bone sans.
private struct EventNode: View {
    let row: WidgetContent.Row

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            ZStack {
                Circle().fill(Plate.ink)
                Circle().stroke(Plate.brass, lineWidth: 1)
                Circle().fill(Plate.brass).frame(width: 2, height: 2)
            }
            .frame(width: 6, height: 6)
            .frame(width: EventTimeline.lineX * 2)
            // The node sits 2pt below the time's baseline, between the time and the title.
            .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] - 2 }
            VStack(alignment: .leading, spacing: -1) {
                time
                    .foregroundStyle(Plate.brass)
                Text(row.title)
                    .font(.system(size: 10.5))
                    .foregroundStyle(Plate.bone)
            }
            .lineLimit(1)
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
            .foregroundStyle(Plate.muted)
            .lineLimit(1)
            .padding(.leading, EventTimeline.lineX * 2 + 2)
            .padding(.top, 1)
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
                .stroke(Plate.brass.opacity(0.6), lineWidth: 0.6)
                Path { path in
                    for y in [0, geo.size.height] {
                        path.addEllipse(in: CGRect(x: x - 1.3, y: y - 1.3, width: 2.6, height: 2.6))
                    }
                }
                .fill(Plate.brass)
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

/// Stacks lines top-down and leaves out whatever doesn't fully fit, so the list fills any widget size.
/// A day label is only shown when the event under it fits too.
struct FittingStack: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews _: Subviews, cache _: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil)) }
        var y = bounds.minY
        var isFull = false
        for index in subviews.indices {
            var needed = sizes[index].height
            if subviews[index][IsDayLabel.self], index + 1 < subviews.count {
                needed += spacing + sizes[index + 1].height
            }
            if isFull || y + needed > bounds.maxY {
                isFull = true
                // Out of the way; the widget clips it.
                subviews[index].place(at: CGPoint(x: bounds.minX, y: bounds.maxY + 1_000), proposal: .zero)
                continue
            }
            subviews[index].place(at: CGPoint(x: bounds.minX, y: y),
                                  proposal: ProposedViewSize(width: bounds.width, height: sizes[index].height))
            y += sizes[index].height + spacing
        }
    }
}
