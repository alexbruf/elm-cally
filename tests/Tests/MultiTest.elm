module Tests.MultiTest exposing (suite)

{-| `calendar-multi/calendar-multi.test.tsx`, ported.

See `Tests.RangeTest` for why upstream's `Tab`/`Enter` sequences onto the
paging buttons become `Helpers.clickNext`/`clickPrevious` here, and why the
final `Enter` that selects a day becomes `Helpers.clickDay` on whichever day
the preceding arrow keys landed the roving focus on.

Unlike `Cally.Range`, `Cally.Multi`'s `SelectDay` toggle reads the `value`
argument it is given, so the local `andRun` here threads the picker's value
forward from each `MultiChanged` event, the way a real consumer's `value`
prop would follow `onChange`.

-}

import Cally.Month
import Cally.Multi
import Expect
import Html exposing (Html)
import Test exposing (Test, describe, test)
import Test.Html.Query as Query
import Test.Html.Selector as Selector
import Tests.Helpers as Helpers exposing (MultiEvent(..), date, multiConfig)


suite : Test
suite =
    -- SKIP "CalendarMulti > is defined" reason: tests atomico/web-component mechanics
    describe "CalendarMulti"
        [ describe "mouse interaction"
            [ test "can select a multiple days" <|
                \_ ->
                    let
                        value0 : Cally.Multi.Value
                        value0 =
                            [ date "2020-01-01", date "2020-01-03" ]

                        model0 : Cally.Multi.Model
                        model0 =
                            Cally.Multi.init multiConfig value0

                        afterFirst : Result String MultiState
                        afterFirst =
                            Ok { model = model0, value = value0, events = [] }
                                |> andRun Helpers.clickNext
                                |> andRun Helpers.clickNext
                                |> andRun Helpers.clickNext
                                |> Result.map resetEvents
                                |> andRun (Helpers.clickDay "19 April")

                        afterSecond : Result String MultiState
                        afterSecond =
                            afterFirst
                                |> Result.map resetEvents
                                |> andRun (Helpers.clickDay "22 April")

                        afterThird : Result String MultiState
                        afterThird =
                            afterSecond
                                |> Result.map resetEvents
                                |> andRun (Helpers.clickDay "22 April")
                    in
                    Result.map3 asTriple afterFirst afterSecond afterThird
                        |> Expect.equal
                            (Ok
                                ( ( value0 ++ [ date "2020-04-19" ]
                                  , [ value0 ++ [ date "2020-04-19" ] ]
                                  )
                                , ( value0 ++ [ date "2020-04-19", date "2020-04-22" ]
                                  , [ value0 ++ [ date "2020-04-19", date "2020-04-22" ] ]
                                  )
                                , ( value0 ++ [ date "2020-04-19" ]
                                  , [ value0 ++ [ date "2020-04-19" ] ]
                                  )
                                )
                            )
            ]
        , describe "keyboard interaction"
            [ test "can select multiple days" <|
                \_ ->
                    let
                        value0 : Cally.Multi.Value
                        value0 =
                            [ date "2020-01-01", date "2020-01-03" ]

                        model0 : Cally.Multi.Model
                        model0 =
                            Cally.Multi.init multiConfig value0

                        afterFirst : Result String MultiState
                        afterFirst =
                            Ok { model = model0, value = value0, events = [] }
                                |> andRun Helpers.clickNext
                                |> andRun Helpers.clickNext
                                |> andRun Helpers.clickNext
                                -- select 19th: down, down, right x4
                                |> andRun (Helpers.keyDown "ArrowDown" { shift = False })
                                |> andRun (Helpers.keyDown "ArrowDown" { shift = False })
                                |> andRun (Helpers.keyDown "ArrowRight" { shift = False })
                                |> andRun (Helpers.keyDown "ArrowRight" { shift = False })
                                |> andRun (Helpers.keyDown "ArrowRight" { shift = False })
                                |> andRun (Helpers.keyDown "ArrowRight" { shift = False })
                                |> Result.map resetEvents
                                |> andRun (Helpers.clickDay "19 April")

                        afterSecond : Result String MultiState
                        afterSecond =
                            afterFirst
                                |> Result.map resetEvents
                                -- select 22nd: right x3
                                |> andRun (Helpers.keyDown "ArrowRight" { shift = False })
                                |> andRun (Helpers.keyDown "ArrowRight" { shift = False })
                                |> andRun (Helpers.keyDown "ArrowRight" { shift = False })
                                |> Result.map resetEvents
                                |> andRun (Helpers.clickDay "22 April")

                        afterThird : Result String MultiState
                        afterThird =
                            afterSecond
                                -- deselect the 22nd: same focused day
                                |> Result.map resetEvents
                                |> andRun (Helpers.clickDay "22 April")
                    in
                    Result.map3 asTriple afterFirst afterSecond afterThird
                        |> Expect.equal
                            (Ok
                                ( ( value0 ++ [ date "2020-04-19" ]
                                  , [ value0 ++ [ date "2020-04-19" ] ]
                                  )
                                , ( value0 ++ [ date "2020-04-19", date "2020-04-22" ]
                                  , [ value0 ++ [ date "2020-04-19", date "2020-04-22" ] ]
                                  )
                                , ( value0 ++ [ date "2020-04-19" ]
                                  , [ value0 ++ [ date "2020-04-19" ] ]
                                  )
                                )
                            )
            ]
        , describe "events"
            [ test "raises a change event" <|
                \_ ->
                    let
                        value0 : Cally.Multi.Value
                        value0 =
                            [ date "2022-01-01", date "2022-01-03" ]

                        model0 : Cally.Multi.Model
                        model0 =
                            Cally.Multi.init multiConfig value0

                        afterFirst : Result String MultiState
                        afterFirst =
                            Ok { model = model0, value = value0, events = [] }
                                |> andRun Helpers.clickPrevious
                                |> Result.map resetEvents
                                |> andRun (Helpers.clickDay "31 December")

                        afterSecond : Result String MultiState
                        afterSecond =
                            afterFirst
                                |> Result.map resetEvents
                                |> andRun (Helpers.clickDay "30 December")
                    in
                    Result.map2
                        (\a b -> ( ( a.value, changedValues a.events ), ( b.value, changedValues b.events ) ))
                        afterFirst
                        afterSecond
                        |> Expect.equal
                            (Ok
                                ( ( value0 ++ [ date "2021-12-31" ]
                                  , [ value0 ++ [ date "2021-12-31" ] ]
                                  )
                                , ( value0 ++ [ date "2021-12-31", date "2021-12-30" ]
                                  , [ value0 ++ [ date "2021-12-31", date "2021-12-30" ] ]
                                  )
                                )
                            )
            ]
        , describe "focused date"
            [ test "defaults to the first date in the list if not set" <|
                \_ ->
                    let
                        value : Cally.Multi.Value
                        value =
                            [ date "2020-01-05", date "2020-01-10" ]

                        model : Cally.Multi.Model
                        model =
                            Cally.Multi.init multiConfig value
                    in
                    Helpers.renderMulti multiConfig value model
                        |> Helpers.query
                        |> Helpers.focusedDay
                        |> Query.has [ Helpers.ariaLabel "5 January" ]
            ]
        , describe "grid"
            [ test "allows arbitrary DOM structure" <|
                \_ ->
                    let
                        value : Cally.Multi.Value
                        value =
                            [ date "2020-01-05", date "2020-01-10" ]

                        model : Cally.Multi.Model
                        model =
                            Cally.Multi.init multiConfig value

                        rendered : Query.Single MultiEvent
                        rendered =
                            Cally.Multi.view multiConfig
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
                        , \_ -> Helpers.dayNamed "10 January" rendered |> Query.has [ Helpers.ariaPressed True ]
                        ]
                        ()
            ]
        ]



