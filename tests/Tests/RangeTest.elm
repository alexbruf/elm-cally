module Tests.RangeTest exposing (suite)

{-| `calendar-range/calendar-range.test.tsx`, ported.

Upstream drives the picker through `userEvent.keyboard`, tabbing onto the
next-page button and then the grid before pressing `Enter`. A native
`<button>` turns `Enter`/`Space` into a `click` event, and Cally never adds a
keydown handler of its own to the paging buttons or the day buttons'
selection -- only to their arrow-key navigation. So here, "press Enter on the
focused control" is `Helpers.clickNext` for paging and `Helpers.clickDay`
(on the day the arrow keys just landed the roving focus on) for selecting.

-}

import Cally.Internal.Calendar as Calendar
import Cally.Month
import Cally.Range
import Date exposing (Date)
import Expect
import Html exposing (Html)
import Test exposing (Test, describe, test)
import Test.Html.Query as Query
import Test.Html.Selector as Selector
import Tests.Helpers as Helpers exposing (RangeEvent(..), date, rangeConfig)


suite : Test
suite =
    -- SKIP "CalendarRange > is defined" reason: tests atomico/web-component mechanics
    describe "CalendarRange"
        [ describe "mouse interaction"
            [ test "can select a range: start -> end" <|
                \_ ->
                    let
                        value0 : Cally.Range.Value
                        value0 =
                            Just ( date "2020-01-01", date "2020-01-01" )

                        model0 : Cally.Range.Model
                        model0 =
                            Cally.Range.init rangeConfig value0

                        result : Result String RangeState
                        result =
                            Ok { model = model0, events = [] }
                                |> andRun rangeConfig value0 Helpers.clickNext
                                |> andRun rangeConfig value0 Helpers.clickNext
                                |> andRun rangeConfig value0 Helpers.clickNext
                                |> andRun rangeConfig value0 (Helpers.clickDay "19 April")
                                |> andRun rangeConfig value0 (Helpers.clickDay "22 April")
                    in
                    result
                        |> Result.map (.events >> changedRanges)
                        |> Expect.equal (Ok [ Just ( date "2020-04-19", date "2020-04-22" ) ])
            , test "can select a range: end -> start" <|
                \_ ->
                    let
                        value0 : Cally.Range.Value
                        value0 =
                            Just ( date "2020-01-01", date "2020-01-01" )

                        model0 : Cally.Range.Model
                        model0 =
                            Cally.Range.init rangeConfig value0

                        result : Result String RangeState
                        result =
                            Ok { model = model0, events = [] }
                                |> andRun rangeConfig value0 Helpers.clickNext
                                |> andRun rangeConfig value0 Helpers.clickNext
                                |> andRun rangeConfig value0 Helpers.clickNext
                                |> andRun rangeConfig value0 (Helpers.clickDay "22 April")
                                |> andRun rangeConfig value0 (Helpers.clickDay "19 April")
                    in
                    result
                        |> Result.map (.events >> changedRanges)
                        |> Expect.equal (Ok [ Just ( date "2020-04-19", date "2020-04-22" ) ])
            ]
        , describe "keyboard interaction"
            [ test "can select a range: start -> end" <|
                \_ ->
                    let
                        value0 : Cally.Range.Value
                        value0 =
                            Just ( date "2020-01-01", date "2020-01-01" )

                        model0 : Cally.Range.Model
                        model0 =
                            Cally.Range.init rangeConfig value0

                        result : Result String RangeState
                        result =
                            Ok { model = model0, events = [] }
                                |> andRun rangeConfig value0 Helpers.clickNext
                                |> andRun rangeConfig value0 Helpers.clickNext
                                |> andRun rangeConfig value0 Helpers.clickNext
                                -- select 19th: down, down, right x4
                                |> andRun rangeConfig value0 (Helpers.keyDown "ArrowDown" { shift = False })
                                |> andRun rangeConfig value0 (Helpers.keyDown "ArrowDown" { shift = False })
                                |> andRun rangeConfig value0 (Helpers.keyDown "ArrowRight" { shift = False })
                                |> andRun rangeConfig value0 (Helpers.keyDown "ArrowRight" { shift = False })
                                |> andRun rangeConfig value0 (Helpers.keyDown "ArrowRight" { shift = False })
                                |> andRun rangeConfig value0 (Helpers.keyDown "ArrowRight" { shift = False })
                                |> andRun rangeConfig value0 (Helpers.clickDay "19 April")
                                -- select 22nd: right x3
                                |> andRun rangeConfig value0 (Helpers.keyDown "ArrowRight" { shift = False })
                                |> andRun rangeConfig value0 (Helpers.keyDown "ArrowRight" { shift = False })
                                |> andRun rangeConfig value0 (Helpers.keyDown "ArrowRight" { shift = False })
                                |> andRun rangeConfig value0 (Helpers.clickDay "22 April")
                    in
                    result
                        |> Result.map (.events >> changedRanges)
                        |> Expect.equal (Ok [ Just ( date "2020-04-19", date "2020-04-22" ) ])
            , test "can select a range: end -> start" <|
                \_ ->
                    let
                        value0 : Cally.Range.Value
                        value0 =
                            Just ( date "2020-01-01", date "2020-01-01" )

                        model0 : Cally.Range.Model
                        model0 =
                            Cally.Range.init rangeConfig value0

                        result : Result String RangeState
                        result =
                            Ok { model = model0, events = [] }
                                |> andRun rangeConfig value0 Helpers.clickNext
                                |> andRun rangeConfig value0 Helpers.clickNext
                                |> andRun rangeConfig value0 Helpers.clickNext
                                -- select 22nd: down x3
                                |> andRun rangeConfig value0 (Helpers.keyDown "ArrowDown" { shift = False })
                                |> andRun rangeConfig value0 (Helpers.keyDown "ArrowDown" { shift = False })
                                |> andRun rangeConfig value0 (Helpers.keyDown "ArrowDown" { shift = False })
                                |> andRun rangeConfig value0 (Helpers.clickDay "22 April")
                                -- select 19th: left x3
                                |> andRun rangeConfig value0 (Helpers.keyDown "ArrowLeft" { shift = False })
                                |> andRun rangeConfig value0 (Helpers.keyDown "ArrowLeft" { shift = False })
                                |> andRun rangeConfig value0 (Helpers.keyDown "ArrowLeft" { shift = False })
                                |> andRun rangeConfig value0 (Helpers.clickDay "19 April")
                    in
                    result
                        |> Result.map (.events >> changedRanges)
                        |> Expect.equal (Ok [ Just ( date "2020-04-19", date "2020-04-22" ) ])
            ]
        , describe "events"
            [ test "raises a focusday event" <|
                \_ ->
                    let
                        value0 : Cally.Range.Value
                        value0 =
                            Just ( date "2022-01-01", date "2022-01-01" )

                        model0 : Cally.Range.Model
                        model0 =
                            Cally.Range.init rangeConfig value0
                    in
                    Helpers.runRange rangeConfig value0 model0 Helpers.clickNext
                        |> Result.map (.events >> focusedDates)
                        |> Expect.equal (Ok [ date "2022-02-01" ])
            , test "raises a change event" <|
                \_ ->
                    let
                        value0 : Cally.Range.Value
                        value0 =
                            Just ( date "2022-01-01", date "2022-01-01" )

                        model0 : Cally.Range.Model
                        model0 =
                            Cally.Range.init rangeConfig value0

                        result : Result String RangeState
                        result =
                            Ok { model = model0, events = [] }
                                |> andRun rangeConfig value0 Helpers.clickPrevious
                                |> Result.map resetEvents
                                |> andRun rangeConfig value0 (Helpers.clickDay "31 December")
                                |> andRun rangeConfig value0 (Helpers.clickDay "30 December")
                    in
                    result
                        |> Result.map (.events >> changedRanges)
                        |> Expect.equal (Ok [ Just ( date "2021-12-30", date "2021-12-31" ) ])
            , test "raises rangestart and rangeend events" <|
                \_ ->
                    let
                        value0 : Cally.Range.Value
                        value0 =
                            Just ( date "2022-01-01", date "2022-01-01" )

                        model0 : Cally.Range.Model
                        model0 =
                            Cally.Range.init rangeConfig value0

                        afterPrevious : Result String RangeState
                        afterPrevious =
                            Ok { model = model0, events = [] }
                                |> andRun rangeConfig value0 Helpers.clickPrevious
                                |> Result.map resetEvents

                        afterFirstClick : Result String RangeState
                        afterFirstClick =
                            afterPrevious
                                |> andRun rangeConfig value0 (Helpers.clickDay "31 December")

                        afterSecondClick : Result String RangeState
                        afterSecondClick =
                            afterFirstClick
                                |> Result.map resetEvents
                                |> andRun rangeConfig value0 (Helpers.clickDay "30 December")
                    in
                    Result.map2
                        (\first second ->
                            ( ( startedDates first.events, endedDates first.events )
                            , ( startedDates second.events, endedDates second.events )
                            )
                        )
                        afterFirstClick
                        afterSecondClick
                        |> Expect.equal
                            (Ok
                                ( ( [ date "2021-12-31" ], [] )
                                , ( [], [ date "2021-12-30" ] )
                                )
                            )
            ]
        , describe "focused date"
            [ test "defaults to the first date in the range if not set" <|
                \_ ->
                    let
                        value : Cally.Range.Value
                        value =
                            Just ( date "2020-01-05", date "2020-01-10" )

                        model : Cally.Range.Model
                        model =
                            Cally.Range.init rangeConfig value
                    in
                    Helpers.renderRange rangeConfig value model
                        |> Helpers.query
                        |> Helpers.focusedDay
                        |> Query.has [ Helpers.ariaLabel "5 January" ]
            ]
        , describe "tentative date"
            [ test "can be set" <|
                \_ ->
                    let
                        model : Cally.Range.Model
                        model =
                            Cally.Range.init rangeConfig Nothing
                                |> Cally.Range.focusDate rangeConfig (date "2024-04-01")
                                |> (\m -> { m | tentative = Just (date "2024-04-19") })
                    in
                    Helpers.renderRange rangeConfig Nothing model
                        |> Helpers.query
                        |> Helpers.dayNamed "19 April"
                        |> Query.has
                            [ Helpers.ariaPressed True
                            , Helpers.part (partsFor (date "2024-04-19") [ "selected", "range-start", "range-end" ])
                            ]
            , test "can be cleared" <|
                \_ ->
                    let
                        value : Cally.Range.Value
                        value =
                            Nothing

                        model0 : Cally.Range.Model
                        model0 =
                            Cally.Range.init rangeConfig Nothing
                                |> Cally.Range.focusDate rangeConfig (date "2024-04-01")
                    in
                    case Helpers.runRange rangeConfig value model0 (Helpers.clickDay "19 April") of
                        Err err ->
                            Expect.fail err

                        Ok outcome1 ->
                            case
                                Helpers.runRange rangeConfig
                                    value
                                    outcome1.model
                                    (Helpers.keyDown "ArrowRight" { shift = False })
                            of
                                Err err ->
                                    Expect.fail err

                                Ok outcome2 ->
                                    let
                                        model2 : Cally.Range.Model
                                        model2 =
                                            outcome2.model

                                        renderedBefore : Query.Single RangeEvent
                                        renderedBefore =
                                            Helpers.renderRange rangeConfig value model2
                                                |> Helpers.query

                                        cleared : Cally.Range.Model
                                        cleared =
                                            { model2 | tentative = Nothing, hovered = Nothing }

                                        renderedAfter : Query.Single RangeEvent
                                        renderedAfter =
                                            Helpers.renderRange rangeConfig value cleared
                                                |> Helpers.query
                                    in
                                    Expect.all
                                        [ \_ ->
                                            outcome1.model.tentative
                                                |> Expect.equal (Just (date "2024-04-19"))
                                        , \_ ->
                                            renderedBefore
                                                |> Helpers.dayNamed "19 April"
                                                |> Query.has
                                                    [ Helpers.ariaPressed True
                                                    , Helpers.part (partsFor (date "2024-04-19") [ "selected", "range-start" ])
                                                    ]
                                        , \_ ->
                                            renderedBefore
                                                |> Helpers.dayNamed "20 April"
                                                |> Query.has
                                                    [ Helpers.ariaPressed True
                                                    , Helpers.part (partsFor (date "2024-04-20") [ "selected", "range-end" ])
                                                    ]
                                        , \_ ->
                                            renderedAfter
                                                |> Helpers.selectedDays
                                                |> Query.count (Expect.equal 0)
                                        ]
                                        ()
            ]
        , describe "grid"
            [ test "allows arbitrary DOM structure" <|
                \_ ->
                    let
                        value : Cally.Range.Value
                        value =
                            Just ( date "2020-01-05", date "2020-01-07" )

                        model : Cally.Range.Model
                        model =
                            Cally.Range.init rangeConfig value

                        rendered : Query.Single RangeEvent
                        rendered =
                            Cally.Range.view rangeConfig
                                value
                                model
                                [ \ctx ->
                                    Html.div []
                                        [ Html.div []
                                            [ Html.div [] [ Cally.Month.view { offset = 0 } ctx ] ]
                                        ]
                                ]
                                |> Helpers.query
                    in
                    Expect.all
                        [ \_ -> Helpers.monthHeading 0 rendered |> Query.has [ Selector.text "January" ]
                        , \_ -> Helpers.dayNamed "5 January" rendered |> Query.has [ Helpers.ariaPressed True ]
                        , \_ -> Helpers.dayNamed "6 January" rendered |> Query.has [ Helpers.ariaPressed True ]
                        , \_ -> Helpers.dayNamed "7 January" rendered |> Query.has [ Helpers.ariaPressed True ]
                        ]
                        ()
            ]
        ]



