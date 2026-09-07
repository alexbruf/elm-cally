module Main exposing (main)

{-| The elm-cally side of the parts-parity snapshot (SPEC.md section 6).

Renders the same seven states as `upstream/scripts/capture-parts.mjs` (see
`STATES` there and `upstream/parts-fixture.json`), each into its own
`<div data-state="...">` with a picker whose `Config.id` equals the state
name, so `upstream/scripts/capture-elm-parts.mjs` can find it by
`document.getElementById(name)` and walk it with the same
`upstream/scripts/parts-walker.mjs` that walks real Cally.

Every state's `Model` is computed here with the real, public `init` /
`updateWith` / `context` functions -- no DOM, no simulated events -- because
`Msg` is opaque per picker but `Context.onSelectDay` / `.onHoverDay` are
`Config.toMsg` applied to it, so setting `toMsg = identity` turns them into
plain, constructible `Msg` values. `range-tentative-hover` reproduces "click
20 January, then hover 24 January" exactly that way.

There is nothing left to do at runtime: this program never receives a
message, so `main` renders once and stays put, which is all Playwright needs.

-}

import Cally.Context exposing (Context)
import Cally.Date
import Cally.Locale as Locale
import Cally.Month
import Cally.Multi
import Cally.Range
import Cally.SelectMonth
import Cally.SelectYear
import Date exposing (Date)
import Html exposing (Html)
import Html.Attributes as Attr
import Time



