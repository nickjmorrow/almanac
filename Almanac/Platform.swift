import AuthenticationServices
import SwiftUI

@MainActor
enum Platform {
    static func presentationAnchor() -> ASPresentationAnchor? {
        #if os(iOS)
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
        return windows.first { $0.isKeyWindow } ?? windows.first
        #else
        return NSApplication.shared.keyWindow ?? NSApplication.shared.windows.first
        #endif
    }
}

extension Image {
    /// Loads a bundled image file (tarot cards) on either platform.
    init?(fileURL: URL?) {
        guard let path = fileURL?.path else { return nil }
        #if os(iOS)
        guard let image = UIImage(contentsOfFile: path) else { return nil }
        self.init(uiImage: image)
        #else
        guard let image = NSImage(contentsOfFile: path) else { return nil }
        self.init(nsImage: image)
        #endif
    }
}
