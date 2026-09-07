module Tests.SmokeTest exposing (suite)

{-| Proof that the harness in `Tests.Helpers` works, plus the locale and week
number facts everything else depends on.

These are not ported upstream cases; the ported suites live in their own
modules.

-}

import Cally.Date
import Cally.Internal.Calendar as Calendar
import Cally.Internal.Value as Value
import Cally.Locale as Locale
import Cally.Multi
import Cally.Range
import Cally.SelectMonth
import Cally.SelectYear
import Expect
import Html.Attributes
import Test exposing (Test, describe, test)
import Test.Html.Query as Query
import Test.Html.Selector as Selector
import Tests.Helpers as Helpers exposing (DateEvent(..), MultiEvent(..), RangeEvent(..), date, dateConfig)
import Time


suite : Test
suite =
    describe "harness"
        [ describe "mouse interaction"
            [ test "selecting a day fires onChange" <|
                \_ ->
                    let
                        model : Cally.Date.Model
                        model =
                            Cally.Date.init Helpers.dateConfig Nothing
                    in
                    Helpers.runDate Helpers.dateConfig Nothing model (Helpers.clickDay "5 January")
                        |> Result.map .events
                        |> Expect.equal
                            (Ok
                                [ DateChanged (Just (date "2026-01-05"))
                                , DateFocused (date "2026-01-05")
                                ]
                            )
            , test "the events describe themselves" <|
                \_ ->
                    let
                        model : Cally.Date.Model
                        model =
                            Cally.Date.init Helpers.dateConfig Nothing
                    in
                    Helpers.runDate Helpers.dateConfig Nothing model (Helpers.clickDay "5 January")
                        |> Result.map (.events >> List.map Helpers.describeDate)
                        |> Expect.equal (Ok [ "changed 2026-01-05", "focused 2026-01-05" ])
            , test "a first click on a range starts one" <|
                \_ ->
                    let
                        model : Cally.Range.Model
                        model =
                            Cally.Range.init Helpers.rangeConfig Nothing
                    in
                    Helpers.runRange Helpers.rangeConfig Nothing model (Helpers.clickDay "5 January")
                        |> Result.map .events
                        |> Expect.equal
                            (Ok
                                [ RangeStarted (date "2026-01-05")
                                , RangeFocused (date "2026-01-05")
                                ]
                            )
            , test "hovering while drawing a range describes itself" <|
                \_ ->
                    let
                        model : Cally.Range.Model
                        model =
                            Cally.Range.init Helpers.rangeConfig Nothing
                    in
                    Helpers.runRange Helpers.rangeConfig Nothing model (Helpers.hoverDay "8 January")
                        |> Result.map (.events >> List.map Helpers.describeRange)
                        |> Expect.equal (Ok [])
            , test "clicking a day in a multi picker adds it" <|
                \_ ->
                    let
                        model : Cally.Multi.Model
                        model =
                            Cally.Multi.init Helpers.multiConfig []
                    in
                    Helpers.runMulti Helpers.multiConfig [] model (Helpers.clickDay "5 January")
                        |> Result.map .events
                        |> Expect.equal
                            (Ok
                                [ MultiChanged [ date "2026-01-05" ]
                                , MultiFocused (date "2026-01-05")
                                ]
                            )
            , test "multi events describe themselves" <|
                \_ ->
                    let
                        model : Cally.Multi.Model
                        model =
                            Cally.Multi.init Helpers.multiConfig []
                    in
                    Helpers.runMulti Helpers.multiConfig [] model (Helpers.clickDay "5 January")
                        |> Result.map (.events >> List.map Helpers.describeMulti)
                        |> Expect.equal (Ok [ "changed 2026-01-05", "focused 2026-01-05" ])
            , test "today is selected as the focused day" <|
                \_ ->
                    Cally.Date.init Helpers.dateConfig Nothing
                        |> Helpers.focusedDateOf
                        |> Expect.equal Helpers.today
            , test "selecting a day asks for focus" <|
                \_ ->
                    let
                        model : Cally.Date.Model
                        model =
                            Cally.Date.init Helpers.dateConfig Nothing
                    in
                    Helpers.runDate Helpers.dateConfig Nothing model (Helpers.clickDay "5 January")
                        |> Result.map .focus
                        |> Expect.equal (Ok (Just Cally.Date.Day))
            ]
        , describe "keyboard interaction"
            [ test "ArrowRight moves the roving tabindex forward one day" <|
                \_ ->
                    let
                        model : Cally.Date.Model
                        model =
                            Cally.Date.init Helpers.dateConfig Nothing
                    in
                    Helpers.runDate Helpers.dateConfig Nothing model (Helpers.keyDown "ArrowRight" { shift = False })
                        |> Result.map
                            (\outcome ->
                                Helpers.renderDate Helpers.dateConfig Nothing outcome.model
                                    |> Helpers.query
                                    |> Helpers.focusedDay
                                    |> Query.has [ Helpers.ariaLabel "16 January" ]
                            )
                        |> Result.withDefault (Expect.fail "no keydown handler")
            , test "ArrowRight moves the focused date forward one day" <|
                \_ ->
                    let
                        model : Cally.Date.Model
                        model =
                            Cally.Date.init Helpers.dateConfig Nothing
                    in
                    Helpers.runDate Helpers.dateConfig Nothing model (Helpers.keyDown "ArrowRight" { shift = False })
                        |> Result.map (.model >> Helpers.focusedDateOf)
                        |> Expect.equal (Ok (date "2026-01-16"))
            ]
        , describe "pagination"
            [ test "the previous button moves the heading back a month" <|
                \_ ->
                    let
                        model : Cally.Date.Model
                        model =
                            Cally.Date.init Helpers.dateConfig Nothing
                    in
                    Helpers.runDate Helpers.dateConfig Nothing model Helpers.clickPrevious
                        |> Result.map
                            (\outcome ->
                                Helpers.renderDate Helpers.dateConfig Nothing outcome.model
                                    |> Helpers.query
                                    |> Helpers.liveHeading
                                    |> Query.has [ Selector.text "December 2025" ]
                            )
                        |> Result.withDefault (Expect.fail "no click handler")
            , test "the previous button moves the month heading back a month" <|
                \_ ->
                    let
                        model : Cally.Date.Model
                        model =
                            Cally.Date.init Helpers.dateConfig Nothing
                    in
                    Helpers.runDate Helpers.dateConfig Nothing model Helpers.clickPrevious
                        |> Result.map
                            (\outcome ->
                                Helpers.renderDate Helpers.dateConfig Nothing outcome.model
                                    |> Helpers.query
                                    |> Helpers.monthHeading 0
                                    |> Query.has [ Selector.text "December" ]
                            )
                        |> Result.withDefault (Expect.fail "no click handler")
            , test "the previous button fires onPageChange with the new bounds" <|
                \_ ->
                    let
                        model : Cally.Date.Model
                        model =
                            Cally.Date.init Helpers.dateConfig Nothing
                    in
                    Helpers.stepMsgs (Cally.Date.updateWith Helpers.dateConfig Nothing)
                        [ Cally.Date.previous ]
                        model
                        |> .events
                        |> Expect.equal
                            [ DateFocused (date "2025-12-15")
                            , DatePaged ( date "2025-12-01", date "2025-12-31" )
                            ]
            ]
        , describe "selectors"
            [ test "a day carries the parts Cally gives it" <|
                \_ ->
                    Helpers.renderDate Helpers.dateConfig Nothing (Cally.Date.init Helpers.dateConfig Nothing)
                        |> Helpers.query
                        |> Helpers.dayNamed "15 January"
                        |> Query.has [ Helpers.part [ "button", "day", "day-4", "today" ] ]
            , test "the selected day is the only pressed one" <|
                \_ ->
                    let
                        value : Cally.Date.Value
                        value =
                            Just (date "2026-01-05")
                    in
                    Helpers.renderDate Helpers.dateConfig value (Cally.Date.init Helpers.dateConfig value)
                        |> Helpers.query
                        |> Helpers.selectedDays
                        |> Query.each (Query.has [ Helpers.ariaPressed True, Helpers.ariaLabel "5 January" ])
            , test "the visible heading is the year alone" <|
                \_ ->
                    Helpers.renderDate Helpers.dateConfig Nothing (Cally.Date.init Helpers.dateConfig Nothing)
                        |> Helpers.query
                        |> Helpers.visibleHeading
                        |> Query.has [ Selector.text "2026" ]
            , test "the next button pages forward" <|
                \_ ->
                    let
                        model : Cally.Date.Model
                        model =
                            Cally.Date.init Helpers.dateConfig Nothing
                    in
                    Helpers.runDate Helpers.dateConfig Nothing model Helpers.clickNext
                        |> Result.map
                            (\outcome ->
                                Helpers.renderDate Helpers.dateConfig Nothing outcome.model
                                    |> Helpers.query
                                    |> Helpers.monthHeading 0
                                    |> Query.has [ Selector.text "February" ]
                            )
                        |> Result.withDefault (Expect.fail "no click handler")
            , test "the previous button is disabled when the page holds min" <|
                \_ ->
                    let
                        config : Cally.Date.Config DateEvent
                        config =
                            { dateConfig | min = Just (date "2026-01-01") }
                    in
                    Helpers.renderDate config Nothing (Cally.Date.init config Nothing)
                        |> Helpers.query
                        |> Helpers.previousButton
                        |> Query.has [ Helpers.part [ "button", "previous", "disabled" ] ]
            , test "the next button is not disabled without a max" <|
                \_ ->
                    Helpers.renderDate Helpers.dateConfig Nothing (Cally.Date.init Helpers.dateConfig Nothing)
                        |> Helpers.query
                        |> Helpers.nextButton
                        |> Query.has [ Helpers.part [ "button", "next" ] ]
            , test "two months render two grids" <|
                \_ ->
                    let
                        config : Cally.Date.Config DateEvent
                        config =
                            { dateConfig | months = 2 }
                    in
                    Cally.Date.view config Nothing (Cally.Date.init config Nothing) (Helpers.months 2)
                        |> Helpers.query
                        |> Helpers.monthTable 1
                        |> Query.has [ Selector.attribute (Html.Attributes.attribute "aria-labelledby" "cal-m1-h") ]
            , test "the year select moves the focused date" <|
                \_ ->
                    let
                        config : Cally.Date.Config DateEvent
                        config =
                            { dateConfig | heading = Just (Cally.SelectYear.view { maxYears = 20 }) }

                        model : Cally.Date.Model
                        model =
                            Cally.Date.init config Nothing
                    in
                    Helpers.runDate config Nothing model (Helpers.selectValue "cal-select-year" "2028")
                        |> Result.map (.model >> Helpers.focusedDateOf)
                        |> Expect.equal (Ok (date "2028-01-15"))
            , test "the month select is rendered by its label" <|
                \_ ->
                    let
                        config : Cally.Date.Config DateEvent
                        config =
                            { dateConfig | heading = Just (Cally.SelectMonth.view { formatMonth = Locale.MonthLong }) }
                    in
                    Helpers.renderDate config Nothing (Cally.Date.init config Nothing)
                        |> Helpers.query
                        |> Query.find [ Selector.tag "label" ]
                        |> Query.has [ Selector.text "Month" ]
            , test "a range picker renders its element" <|
                \_ ->
                    Helpers.renderRange Helpers.rangeConfig Nothing (Cally.Range.init Helpers.rangeConfig Nothing)
                        |> Helpers.query
                        |> Query.has [ Selector.tag "calendar-range" ]
            , test "a multi picker renders its element" <|
                \_ ->
                    Helpers.renderMulti Helpers.multiConfig [] (Cally.Multi.init Helpers.multiConfig [])
                        |> Helpers.query
                        |> Query.has [ Selector.tag "calendar-multi" ]
            ]

        -- Values below are copied from upstream/intl-fixture.json, which is
        -- generated from node's ICU by
        -- upstream/scripts/generate-intl-fixture.mjs.
        , describe "locale matches ICU"
            [ test "en-GB day label" <|
                \_ ->
                    Locale.enGB.dayLabel (date "2026-01-05")
                        |> Expect.equal "5 January"
            , test "en-US day label" <|
                \_ ->
                    Locale.enUS.dayLabel (date "2026-01-05")
                        |> Expect.equal "January 5"
            , test "en-GB narrow weekdays" <|
                \_ ->
                    List.map (Locale.enGB.weekdayName Locale.WeekdayNarrow)
                        [ Time.Mon, Time.Tue, Time.Wed, Time.Thu, Time.Fri, Time.Sat, Time.Sun ]
                        |> Expect.equal [ "M", "T", "W", "T", "F", "S", "S" ]
            , test "en-GB short weekdays" <|
                \_ ->
                    List.map (Locale.enGB.weekdayName Locale.WeekdayShort)
                        [ Time.Mon, Time.Sun ]
                        |> Expect.equal [ "Mon", "Sun" ]
            , test "en-GB shortens September to Sept, en-US to Sep" <|
                \_ ->
                    ( Locale.enGB.monthName Locale.MonthShort Time.Sep
                    , Locale.enUS.monthName Locale.MonthShort Time.Sep
                    )
                        |> Expect.equal ( "Sept", "Sep" )
            , test "a single month heading" <|
                \_ ->
                    Locale.enGB.yearMonthRange verbose
                        { year = 2026, month = Time.Jan }
                        { year = 2026, month = Time.Jan }
                        |> Expect.equal "January 2026"
            , test "a heading spanning months in one year shares the year" <|
                \_ ->
                    Locale.enGB.yearMonthRange verbose
                        { year = 2026, month = Time.Jan }
                        { year = 2026, month = Time.Feb }
                        |> Expect.equal "January\u{2009}–\u{2009}February 2026"
            , test "a heading spanning years repeats the year" <|
                \_ ->
                    Locale.enGB.yearMonthRange verbose
                        { year = 2023, month = Time.Dec }
                        { year = 2024, month = Time.Jan }
                        |> Expect.equal "December 2023\u{2009}–\u{2009}January 2024"
            , test "a year-only heading" <|
                \_ ->
                    Locale.enGB.yearMonthRange { year = Just Locale.YearNumeric, month = Nothing }
                        { year = 2023, month = Time.Dec }
                        { year = 2024, month = Time.Jan }
                        |> Expect.equal "2023\u{2009}–\u{2009}2024"
            , test "en-GB pads a numeric month, en-US does not" <|
                \_ ->
                    ( Locale.enGB.yearMonth numeric { year = 2026, month = Time.Jan }
                    , Locale.enUS.yearMonth numeric { year = 2026, month = Time.Jan }
                    )
                        |> Expect.equal ( "01/2026", "1/2026" )
            ]
        , describe "value strings"
            [ test "a date round-trips" <|
                \_ ->
                    Value.parseDate "2020-01-01"
                        |> Maybe.map Value.formatDate
                        |> Expect.equal (Just "2020-01-01")
            , test "an invalid date is dropped" <|
                \_ ->
                    List.map Value.parseDate [ "invalid", "2020-1-1", "2020-13-01", "2020-01-32" ]
                        |> Expect.equal [ Nothing, Nothing, Nothing, Nothing ]
            , test "a range round-trips" <|
                \_ ->
                    Value.parseRange "2020-01-01/2020-01-31"
                        |> Maybe.map Value.formatRange
                        |> Expect.equal (Just "2020-01-01/2020-01-31")
            , test "a half-parsed range is nothing" <|
                \_ ->
                    Value.parseRange "2020-01-01/nope"
                        |> Expect.equal Nothing
            , test "multi drops what it cannot parse" <|
                \_ ->
                    Value.parseMulti "2020-01-01 nope 2020-01-02"
                        |> Value.formatMulti
                        |> Expect.equal "2020-01-01 2020-01-02"
            ]

        -- Expected values computed from upstream's getWeekNumber in node.
        , describe "week numbers"
            [ test "match upstream getWeekNumber" <|
                \_ ->
                    List.map (Calendar.weekNumber << date)
                        [ "2026-01-01", "2025-12-29", "2024-12-30", "2027-01-01", "2021-01-03" ]
                        |> Expect.equal [ 1, 1, 1, 53, 53 ]
            ]
        ]


verbose : Locale.HeadingFormat
verbose =
    { year = Just Locale.YearNumeric, month = Just Locale.MonthLong }


numeric : Locale.HeadingFormat
numeric =
    { year = Just Locale.YearNumeric, month = Just Locale.MonthNumeric }