-- HELPERS (local to this module)


type alias MultiState =
    { model : Cally.Multi.Model, value : Cally.Multi.Value, events : List MultiEvent }


andRun :
    (Html MultiEvent -> Result String MultiEvent)
    -> Result String MultiState
    -> Result String MultiState
andRun interaction =
    Result.andThen
        (\state ->
            Helpers.runMulti multiConfig state.value state.model interaction
                |> Result.map
                    (\next ->
                        { model = next.model
                        , value = latestValue state.value next.events
                        , events = state.events ++ next.events
                        }
                    )
        )


resetEvents : MultiState -> MultiState
resetEvents state =
    { state | events = [] }


{-| The most recent `MultiChanged` payload in `events`, or `fallback` when
none fired -- how a consumer's `value` prop tracks `onChange`.
-}
latestValue : Cally.Multi.Value -> List MultiEvent -> Cally.Multi.Value
latestValue fallback events =
    events
        |> List.filterMap
            (\event ->
                case event of
                    MultiChanged v ->
                        Just v

                    _ ->
                        Nothing
            )
        |> List.reverse
        |> List.head
        |> Maybe.withDefault fallback


changedValues : List MultiEvent -> List Cally.Multi.Value
changedValues =
    List.filterMap
        (\event ->
            case event of
                MultiChanged v ->
                    Just v

                _ ->
                    Nothing
        )


asTriple :
    MultiState
    -> MultiState
    -> MultiState
    -> ( ( Cally.Multi.Value, List Cally.Multi.Value ), ( Cally.Multi.Value, List Cally.Multi.Value ), ( Cally.Multi.Value, List Cally.Multi.Value ) )
asTriple a b c =
    ( ( a.value, changedValues a.events )
    , ( b.value, changedValues b.events )
    , ( c.value, changedValues c.events )
    )
