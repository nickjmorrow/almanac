import AlmanacKit
import SharedUI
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
                Button(action: join) { Label("Join \(link.service.name)", systemImage: "video.fill") }
                    .buttonStyle(.primary)
            case .pill:
                Button(action: join) { Chip("Join", systemImage: "video.fill", tone: .accent, filled: true) }
                    .buttonStyle(.pressable)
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
