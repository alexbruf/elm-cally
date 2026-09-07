module Cally.Locale exposing
    ( Locale
    , enGB, enUS
    , Dir(..)
    , YearMonth, HeadingFormat
    , YearFormat(..), MonthFormat(..), WeekdayFormat(..)
    )

{-| Everything language- and region-specific that the pickers need.

Cally reaches for `Intl.DateTimeFormat`. Elm has no `Intl`, so a `Locale` is a
plain record of formatting functions that you can build yourself. Two English
locales ship with the package; both reproduce the exact strings node's ICU
produces for `en-GB` and `en-US` (see `upstream/intl-fixture.json`), including
the thin-space en-dash ICU uses between the two halves of a range.

@docs Locale


# Bundled locales

@docs enGB, enUS


# Supporting types

@docs Dir
@docs YearMonth, HeadingFormat
@docs YearFormat, MonthFormat, WeekdayFormat

-}

import Date exposing (Date)
import Time exposing (Month(..), Weekday(..))


{-| Writing direction. Cally checks `:dir(ltr)` at runtime to decide which way
the left and right arrow keys move; elm-cally reads this field instead.
-}
type Dir
    = Ltr
    | Rtl


{-| A year and a month, with no day. Mirrors Cally's `PlainYearMonth`.
-}
type alias YearMonth =
    { year : Int, month : Month }


{-| How a year should be rendered: `2026` or `26`.
-}
type YearFormat
    = YearNumeric
    | YearTwoDigit


{-| How a month should be rendered. Mirrors the `month` option of
`Intl.DateTimeFormat`.
-}
type MonthFormat
    = MonthLong
    | MonthShort
    | MonthNarrow
    | MonthNumeric
    | MonthTwoDigit


{-| How a weekday should be rendered. Mirrors the `weekday` option of
`Intl.DateTimeFormat`.
-}
type WeekdayFormat
    = WeekdayLong
    | WeekdayShort
    | WeekdayNarrow


{-| The `{ year, month }` half of `Intl.DateTimeFormat`'s options. `Nothing`
drops the field, exactly like leaving the option out.
-}
type alias HeadingFormat =
    { year : Maybe YearFormat, month : Maybe MonthFormat }


{-| Everything the pickers need to render text.

  - `dir` decides which way `ArrowLeft` and `ArrowRight` move.
  - `firstDayOfWeek` is the default for `Config.firstDayOfWeek`.
  - `dayLabel` is the `aria-label` of a day button, Cally's
    `{ month: "long", day: "numeric" }`: `"5 January"` or `"January 5"`.
  - `yearMonth` and `yearMonthRange` render the picker headings, Cally's
    `format` / `formatVerbose` and their `formatRange`.
  - the remaining `*Label` fields are the visually hidden and default texts.

-}
type alias Locale =
    { dir : Dir
    , firstDayOfWeek : Weekday
    , monthName : MonthFormat -> Month -> String
    , weekdayName : WeekdayFormat -> Weekday -> String
    , dayLabel : Date -> String
    , yearMonth : HeadingFormat -> YearMonth -> String
    , yearMonthRange : HeadingFormat -> YearMonth -> YearMonth -> String
    , weekLabel : String
    , previousLabel : String
    , nextLabel : String
    , yearLabel : String
    , monthLabel : String
    }


{-| British English. Weeks start on Monday, day labels read `"5 January"`, and
September's short name is `"Sept"`.
-}
enGB : Locale
enGB =
    english { us = False, firstDayOfWeek = Mon }


{-| American English. Weeks start on Sunday and day labels read `"January 5"`.
-}
enUS : Locale
enUS =
    english { us = True, firstDayOfWeek = Sun }



-- ENGLISH


type alias Flavour =
    { us : Bool, firstDayOfWeek : Weekday }


english : Flavour -> Locale
english flavour =
    { dir = Ltr
    , firstDayOfWeek = flavour.firstDayOfWeek
    , monthName = monthName flavour
    , weekdayName = weekdayName
    , dayLabel = dayLabel flavour
    , yearMonth = yearMonth flavour
    , yearMonthRange = yearMonthRange flavour
    , weekLabel = "Week"
    , previousLabel = "Previous"
    , nextLabel = "Next"
    , yearLabel = "Year"
    , monthLabel = "Month"
    }


{-| ICU joins the two halves of a range with U+2009 THIN SPACE, U+2013 EN DASH,
U+2009 THIN SPACE.
-}
separator : String
separator =
    "\u{2009}–\u{2009}"


monthName : Flavour -> MonthFormat -> Month -> String
monthName flavour format month =
    case format of
        MonthLong ->
            monthLong month

        MonthShort ->
            if not flavour.us && month == Sep then
                "Sept"

            else
                String.left 3 (monthLong month)

        MonthNarrow ->
            String.left 1 (monthLong month)

        MonthNumeric ->
            String.fromInt (monthNumber month)

        MonthTwoDigit ->
            pad2 (monthNumber month)


