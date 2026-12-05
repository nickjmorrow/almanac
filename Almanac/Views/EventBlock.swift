import AlmanacKit
import SharedUI
import SwiftUI

struct EventBlock: View {
    let event: CalEvent
    let color: Color
    let height: CGFloat
    /// Overlapping events split a column; below this width a title can't wrap without breaking words.
    var isNarrow = false

    private static let fillOpacity = 0.22
    private static let edgeWidth: CGFloat = 3
    private static let minHeightForTime: CGFloat = 32

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            color.frame(width: Self.edgeWidth)
            label
                .padding(.horizontal, Space.xs)
                .padding(.vertical, Space.xxs)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(color.opacity(Self.fillOpacity))
        .clipShape(RoundedRectangle(cornerRadius: GridRadius.block, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// Time first, like Fantastical: its own line in a tall block, ahead of the title in a short one.
    @ViewBuilder private var label: some View {
        if isNarrow {
            Text(event.title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ThemeColor.text)
                .lineLimit(1)
        } else if height < Self.minHeightForTime {
            (Text(event.start.compactTime).foregroundStyle(ThemeColor.dim) + Text(" " + event.title).foregroundStyle(ThemeColor.text))
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
        } else {
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(event.start.compactTime)
                    .font(.caption2)
                    .foregroundStyle(ThemeColor.dim)
                Text(event.title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(ThemeColor.text)
                    .lineLimit(3)
                    .truncationMode(.tail)
            }
        }
    }
}
