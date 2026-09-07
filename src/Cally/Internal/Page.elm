module Cally.Internal.Page exposing
    ( Moved
    , Options
    , bounds
    , byStep
    , create
    , nextDisabled
    , previousDisabled
    , toFocus
    )

{-| A port of `usePagination` in `calendar-base/useCalendarBase.ts`.

Cally runs two `useEffect`s against each other: one moves the page when the
focused date leaves it, the other moves the focused date when the page moves
away from it. Both are folded into the two entry points here, so a single
message settles the pair in one step.

-}

import Cally.Context exposing (Page)
import Cally.Internal.Calendar as Calendar
import Cally.Locale exposing (YearMonth)
import Date exposing (Date)
import Time


{-| `step` is 1 when `pageBy` is `Single`, otherwise `months`.
-}
type alias Options =
    { months : Int
    , step : Int
    , min : Maybe Date
    , max : Maybe Date
    }


{-| Cally's `createPage`: a twelve-month page always starts in January.
-}
create : Int -> YearMonth -> Page
create months start =
    let
        actual : YearMonth
        actual =
            if months == 12 then
                { start | month = Time.Jan }

            else
                start
    in
    { start = actual, end = Calendar.addMonths (months - 1) actual }


contains : Int -> Page -> Date -> Bool
contains months page date =
    let
        diff : Int
        diff =
            Calendar.diffInMonths page.start (Calendar.toYearMonth date)
    in
    diff >= 0 && diff < months


{-| The first day of the page and the last day of the page, the payload of
elm-cally's `onPageChange`.
-}
bounds : Page -> ( Date, Date )
bounds page =
    ( Calendar.toDate page.start, Calendar.endOfMonth page.end )


previousDisabled : Options -> Page -> Bool
previousDisabled options page =
    case options.min of
        Just min ->
            contains options.months page min

        Nothing ->
            False


nextDisabled : Options -> Page -> Bool
nextDisabled options page =
    case options.max of
        Just max ->
            contains options.months page max

        Nothing ->
            False


{-| The result of settling a page and a focused date against each other.
`shifted` is `True` when the focused date had to move, which is Cally's `goto`
and therefore fires `focusday`.
-}
type alias Moved =
    { page : Page, focusedDate : Date, shifted : Bool }


{-| The focused date changed. Move the page to it if it left, then move the
focused date again if the new page still does not hold it.
-}
toFocus : Options -> Page -> Date -> Moved
toFocus options page date =
    if contains options.months page date then
        { page = page, focusedDate = date, shifted = False }

    else
        let
            diff : Int
            diff =
                Calendar.diffInMonths page.start (Calendar.toYearMonth date)

            by : Int
            by =
                if diff == -1 then
                    -options.step

                else if diff == options.months then
                    options.step

                else
                    floor (toFloat diff / toFloat options.months) * options.months
        in
        settle options (create options.months (Calendar.addMonths by page.start)) date


{-| The page moved by `by` months, which is what the previous and next buttons
do. Cally's `updatePageBy`.
-}
byStep : Options -> Page -> Date -> Int -> Moved
byStep options page focusedDate by =
    settle options
        (create options.months (Calendar.addMonths by page.start))
        focusedDate


settle : Options -> Page -> Date -> Moved
settle options page date =
    if contains options.months page date then
        { page = page, focusedDate = date, shifted = False }

    else
        { page = page
        , focusedDate =
            Date.add Date.Months
                (Calendar.diffInMonths (Calendar.toYearMonth date) page.start)
                date
        , shifted = True
        }
