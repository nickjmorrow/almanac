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
        #expect(parse("piano lessons tuesdays and").title == "piano lessons")
    }

    @Test func barePairOfNumbersIsNotATime() {
        let event = parse("top 5 to 10 songs")
        #expect(event.title == "top 5 to 10 songs")
        #expect(event.start == nil)
    }

    // MARK: Phrasings from Fantastical's help pages

    @Test func locationThenWeekdayThenTime() {
        let event = parse("Grocery shopping at Corner Market Thursday at 5pm")
        #expect(event.title == "Grocery shopping")
        #expect(event.location == "Corner Market")
        #expect(event.start == at(11, 5, 17))
    }

    @Test func streetAddressThenTimeThenWeekday() {
        let event = parse("Lunch with Sam at 123 Main St at 1:30 Monday")
        #expect(event.title == "Lunch with Sam")
        #expect(event.location == "123 Main St")
        #expect(event.start == at(11, 2, 13, 30))
    }

    @Test func shortWeekdayAndUppercaseSuffix() {
        let event = parse("Drinks with Lila on Thurs at 7P")
        #expect(event.title == "Drinks with Lila")
        #expect(event.start == at(11, 5, 19))
    }

    @Test func daysOfOneMonthAreAllDay() {
        let event = parse("Family vacation from August 9-18")
        #expect(event.title == "Family vacation")
        #expect(event.isAllDay)
        #expect(event.start == at(8, 9, year: 2027))
        #expect(event.end == at(8, 19, year: 2027))
    }

    @Test func pluralWeekdaysRepeatWithinADateRange() {
        let event = parse("Piano lessons Tuesdays and Thursdays at 5-6pm from 1/21 to 2/23")
        #expect(event.title == "Piano lessons")
        #expect(event.start == at(1, 21, 17, year: 2027))
        #expect(event.end == at(1, 21, 18, year: 2027))
        #expect(event.recurrence == Recurrence(.weekly([3, 5]), until: at(2, 23, year: 2027)))
    }

    @Test func repeatUntilADate() {
        let event = parse("Lunch every Tuesday until 2/5")
        #expect(event.title == "Lunch")
        #expect(event.start == at(11, 3))
        #expect(event.recurrence == Recurrence(.weekly([3]), until: at(2, 5, year: 2027)))
    }

    @Test func repeatWithinNamedMonths() {
        let event = parse("Book Club every Thursday at 6:30PM from November 5 to December 21")
        #expect(event.title == "Book Club")
        #expect(event.start == at(11, 5, 18, 30))
        #expect(event.recurrence == Recurrence(.weekly([5]), until: at(12, 21)))
    }

    @Test func nthWeekdayOfEveryMonth() {
        let event = parse("Pizza party on the 2nd Friday of every month at 1pm")
        #expect(event.title == "Pizza party")
        #expect(event.start == at(11, 13, 13))
        #expect(event.recurrence == Recurrence(.monthlyOn(ordinal: 2, weekday: 6)))
    }

    @Test func lastWeekdayOfTheMonth() {
        let event = parse("retro last thursday of the month 3pm")
        #expect(event.title == "retro")
        #expect(event.start == at(11, 26, 15))
        #expect(event.recurrence == Recurrence(.monthlyOn(ordinal: Recurrence.lastOrdinal, weekday: 5)))
    }

    @Test func everyYearOnADate() {
        let event = parse("Sam's birthday every year on 5/16")
        #expect(event.title == "Sam's birthday")
        #expect(event.isAllDay)
        #expect(event.start == at(5, 16, year: 2027))
        #expect(event.recurrence == .yearly)
    }

    @Test func alertPhrases() {
        #expect(parse("Staff meeting Tuesday 2pm alert 20 min").alertMinutes == 20)
        #expect(parse("Staff meeting Tuesday 2pm alert 1 hour before").alertMinutes == 60)
        #expect(parse("Staff meeting Tuesday 2pm alarm 15 min").alertMinutes == 15)
        let event = parse("Staff meeting Tuesday 2pm with a reminder 10 minutes before")
        #expect(event.alertMinutes == 10)
        #expect(event.title == "Staff meeting")
    }

    @Test func quotedTextIsNotParsed() {
        let event = parse("\"Prepare for Wacky Wednesday\" on Tuesday at 9pm")
        #expect(event.title == "Prepare for Wacky Wednesday")
        #expect(event.start == at(11, 3, 21))
        #expect(parse("“Friday Night Lights” sat 8pm").title == "Friday Night Lights")
    }

    @Test func unclosedQuoteIsStillParsed() {
        let event = parse("\"dinner fri 7pm")
        #expect(event.start == at(11, 6, 19))
    }

    // MARK: More days

    @Test func tomorrowShorthandsAndDayAfter() {
        #expect(parse("sync tom 3pm").start == at(11, 2, 15))
        #expect(parse("sync tmw 3pm").start == at(11, 2, 15))
        let event = parse("sync the day after tomorrow")
        #expect(event.title == "sync")
        #expect(event.start == at(11, 3))
    }

    @Test func nextWeekAndNextMonth() {
        #expect(parse("review next week").start == at(11, 8))
        #expect(parse("review next week").title == "review")
        #expect(parse("review next month").start == at(12, 1))
        #expect(parse("review in 2 months").start == at(1, 1, year: 2027))
        #expect(parse("hike next weekend").start == at(11, 14))
    }

    @Test func minutesAndHoursFromNow() {
        let event = parse("call Theo in 2 hours")
        #expect(event.title == "call Theo")
        #expect(event.start == at(11, 1, 12))
        #expect(event.end == at(11, 1, 13))
        #expect(parse("leave in 45 min").start == at(11, 1, 10, 45))
    }

    @Test func datesWithAYear() {
        #expect(parse("trip dec 25 2027").start == at(12, 25, year: 2027))
        #expect(parse("trip dec 25, 2027").title == "trip")
        #expect(parse("trip 25 dec 2027").start == at(12, 25, year: 2027))
        #expect(parse("trip 12/25/27").start == at(12, 25, year: 2027))
        #expect(parse("trip 12/25/2027").start == at(12, 25, year: 2027))
        #expect(parse("trip 2027-12-25").start == at(12, 25, year: 2027))
    }

    @Test func dayOfMonthWithThe() {
        let event = parse("rent due on the 15th")
        #expect(event.title == "rent due")
        #expect(event.start == at(11, 15))
        #expect(parse("rent the 5th at 9am").start == at(11, 5, 9))
        #expect(parse("party the 3rd of december").start == at(12, 3))
    }

    @Test func ordinalInATitleIsNotADay() {
        let event = parse("the 2nd interview fri 2pm")
        #expect(event.title == "the 2nd interview")
        #expect(event.start == at(11, 6, 14))
    }

    @Test func stretchesOfDays() {
        for text in ["conference mon to wed", "conference mon-wed", "conference from mon through wed",
                     "conference 11/2-11/4", "conference nov 2 - 4", "conference nov 2 to nov 4"] {
            let event = parse(text)
            #expect(event.title == "conference", "\(text)")
            #expect(event.isAllDay, "\(text)")
            #expect(event.start == at(11, 2), "\(text)")
            #expect(event.end == at(11, 5), "\(text)")
        }
    }

    @Test func untilADayWithoutARepeatIsAStretch() {
        let event = parse("vacation until fri")
        #expect(event.title == "vacation")
        #expect(event.isAllDay)
        #expect(event.start == at(11, 1))
        #expect(event.end == at(11, 7))
        #expect(parse("offsite tomorrow through fri").end == at(11, 7))
    }

    @Test func allDayKeyword() {
        let event = parse("conference fri all day")
        #expect(event.title == "conference")
        #expect(event.isAllDay)
        #expect(event.start == at(11, 6))
        #expect(parse("conference fri all-day").isAllDay)
    }

    // MARK: More times

    @Test func partsOfTheDay() {
        #expect(parse("run sat morning").start == at(11, 7, 9))
        #expect(parse("run sat morning").title == "run")
        #expect(parse("call this afternoon").start == at(11, 1, 13))
        #expect(parse("drinks fri evening").start == at(11, 6, 18))
        #expect(parse("show tomorrow night").start == at(11, 2, 20))
    }

    @Test func partOfTheDaySettlesABareHour() {
        #expect(parse("flight tomorrow morning at 7").start == at(11, 2, 7))
        #expect(parse("show fri night at 10").start == at(11, 6, 22))
    }

    @Test func partOfTheDayInATitleStaysThere() {
        let event = parse("morning pages daily 7am")
        #expect(event.title == "morning pages")
        #expect(event.start == at(11, 2, 7))
    }

    @Test func oclockAndCompactTimes() {
        #expect(parse("tea at 4 o'clock").start == at(11, 1, 16))
        #expect(parse("tea 4 o’clock").title == "tea")
        #expect(parse("movie 730pm").start == at(11, 1, 19, 30))
        #expect(parse("room 930").start == nil)
    }

    @Test func compoundDurations() {
        let start = at(11, 2, 18)
        #expect(parse("climb tomorrow 6pm for 1h30m").end == start + 90 * 60)
        #expect(parse("climb tomorrow 6pm for 1 hour 30 minutes").end == start + 90 * 60)
        #expect(parse("climb tomorrow 6pm for 1 hour and 15 min").end == start + 75 * 60)
        #expect(parse("climb tomorrow 6pm for an hour and a half").end == start + 90 * 60)
        #expect(parse("climb tomorrow 6pm for half an hour").end == start + 30 * 60)
        #expect(parse("climb tomorrow 6pm for an hour and a half").title == "climb")
    }

    @Test func weeksLongIsAllDay() {
        let event = parse("trip dec 1 for 2 weeks")
        #expect(event.isAllDay)
        #expect(event.start == at(12, 1))
        #expect(event.end == at(12, 15))
    }

    // MARK: More repeats

    @Test func everyOtherAndEveryN() {
        let event = parse("gym every other tue 7am")
        #expect(event.title == "gym")
        #expect(event.start == at(11, 3, 7))
        #expect(event.recurrence == Recurrence(.weekly([3]), interval: 2))
        #expect(parse("payday every 2 weeks fri").recurrence == Recurrence(.weekly([6]), interval: 2))
        #expect(parse("payday biweekly fri").recurrence == Recurrence(.weekly([6]), interval: 2))
        #expect(parse("water plants every 3 days 8am").recurrence == Recurrence(.daily, interval: 3))
        #expect(parse("dentist every 6 months").recurrence == Recurrence(.monthly, interval: 6))
        #expect(parse("dentist every 6 months").title == "dentist")
    }

    @Test func everyWeekendAndBareWeekdays() {
        let event = parse("long run every weekend 8am")
        #expect(event.recurrence == .weekly([7, 1]))
        #expect(event.start == at(11, 7, 8))
        #expect(parse("standup weekdays 9am").recurrence == .weekdays)
        #expect(parse("gym on tuesdays 7am").recurrence == .weekly([3]))
        #expect(parse("gym on tuesdays 7am").title == "gym")
    }

    // MARK: More places

    @Test func withAfterAPlaceGoesBackToTheTitle() {
        let event = parse("dinner at Bistro with Priya fri 7pm")
        #expect(event.title == "dinner with Priya")
        #expect(event.location == "Bistro")
        #expect(event.start == at(11, 6, 19))
    }

    @Test func atSign() {
        let event = parse("coffee @Bean House 3pm")
        #expect(event.title == "coffee")
        #expect(event.location == "Bean House")
        #expect(event.start == at(11, 1, 15))
        #expect(parse("coffee @3pm").start == at(11, 1, 15))
        #expect(parse("coffee @3pm").location == nil)
    }

    @Test func rruleStringsWithIntervalEndAndOrdinal() {
        #expect(Recurrence(.weekly([3]), interval: 2).rrule == "RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=TU")
        #expect(Recurrence(.monthlyOn(ordinal: 2, weekday: 6)).rrule == "RRULE:FREQ=MONTHLY;BYDAY=2FR")
        #expect(Recurrence(.monthlyOn(ordinal: Recurrence.lastOrdinal, weekday: 5)).rrule == "RRULE:FREQ=MONTHLY;BYDAY=-1TH")
        #expect(Recurrence(.daily, until: at(12, 21)).rrule == "RRULE:FREQ=DAILY;UNTIL=20261221T050000Z")
    }

    @Test func rruleStrings() {
        #expect(Recurrence.daily.rrule == "RRULE:FREQ=DAILY")
        #expect(Recurrence.weekdays.rrule == "RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR")
        #expect(Recurrence.weekly([3]).rrule == "RRULE:FREQ=WEEKLY;BYDAY=TU")
        #expect(Recurrence.monthly.rrule == "RRULE:FREQ=MONTHLY")
        #expect(Recurrence.yearly.rrule == "RRULE:FREQ=YEARLY")
    }
}
