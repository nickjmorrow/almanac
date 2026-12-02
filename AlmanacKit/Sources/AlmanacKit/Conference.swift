import Foundation

/// A video-call link found in an event, for the Join button.
public struct ConferenceLink: Hashable, Sendable {
    public enum Service: String, Sendable {
        case zoom, meet, teams, webex, facetime, whereby, jitsi, goto

        public var name: String {
            switch self {
            case .zoom: "Zoom"
            case .meet: "Google Meet"
            case .teams: "Teams"
            case .webex: "Webex"
            case .facetime: "FaceTime"
            case .whereby: "Whereby"
            case .jitsi: "Jitsi"
            case .goto: "GoTo Meeting"
            }
        }
    }

    public var service: Service
    public var url: URL

    /// Opens the Zoom app straight away instead of a browser tab that then launches it (the Mac has no universal links for Zoom).
    public var appURL: URL? {
        guard service == .zoom,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let meetingId = components.path.split(separator: "/").last, meetingId.allSatisfy(\.isNumber) else { return nil }
        var app = URLComponents()
        app.scheme = "zoommtg"
        app.host = "zoom.us"
        app.path = "/join"
        app.queryItems = [URLQueryItem(name: "confno", value: String(meetingId))]
            + (components.queryItems ?? []).filter { $0.name == "pwd" }
        return app.url
    }

    /// True when the location holds nothing but this link, so it needn't be shown as a place.
    public func isWholeLocation(_ location: String) -> Bool {
        location.trimmingCharacters(in: .whitespacesAndNewlines) == url.absoluteString
    }
}

public enum Conference {
    /// Looks where Google, Zoom and Outlook put meeting links: the event's URL field, then the location, then the notes.
    public static func link(url: String?, location: String?, notes: String?) -> ConferenceLink? {
        for text in [url, location, notes].compactMap({ $0 }) {
            if let found = links(in: text).lazy.compactMap(match).first { return found }
        }
        return nil
    }

    private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)

    private static func links(in text: String) -> [URL] {
        guard let detector else { return [] }
        return detector.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap(\.url)
            .filter { $0.scheme == "https" || $0.scheme == "http" }
    }

    private static func match(_ url: URL) -> ConferenceLink? {
        guard let host = url.host()?.lowercased() else { return nil }
        let path = url.path()
        func on(_ domain: String) -> Bool { host == domain || host.hasSuffix("." + domain) }
        func pathStarts(with prefixes: String...) -> Bool { prefixes.contains { path.hasPrefix($0) } }

        let service: ConferenceLink.Service? =
            if (on("zoom.us") || on("zoomgov.com")) && pathStarts(with: "/j/", "/w/", "/my/", "/wc/") { .zoom }
            // Meeting codes look like abc-defg-hij; other paths are Google's help pages.
            else if host == "meet.google.com" && path.count > 1 && !pathStarts(with: "/_meet", "/new") { .meet }
            else if (host == "teams.microsoft.com" && pathStarts(with: "/l/meetup-join", "/meet/"))
                        || (host == "teams.live.com" && pathStarts(with: "/meet/")) { .teams }
            else if on("webex.com") && path.count > 1 { .webex }
            else if host == "facetime.apple.com" && pathStarts(with: "/join") { .facetime }
            else if on("whereby.com") && path.count > 1 { .whereby }
            else if host == "meet.jit.si" && path.count > 1 { .jitsi }
            else if (host == "meet.goto.com" || host == "global.gotomeeting.com") && path.count > 1 { .goto }
            else { nil }
        return service.map { ConferenceLink(service: $0, url: url) }
    }
}