-- FIXTURES (mirrors upstream/scripts/capture-parts.mjs's STATES)


today : Date
today =
    d "2026-01-15"


d : String -> Date
d iso =
    Date.fromIsoString iso |> Result.withDefault (Date.fromRataDie 1)


months : Int -> List (Context msg -> Html msg)
months count =
    List.map (\offset -> Cally.Month.view { offset = offset }) (List.range 0 (count - 1))



-- MAIN


main : Html ()
main =
    Html.div []
        [ state "date-basic" dateBasic
        , state "date-disallowed-parts" dateDisallowedParts
        , state "range-value" rangeValue
        , state "range-tentative-hover" rangeTentativeHover
        , state "multi-value" multiValue
        , state "date-two-months" dateTwoMonths
        , state "date-with-selects" dateWithSelects
        ]


{-| The picker itself carries no `id` of its own (only its children's stable
DOM ids are prefixed with `Config.id`, same as a real `<calendar-date>`
custom element does not `id` itself -- the page author sets that from
outside). `capture-elm-parts.mjs` looks up each state by this wrapper's id.
-}
state : String -> Html msg -> Html ()
state name html =
    Html.div [ Attr.id name, Attr.attribute "data-state" name ]
        [ Html.map (always ()) html ]



-- date-basic: value 2026-01-10, min 2026-01-05, max 2026-02-20,
-- show-outside-days, show-week-numbers.


dateBasic : Html Cally.Date.Msg
dateBasic =
    let
        config : Cally.Date.Config Cally.Date.Msg
        config =
            let
                base : Cally.Date.Config Cally.Date.Msg
                base =
                    Cally.Date.defaultConfig
                        { id = "date-basic"
                        , today = today
                        , locale = Locale.enGB
                        , toMsg = identity
                        , onChange = always Cally.Date.previous
                        }
            in
            { base
                | min = Just (d "2026-01-05")
                , max = Just (d "2026-02-20")
                , showOutsideDays = True
                , showWeekNumbers = True
            }

        value : Cally.Date.Value
        value =
            Just (d "2026-01-10")

        model : Cally.Date.Model
        model =
            Cally.Date.init config value
    in
    Cally.Date.view config value model (months config.months)



-- date-disallowed-parts: no value, focused-date 2026-01-15 (already today),
-- isDateDisallowed = weekends, getDayParts "holiday" on 2026-01-01.


dateDisallowedParts : Html Cally.Date.Msg
dateDisallowedParts =
    let
        config : Cally.Date.Config Cally.Date.Msg
        config =
            let
                base : Cally.Date.Config Cally.Date.Msg
                base =
                    Cally.Date.defaultConfig
                        { id = "date-disallowed-parts"
                        , today = today
                        , locale = Locale.enGB
                        , toMsg = identity
                        , onChange = always Cally.Date.previous
                        }
            in
            { base
                | isDateDisallowed = isWeekend
                , getDayParts = getDayParts
            }

        isWeekend : Date -> Bool
        isWeekend date =
            Date.weekday date == Time.Sat || Date.weekday date == Time.Sun

        getDayParts : Date -> List String
        getDayParts date =
            if date == d "2026-01-01" then
                [ "holiday" ]

            else
                []

        value : Cally.Date.Value
        value =
            Nothing

        model : Cally.Date.Model
        model =
            Cally.Date.init config value
    in
    Cally.Date.view config value model (months config.months)



-- range-value: value 2026-01-08/2026-01-12.


rangeValue : Html Cally.Range.Msg
rangeValue =
    let
        config : Cally.Range.Config Cally.Range.Msg
        config =
            Cally.Range.defaultConfig
                { id = "range-value"
                , today = today
                , locale = Locale.enGB
                , toMsg = identity
                , onChange = always Cally.Range.previous
                }

        value : Cally.Range.Value
        value =
            Just ( d "2026-01-08", d "2026-01-12" )

        model : Cally.Range.Model
        model =
            Cally.Range.init config value
    in
    Cally.Range.view config value model (months config.months)



-- range-tentative-hover: no value; click "20 January" (sets tentative), then
-- hover "24 January" -- reproduced with `updateWith` via `Context.onSelectDay`
-- / `.onHoverDay`, which `toMsg = identity` turns into plain `Range.Msg`
-- values, exactly what a real click/mouseover would feed `updateWith`.


rangeTentativeHover : Html Cally.Range.Msg
rangeTentativeHover =
    let
        config : Cally.Range.Config Cally.Range.Msg
        config =
            Cally.Range.defaultConfig
                { id = "range-tentative-hover"
                , today = today
                , locale = Locale.enGB
                , toMsg = identity
                , onChange = always Cally.Range.previous
                }

        value : Cally.Range.Value
        value =
            Nothing

        model0 : Cally.Range.Model
        model0 =
            Cally.Range.init config value

        ctx : Context Cally.Range.Msg
        ctx =
            Cally.Range.context config value model0

        clicked : Cally.Range.Model
        clicked =
            (Cally.Range.updateWith config value (ctx.onSelectDay (d "2026-01-20")) model0).model

        hovered : Cally.Range.Model
        hovered =
            (Cally.Range.updateWith config value (ctx.onHoverDay (d "2026-01-24")) clicked).model
    in
    Cally.Range.view config value hovered (months config.months)



-- multi-value: value 2026-01-03 2026-01-09.


multiValue : Html Cally.Multi.Msg
multiValue =
    let
        config : Cally.Multi.Config Cally.Multi.Msg
        config =
            Cally.Multi.defaultConfig
                { id = "multi-value"
                , today = today
                , locale = Locale.enGB
                , toMsg = identity
                , onChange = always Cally.Multi.previous
                }

        value : Cally.Multi.Value
        value =
            [ d "2026-01-03", d "2026-01-09" ]

        model : Cally.Multi.Model
        model =
            Cally.Multi.init config value
    in
    Cally.Multi.view config value model (months config.months)



-- date-two-months: months = 2, value 2026-01-31, two rendered <calendar-month>.


dateTwoMonths : Html Cally.Date.Msg
dateTwoMonths =
    let
        config : Cally.Date.Config Cally.Date.Msg
        config =
            let
                base : Cally.Date.Config Cally.Date.Msg
                base =
                    Cally.Date.defaultConfig
                        { id = "date-two-months"
                        , today = today
                        , locale = Locale.enGB
                        , toMsg = identity
                        , onChange = always Cally.Date.previous
                        }
            in
            { base | months = 2 }

        value : Cally.Date.Value
        value =
            Just (d "2026-01-31")

        model : Cally.Date.Model
        model =
            Cally.Date.init config value
    in
    Cally.Date.view config value model (months config.months)



-- date-with-selects: no value, focused-date 2026-01-15 (already today),
-- heading = SelectYear + SelectMonth.


dateWithSelects : Html Cally.Date.Msg
dateWithSelects =
    let
        config : Cally.Date.Config Cally.Date.Msg
        config =
            let
                base : Cally.Date.Config Cally.Date.Msg
                base =
                    Cally.Date.defaultConfig
                        { id = "date-with-selects"
                        , today = today
                        , locale = Locale.enGB
                        , toMsg = identity
                        , onChange = always Cally.Date.previous
                        }
            in
            { base | heading = Just heading }

        heading : Context Cally.Date.Msg -> Html Cally.Date.Msg
        heading context =
            Html.div []
                [ Cally.SelectYear.view { maxYears = 20 } context
                , Cally.SelectMonth.view { formatMonth = Locale.MonthLong } context
                ]

        value : Cally.Date.Value
        value =
            Nothing

        model : Cally.Date.Model
        model =
            Cally.Date.init config value
    in
    Cally.Date.view config value model (months config.months)
