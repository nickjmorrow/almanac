import Foundation

extension Date {
    /// "9 AM" on the hour, "9:15 AM" otherwise.
    var compactTime: String {
        if Calendar.current.component(.minute, from: self) == 0 {
            return formatted(.dateTime.hour(.defaultDigits(amPM: .abbreviated)))
        }
        return formatted(date: .omitted, time: .shortened)
    }
}
