module Cally.Internal.Calendar exposing
    ( addMonths
    , clamp
    , compareYearMonth
    , dayNumber
    , diffInMonths
    , endOfMonth
    , endOfWeek
    , inRange
    , startOfWeek
    , toDate
    , toYearMonth
    , viewOfMonth
    , weekNumber
    , weekdayIndex
    )

{-| A port of `utils/date.ts` and the parts of `utils/temporal.ts` the pickers
need, on top of `justinmimbs/date`.

Cally does all of its arithmetic on UTC `Date` objects so that a local timezone
can never leak in; `justinmimbs/date` has no timezone at all, so the port is
direct.

-}

import Date exposing (Date)
import Time exposing (Month, Weekday)


type alias YearMonth =
    { year : Int, month : Month }


toYearMonth : Date -> YearMonth
toYearMonth date =
    { year = Date.year date, month = Date.month date }


{-| The first day of a year-month, Cally's `PlainYearMonth.toPlainDate`.
-}
toDate : YearMonth -> Date
toDate { year, month } =
    Date.fromCalendarDate year month 1


{-| The last day of a year-month.
-}
endOfMonth : YearMonth -> Date
endOfMonth yearMonth =
    Date.add Date.Days -1 (toDate (addMonths 1 yearMonth))


{-| Shift a year-month, Cally's `PlainYearMonth.add`.
-}
addMonths : Int -> YearMonth -> YearMonth
addMonths months yearMonth =
    toYearMonth (Date.add Date.Months months (toDate yearMonth))


{-| Whole months from `a` to `b`, Cally's `diffInMonths`.
-}
diffInMonths : YearMonth -> YearMonth -> Int
diffInMonths a b =
    (b.year - a.year) * 12 + (monthNumber b.month - monthNumber a.month)


compareYearMonth : YearMonth -> YearMonth -> Order
compareYearMonth a b =
    compare ( a.year, monthNumber a.month ) ( b.year, monthNumber b.month )


monthNumber : Month -> Int
monthNumber =
    Date.monthToNumber


{-| `0` for Sunday through `6` for Saturday, matching `Date.getUTCDay` which
Cally uses for `firstDayOfWeek` and the `day-N` part.
-}
weekdayIndex : Weekday -> Int
weekdayIndex weekday =
    modBy 7 (Date.weekdayToNumber weekday)


{-| `weekdayIndex` of a date.
-}
dayNumber : Date -> Int
dayNumber date =
    modBy 7 (Date.weekdayNumber date)


startOfWeek : Weekday -> Date -> Date
startOfWeek firstDayOfWeek date =
    Date.add Date.Days
        -(modBy 7 (dayNumber date - weekdayIndex firstDayOfWeek))
        date


endOfWeek : Weekday -> Date -> Date
endOfWeek firstDayOfWeek date =
    Date.add Date.Days 6 (startOfWeek firstDayOfWeek date)


{-| Ensure a date is within range, returning `min` or `max` when it is not.
-}
clamp : Maybe Date -> Maybe Date -> Date -> Date
clamp min max date =
    case ( min, max ) of
        ( Just lo, _ ) ->
            if Date.compare date lo == LT then
                lo

            else
                clamp Nothing max date

        ( Nothing, Just hi ) ->
            if Date.compare date hi == GT then
                hi

            else
                date

        ( Nothing, Nothing ) ->
            date


inRange : Maybe Date -> Maybe Date -> Date -> Bool
inRange min max date =
    clamp min max date == date


{-| Every week that a month grid shows, Cally's `getViewOfMonth`.
-}
viewOfMonth : Weekday -> YearMonth -> List (List Date)
viewOfMonth firstDayOfWeek yearMonth =
    let
        end : Date
        end =
            endOfWeek firstDayOfWeek (endOfMonth yearMonth)
    in
    weeksFrom end (startOfWeek firstDayOfWeek (toDate yearMonth)) []


weeksFrom : Date -> Date -> List (List Date) -> List (List Date)
weeksFrom end start acc =
    if Date.compare start end == LT then
        weeksFrom end
            (Date.add Date.Days 7 start)
            (List.map (\i -> Date.add Date.Days i start) (List.range 0 6) :: acc)

    else
        List.reverse acc


{-| ISO 8601 week number, Cally's `getWeekNumber`.
-}
weekNumber : Date -> Int
weekNumber =
    Date.weekNumber
