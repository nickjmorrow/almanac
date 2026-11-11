import Foundation
import Testing
@testable import AlmanacKit

/// Every test runs against Sunday 2026-11-01 10:00 in New York.
private let local: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    calendar.firstWeekday = 1
    return calendar
}()

private func at(_ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, year: Int = 2026) -> Date {
    local.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

private let now = at(11, 1, 10)

private func parse(_ text: String, now: Date = now) -> ParsedEvent {
    EventParser.parse(text, now: now, calendar: local)
}

@Suite struct EventParserTests {

    // MARK: The plan's table

    @Test func dinnerWithPriyaFridayAtBistro() {
        let event = parse("dinner with Priya fri 7pm at Bistro")
        #expect(event.title == "dinner with Priya")
        #expect(event.start == at(11, 6, 19))
        #expect(event.end == at(11, 6, 20))
        #expect(event.location == "Bistro")
        #expect(!event.isAllDay)
    }

    @Test func triviaTomorrowRange() {
        let event = parse("trivia tomorrow 8-10pm")
        #expect(event.title == "trivia")
        #expect(event.start == at(11, 2, 20))
        #expect(event.end == at(11, 2, 22))
    }

    @Test func lunchAtNoon() {
        let event = parse("lunch at noon")
        #expect(event.title == "lunch")
        #expect(event.start == at(11, 1, 12))
        #expect(event.end == at(11, 1, 13))
        #expect(event.location == nil)
    }

    @Test func callTheoAtSevenIsEvening() {
        let event = parse("call Theo at 7")
        #expect(event.title == "call Theo")
        #expect(event.start == at(11, 1, 19))
    }

    @Test func callTheoTonightAtNine() {
        let event = parse("call Theo tonight at 9")
        #expect(event.title == "call Theo")
        #expect(event.start == at(11, 1, 21))
    }

    @Test func standupAtNineIsTomorrowMorning() {
        let event = parse("standup at 9")
        #expect(event.title == "standup")
        #expect(event.start == at(11, 2, 9))
    }

    @Test func birthdayIsAllDay() {
        let event = parse("Priya's birthday nov 3")
        #expect(event.title == "Priya's birthday")
        #expect(event.isAllDay)
        #expect(event.start == at(11, 3))
        #expect(event.end == at(11, 4))
    }

    @Test func dentistWithDuration() {
        let event = parse("dentist 11/12 3:30pm for 90 min")
        #expect(event.title == "dentist")
        #expect(event.start == at(11, 12, 15, 30))
        #expect(event.end == at(11, 12, 17))
    }

    @Test func gymEveryTuesday() {
        let event = parse("gym every tue 7am")
        #expect(event.title == "gym")
        #expect(event.start == at(11, 3, 7))
        #expect(event.recurrence == .weekly([3]))
    }

    @Test func waterPlantsEveryWeekday() {
        let event = parse("water plants every weekday 8am")
        #expect(event.title == "water plants")
        #expect(event.start == at(11, 2, 8))
        #expect(event.recurrence == .weekdays)
    }

    @Test func partyNextFridayOnVacationCalendar() {
        let event = parse("party next fri 9pm /vacation")
        #expect(event.title == "party")
        #expect(event.start == at(11, 13, 21))
        #expect(event.calendarHint == "vacation")
    }

    @Test func hikeThisWeekend() {
        let event = parse("hike this weekend")
        #expect(event.title == "hike")
        #expect(event.isAllDay)
        #expect(event.start == at(11, 7))
    }

    @Test func reviewInThreeDaysWithAlert() {
        let event = parse("review in 3 days at 2pm alert 30m")
        #expect(event.title == "review")
        #expect(event.start == at(11, 4, 14))
        #expect(event.alertMinutes == 30)
    }

    @Test func dinnerAtEightAtBistro() {
        let event = parse("dinner at 8 at Bistro")
        #expect(event.title == "dinner")
        #expect(event.start == at(11, 1, 20))
        #expect(event.location == "Bistro")
    }

    /// Deliberate: "at <words>" is always a location, even when it reads like a verb phrase.
    @Test func lookAtApartmentsSaturday() {
        let event = parse("look at apartments sat")
        #expect(event.title == "look")
        #expect(event.location == "apartments")
        #expect(event.isAllDay)
        #expect(event.start == at(11, 7))
    }

    @Test func brunchFromElevenToOne() {
        let event = parse("brunch from 11 to 1pm")
        #expect(event.title == "brunch")
        #expect(event.start == at(11, 1, 11))
        #expect(event.end == at(11, 1, 13))
    }

    @Test func focusUntilThreeStartsNow() {
        let event = parse("focus until 3pm")
        #expect(event.title == "focus")
        #expect(event.start == at(11, 1, 10))
        #expect(event.end == at(11, 1, 15))
    }

    @Test func plainTitleHasNoTime() {
        let event = parse("read")
        #expect(event.title == "read")
        #expect(event.start == nil)
        #expect(event.end == nil)
        #expect(!event.isAllDay)
    }

    // MARK: Other forms from the spec

    @Test func tmrwIsTomorrow() {
        let event = parse("pick up dry cleaning tmrw")
        #expect(event.title == "pick up dry cleaning")
        #expect(event.isAllDay)
        #expect(event.start == at(11, 2))
    }

    @Test func todayWithPastTimeStaysToday() {
        let event = parse("coffee today 8am")
        #expect(event.title == "coffee")
        #expect(event.start == at(11, 1, 8))
    }

    @Test func longMonthWithOrdinal() {
        let event = parse("vote november 3rd")
        #expect(event.title == "vote")
        #expect(event.isAllDay)
        #expect(event.start == at(11, 3))
    }

    @Test func dayBeforeMonth() {
        let event = parse("vote 3 nov")
        #expect(event.title == "vote")
        #expect(event.start == at(11, 3))
    }

    @Test func numericDate() {
        let event = parse("vote 11/3")
        #expect(event.title == "vote")
        #expect(event.start == at(11, 3))
    }

    @Test func pastMonthDayRollsToNextYear() {
        let event = parse("taxes apr 15")
        #expect(event.start == at(4, 15, year: 2027))
    }

    @Test func inTwoWeeks() {
        let event = parse("haircut in 2 weeks")
        #expect(event.title == "haircut")
        #expect(event.isAllDay)
        #expect(event.start == at(11, 15))
    }

    @Test func weekdayIsTodayWhenTimeStillAhead() {
        let friday = at(11, 6, 10)
        #expect(parse("drinks fri 6pm", now: friday).start == at(11, 6, 18))
        #expect(parse("drinks fri 9am", now: friday).start == at(11, 13, 9))
    }

    @Test func shortPmSuffix() {
        let event = parse("movie 7p")
        #expect(event.title == "movie")
        #expect(event.start == at(11, 1, 19))
    }

    @Test func minutesAndMeridiem() {
        #expect(parse("movie 7:30pm").start == at(11, 1, 19, 30))
        #expect(parse("movie 7 pm").start == at(11, 1, 19))
    }

    @Test func twentyFourHourTime() {
        let event = parse("movie 19:00")
        #expect(event.title == "movie")
        #expect(event.start == at(11, 1, 19))
    }

    @Test func midnightIsTheComingMidnight() {
        let event = parse("new moon midnight")
        #expect(event.title == "new moon")
        #expect(event.start == at(11, 2, 0))
    }

    @Test func rangeWithBothMeridiems() {
        let event = parse("show 7pm-9pm")
        #expect(event.start == at(11, 1, 19))
        #expect(event.end == at(11, 1, 21))
    }

    @Test func rangeAcrossMidnightEndsNextDay() {
        let event = parse("party sat 10pm-2am")
        #expect(event.start == at(11, 7, 22))
        #expect(event.end == at(11, 8, 2))
    }

    @Test func forAnHour() {
        let event = parse("walk the dog at 4 for an hour")
        #expect(event.title == "walk the dog")
        #expect(event.start == at(11, 1, 16))
        #expect(event.end == at(11, 1, 17))
    }

    @Test func forTwoHours() {
        let event = parse("climb tomorrow 6pm for 2h")
        #expect(event.start == at(11, 2, 18))
        #expect(event.end == at(11, 2, 20))
    }

    @Test func dailyAndEveryDay() {
        #expect(parse("meditate daily 7am").recurrence == .daily)
        #expect(parse("meditate every day 7am").recurrence == .daily)
        #expect(parse("meditate daily 7am").title == "meditate")
    }

    @Test func weeklyUsesTheStartWeekday() {
        let event = parse("book club weekly thu 7pm")
        #expect(event.title == "book club")
        #expect(event.start == at(11, 5, 19))
        #expect(event.recurrence == .weekly([5]))
    }

    @Test func monthlyAndEveryMonth() {
        #expect(parse("rent monthly").recurrence == .monthly)
        #expect(parse("rent every month").recurrence == .monthly)
        #expect(parse("rent every month").title == "rent")
    }

    @Test func yearlyAndEveryYear() {
        #expect(parse("anniversary nov 20 yearly").recurrence == .yearly)
        #expect(parse("anniversary nov 20 every year").recurrence == .yearly)
        #expect(parse("anniversary nov 20 every year").title == "anniversary")
    }

    @Test func remindMeBefore() {
        let event = parse("flight fri 6am remind me 1h before")
        #expect(event.title == "flight")
        #expect(event.alertMinutes == 60)
        #expect(event.start == at(11, 6, 6))
    }

    @Test func alertOneDay() {
        let event = parse("rent due nov 30 alert 1 day")
        #expect(event.title == "rent due")
        #expect(event.alertMinutes == 1440)
    }

    @Test func calendarHint() {
        let event = parse("off work fri /pto")
        #expect(event.title == "off work")
        #expect(event.calendarHint == "pto")
    }

    @Test func titleTrimsDanglingWordsAndSpaces() {
        #expect(parse("  meet   Priya on  ").title == "meet Priya")
        #expect(parse("meeting on fri with Priya").title == "meeting with Priya")
    }

    @Test func barePairOfNumbersIsNotATime() {
        let event = parse("top 5 to 10 songs")
        #expect(event.title == "top 5 to 10 songs")
        #expect(event.start == nil)
    }

    @Test func rruleStrings() {
        #expect(Recurrence.daily.rrule == "RRULE:FREQ=DAILY")
        #expect(Recurrence.weekdays.rrule == "RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR")
        #expect(Recurrence.weekly([3]).rrule == "RRULE:FREQ=WEEKLY;BYDAY=TU")
        #expect(Recurrence.monthly.rrule == "RRULE:FREQ=MONTHLY")
        #expect(Recurrence.yearly.rrule == "RRULE:FREQ=YEARLY")
    }
}
