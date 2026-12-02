import AlmanacKit
import SwiftUI

/// Opens an event's video call, like Fantastical's Join button.
struct JoinButton: View {
    enum Style { case wide, pill }

    let link: ConferenceLink
    var style: Style = .wide
    @Environment(\.openURL) private var openURL

    var body: some View {
        Group {
            switch style {
            case .wide:
                Button(action: join) {
                    Label("Join \(link.service.name)", systemImage: "video.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.gold)
                .foregroundStyle(Theme.ink)
            case .pill:
                Button(action: join) {
                    Label("Join", systemImage: "video.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Theme.gold, in: Capsule())
                        .foregroundStyle(Theme.ink)
                }
                .buttonStyle(.plain)
            }
        }
        .help(link.url.absoluteString)
        .accessibilityLabel("Join \(link.service.name)")
    }

    private func join() {
        #if os(macOS)
        // Falls back to the web link when the Zoom app isn't installed.
        if let app = link.appURL {
            openURL(app) { opened in if !opened { openURL(link.url) } }
            return
        }
        #endif
        openURL(link.url)
    }
}
