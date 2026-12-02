import Foundation
import Testing
@testable import AlmanacKit

/// Google appends this block to the description it serves over CalDAV.
private let googleMeetNotes = """
Catch up on the roadmap.

-::~:~::~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~::~:~::-
Join with Google Meet: https://meet.google.com/abc-defg-hij
Or dial: (US) +1 555-010-0000 PIN: 123456789#
Learn more about Meet at: https://support.google.com/a/users/answer/9282720
-::~:~::~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~::~:~::-
"""

@Test func findsMeetInGoogleBoilerplate() throws {
    let link = try #require(Conference.link(url: nil, location: nil, notes: googleMeetNotes))
    #expect(link.service == .meet)
    #expect(link.url.absoluteString == "https://meet.google.com/abc-defg-hij")
}

@Test func findsZoomInLocation() throws {
    let link = try #require(Conference.link(url: nil, location: "https://us02web.zoom.us/j/81234567890?pwd=abc123",
                                            notes: nil))
    #expect(link.service == .zoom)
    #expect(link.url.absoluteString == "https://us02web.zoom.us/j/81234567890?pwd=abc123")
}

@Test func findsTeamsInsideAngleBrackets() throws {
    let notes = "Microsoft Teams meeting\nJoin: <https://teams.microsoft.com/l/meetup-join/19%3ameeting_abc%40thread.v2/0?context=x>"
    let link = try #require(Conference.link(url: nil, location: "Microsoft Teams Meeting", notes: notes))
    #expect(link.service == .teams)
    #expect(link.url.host() == "teams.microsoft.com")
}

@Test func findsLinkInsideHTMLDescription() throws {
    let notes = #"<p>Agenda</p><a href="https://zoom.us/j/123456789">Join Zoom Meeting</a>"#
    let link = try #require(Conference.link(url: nil, location: nil, notes: notes))
    #expect(link.service == .zoom)
    #expect(link.url.absoluteString == "https://zoom.us/j/123456789")
}

@Test func eventURLWinsOverNotes() throws {
    let link = try #require(Conference.link(url: "https://acme.webex.com/meet/sam", location: nil, notes: googleMeetNotes))
    #expect(link.service == .webex)
}

@Test func ignoresOrdinaryLinks() {
    #expect(Conference.link(url: nil, location: "Corner Cafe, 12 Main St",
                            notes: "Menu: https://cornercafe.example and https://support.google.com/meet") == nil)
    // Zoom's own pages aren't meetings.
    #expect(Conference.link(url: nil, location: nil, notes: "Get the app at https://zoom.us/download") == nil)
}

@Test func findsOtherServices() {
    #expect(Conference.link(url: nil, location: nil, notes: "https://facetime.apple.com/join#v=1&p=abc")?.service == .facetime)
    #expect(Conference.link(url: nil, location: nil, notes: "https://whereby.com/team-room")?.service == .whereby)
    #expect(Conference.link(url: nil, location: nil, notes: "https://meet.jit.si/bookclub")?.service == .jitsi)
    #expect(Conference.link(url: nil, location: nil, notes: "https://meet.goto.com/123456789")?.service == .goto)
}

@Test func zoomOpensInTheMacApp() throws {
    let link = try #require(Conference.link(url: nil, location: "https://us02web.zoom.us/j/81234567890?pwd=abc123", notes: nil))
    #expect(link.appURL?.absoluteString == "zoommtg://zoom.us/join?confno=81234567890&pwd=abc123")
    let meet = try #require(Conference.link(url: nil, location: nil, notes: googleMeetNotes))
    #expect(meet.appURL == nil)
}

@Test func locationThatIsOnlyTheLinkCountsAsTheLink() throws {
    let link = try #require(Conference.link(url: nil, location: "https://zoom.us/j/123456789", notes: nil))
    #expect(link.isWholeLocation("https://zoom.us/j/123456789 "))
    #expect(!link.isWholeLocation("Room 4B / https://zoom.us/j/123456789"))
}