monthLong : Month -> String
monthLong month =
    case month of
        Jan ->
            "January"

        Feb ->
            "February"

        Mar ->
            "March"

        Apr ->
            "April"

        May ->
            "May"

        Jun ->
            "June"

        Jul ->
            "July"

        Aug ->
            "August"

        Sep ->
            "September"

        Oct ->
            "October"

        Nov ->
            "November"

        Dec ->
            "December"


monthNumber : Month -> Int
monthNumber =
    Date.monthToNumber


weekdayName : WeekdayFormat -> Weekday -> String
weekdayName format weekday =
    case format of
        WeekdayLong ->
            weekdayLong weekday

        WeekdayShort ->
            String.left 3 (weekdayLong weekday)

        WeekdayNarrow ->
            String.left 1 (weekdayLong weekday)


weekdayLong : Weekday -> String
weekdayLong weekday =
    case weekday of
        Mon ->
            "Monday"

        Tue ->
            "Tuesday"

        Wed ->
            "Wednesday"

        Thu ->
            "Thursday"

        Fri ->
            "Friday"

        Sat ->
            "Saturday"

        Sun ->
            "Sunday"


dayLabel : Flavour -> Date -> String
dayLabel flavour date =
    let
        day : String
        day =
            String.fromInt (Date.day date)

        month : String
        month =
            monthLong (Date.month date)
    in
    if flavour.us then
        month ++ " " ++ day

    else
        day ++ " " ++ month


pad2 : Int -> String
pad2 =
    String.fromInt >> String.padLeft 2 '0'


yearString : YearFormat -> Int -> String
yearString format year =
    case format of
        YearNumeric ->
            String.fromInt year

        YearTwoDigit ->
            pad2 (modBy 100 year)


{-| `true` when ICU renders the year and month as `MM/YYYY` rather than
`Month YYYY`.
-}
isNumericMonth : MonthFormat -> Bool
isNumericMonth format =
    format == MonthNumeric || format == MonthTwoDigit


{-| The month half of ICU's `MM/YYYY` pattern. en-GB always zero-pads. en-US
pads a single value only when `2-digit` was asked for, and never pads inside a
range.
-}
slashMonth : Flavour -> { inRange : Bool } -> MonthFormat -> Month -> String
slashMonth flavour { inRange } format month =
    if not flavour.us || (not inRange && format == MonthTwoDigit) then
        pad2 (monthNumber month)

    else
        String.fromInt (monthNumber month)


yearMonth : Flavour -> HeadingFormat -> YearMonth -> String
yearMonth flavour format value =
    case ( format.year, format.month ) of
        ( Nothing, Nothing ) ->
            ""

        ( Nothing, Just monthFormat ) ->
            monthName flavour monthFormat value.month

        ( Just yearFormat, Nothing ) ->
            yearString yearFormat value.year

        ( Just yearFormat, Just monthFormat ) ->
            if isNumericMonth monthFormat then
                slashMonth flavour { inRange = False } monthFormat value.month
                    ++ "/"
                    ++ yearString yearFormat value.year

            else
                monthName flavour monthFormat value.month
                    ++ " "
                    ++ yearString yearFormat value.year


yearMonthRange : Flavour -> HeadingFormat -> YearMonth -> YearMonth -> String
yearMonthRange flavour format start end =
    if start == end then
        yearMonth flavour format start

    else
        case ( format.year, format.month ) of
            ( Nothing, Nothing ) ->
                ""

            ( Nothing, Just monthFormat ) ->
                monthName flavour monthFormat start.month
                    ++ separator
                    ++ monthName flavour monthFormat end.month

            ( Just yearFormat, Nothing ) ->
                if start.year == end.year then
                    yearString yearFormat start.year

                else
                    yearString yearFormat start.year
                        ++ separator
                        ++ yearString yearFormat end.year

            ( Just yearFormat, Just monthFormat ) ->
                if isNumericMonth monthFormat then
                    let
                        half : YearMonth -> String
                        half value =
                            slashMonth flavour { inRange = True } monthFormat value.month
                                ++ "/"
                                ++ yearString yearFormat value.year
                    in
                    half start ++ separator ++ half end

                else if start.year == end.year then
                    monthName flavour monthFormat start.month
                        ++ separator
                        ++ monthName flavour monthFormat end.month
                        ++ " "
                        ++ yearString yearFormat start.year

                else
                    let
                        half : YearMonth -> String
                        half value =
                            monthName flavour monthFormat value.month
                                ++ " "
                                ++ yearString yearFormat value.year
                    in
                    half start ++ separator ++ half end
