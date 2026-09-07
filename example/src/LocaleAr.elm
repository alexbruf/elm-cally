module LocaleAr exposing (locale)

{-| A sample Arabic `Cally.Locale` for the RTL section of the demo app.

Not ICU-exact (no `Intl` is available to Elm), just plausible Arabic text so
the RTL section reads naturally and exercises `Locale.dir = Rtl` (which flips
the arrow-key direction) and `firstDayOfWeek = Sat`.

-}

import Cally.Locale as Locale
    exposing
        ( Dir(..)
        , HeadingFormat
        , Locale
        , MonthFormat(..)
        , YearFormat(..)
        , YearMonth
        )
import Date exposing (Date)
import Time exposing (Month(..), Weekday(..))


{-| Arabic (sample), Saturday-first, right-to-left.
-}
locale : Locale
locale =
    { dir = Rtl
    , firstDayOfWeek = Sat
    , monthName = monthName
    , weekdayName = weekdayName
    , dayLabel = dayLabel
    , yearMonth = yearMonth
    , yearMonthRange = yearMonthRange
    , weekLabel = "أسبوع"
    , previousLabel = "السابق"
    , nextLabel = "التالي"
    , yearLabel = "سنة"
    , monthLabel = "شهر"
    }


monthNameLong : Month -> String
monthNameLong month =
    case month of
        Jan ->
            "يناير"

        Feb ->
            "فبراير"

        Mar ->
            "مارس"

        Apr ->
            "أبريل"

        May ->
            "مايو"

        Jun ->
            "يونيو"

        Jul ->
            "يوليو"

        Aug ->
            "أغسطس"

        Sep ->
            "سبتمبر"

        Oct ->
            "أكتوبر"

        Nov ->
            "نوفمبر"

        Dec ->
            "ديسمبر"


monthName : MonthFormat -> Month -> String
monthName format month =
    case format of
        MonthLong ->
            monthNameLong month

        MonthShort ->
            String.left 3 (monthNameLong month)

        MonthNarrow ->
            String.left 1 (monthNameLong month)

        MonthNumeric ->
            String.fromInt (Date.monthToNumber month)

        MonthTwoDigit ->
            String.fromInt (Date.monthToNumber month) |> String.padLeft 2 '0'


weekdayNameLong : Weekday -> String
weekdayNameLong weekday =
    case weekday of
        Mon ->
            "الإثنين"

        Tue ->
            "الثلاثاء"

        Wed ->
            "الأربعاء"

        Thu ->
            "الخميس"

        Fri ->
            "الجمعة"

        Sat ->
            "السبت"

        Sun ->
            "الأحد"


weekdayName : Locale.WeekdayFormat -> Weekday -> String
weekdayName format weekday =
    case format of
        Locale.WeekdayLong ->
            weekdayNameLong weekday

        Locale.WeekdayShort ->
            String.left 3 (weekdayNameLong weekday)

        Locale.WeekdayNarrow ->
            String.left 1 (weekdayNameLong weekday)


{-| "5 يناير" style: day number, then month name.
-}
dayLabel : Date -> String
dayLabel date =
    String.fromInt (Date.day date) ++ " " ++ monthNameLong (Date.month date)


yearString : YearFormat -> Int -> String
yearString format year =
    case format of
        YearNumeric ->
            String.fromInt year

        YearTwoDigit ->
            String.fromInt (modBy 100 year) |> String.padLeft 2 '0'


yearMonth : HeadingFormat -> YearMonth -> String
yearMonth format value =
    case ( format.year, format.month ) of
        ( Nothing, Nothing ) ->
            ""

        ( Nothing, Just monthFormat ) ->
            monthName monthFormat value.month

        ( Just yearFormat, Nothing ) ->
            yearString yearFormat value.year

        ( Just yearFormat, Just monthFormat ) ->
            monthName monthFormat value.month ++ " " ++ yearString yearFormat value.year


yearMonthRange : HeadingFormat -> YearMonth -> YearMonth -> String
yearMonthRange format start end =
    if start == end then
        yearMonth format start

    else
        yearMonth format start ++ " – " ++ yearMonth format end