-- HELPERS (local to this module)


type alias RangeState =
    { model : Cally.Range.Model, events : List RangeEvent }


andRun :
    Cally.Range.Config RangeEvent
    -> Cally.Range.Value
    -> (Html RangeEvent -> Result String RangeEvent)
    -> Result String RangeState
    -> Result String RangeState
andRun config value interaction =
    Result.andThen
        (\state ->
            Helpers.runRange config value state.model interaction
                |> Result.map
                    (\next ->
                        { model = next.model, events = state.events ++ next.events }
                    )
        )


resetEvents : RangeState -> RangeState
resetEvents state =
    { state | events = [] }


changedRanges : List RangeEvent -> List Cally.Range.Value
changedRanges =
    List.filterMap
        (\event ->
            case event of
                RangeChanged value ->
                    Just value

                _ ->
                    Nothing
        )


startedDates : List RangeEvent -> List Date
startedDates =
    List.filterMap
        (\event ->
            case event of
                RangeStarted d ->
                    Just d

                _ ->
                    Nothing
        )


endedDates : List RangeEvent -> List Date
endedDates =
    List.filterMap
        (\event ->
            case event of
                RangeEnded d ->
                    Just d

                _ ->
                    Nothing
        )


focusedDates : List RangeEvent -> List Date
focusedDates =
    List.filterMap
        (\event ->
            case event of
                RangeFocused d ->
                    Just d

                _ ->
                    Nothing
        )


{-| The exact `part` token list a day button renders: `button day day-N` plus
whatever selection/state tokens apply, in source order. `extra` is the
selection tokens (`"selected"`, `"range-start"`, ...); neither `today` nor
`getDayParts` applies to any fixture in this module.
-}
partsFor : Date -> List String -> List String
partsFor d extra =
    [ "button", "day", "day-" ++ String.fromInt (Calendar.dayNumber d) ] ++ extra
