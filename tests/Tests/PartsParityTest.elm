module Tests.PartsParityTest exposing (suite)

{-| The elm-test half of the parts-parity snapshot (SPEC.md section 6,
CLAUDE.md "Parts parity snapshot").

The full, ordered, document-wide comparison lives outside elm-test entirely:
`upstream/scripts/check-parts-parity.mjs` diffs `upstream/parts-fixture.json`
(real Cally, captured by `capture-parts.mjs`) against
`upstream/parts-elm.json` (elm-cally, captured by `capture-elm-parts.mjs`
rendering `tests-browser/parity/Main.elm`) token by token, in document order,
and is what actually enforces "same `part` tokens in the same order" -- that
is not practical to reproduce with `Test.Html.Query`, which has no
document-order traversal.

What elm-test _can_ check directly, and does here: render each of the same
seven states with elm-cally's real API, and for every day button the fixture
recorded (`Tests.PartsFixture`, generated from `upstream/parts-fixture.json`),
confirm the day with that `aria-label` carries the exact `part` fixture
recorded, plus the live/visible headings, each month's own heading, and its
header cells' hidden/visible text. This is a fast, readable regression check
that runs with the rest of the suite; the JS-side comparison remains the
source of truth for order and full-tree coverage.

-}

import Cally.Context exposing (Context)
import Cally.Date
import Cally.Internal.Base as Base
import Cally.Locale as Locale
import Cally.Month
import Cally.Multi
import Cally.Range
import Cally.SelectMonth
import Cally.SelectYear
import Date exposing (Date)
import Expect
import Html exposing (Html)
import Html.Attributes as Attr
import Test exposing (Test, describe, test)
import Test.Html.Query as Query
import Test.Html.Selector as Selector
import Tests.Helpers as Helpers
import Tests.PartsFixture as Fixture
import Time


suite : Test
suite =
    describe "parts parity (upstream/parts-fixture.json)"
        [ checkState "date-basic" dateBasic
        , checkState "date-disallowed-parts" dateDisallowedParts
        , checkState "range-value" rangeValue
        , checkState "range-tentative-hover" rangeTentativeHover
        , checkState "multi-value" multiValue
        , checkState "date-two-months" dateTwoMonths
        , checkState "date-with-selects" dateWithSelects
        ]



-- FIXTURES (mirrors upstream/scripts/capture-parts.mjs's STATES, and
-- tests-browser/parity/Main.elm, which captures the elm-cally side of the
-- same states for the JS-side comparison)


today : Date
today =
    Helpers.date "2026-01-15"


months : Int -> List (Context msg -> Html msg)
months count =
    List.map (\offset -> Cally.Month.view { offset = offset }) (List.range 0 (count - 1))



-- date-basic: value 2026-01-10, min 2026-01-05, max 2026-02-20,
-- show-outside-days, show-week-numbers.


dateBasic : Html Cally.Date.Msg
dateBasic =
    let
        base : Cally.Date.Config Cally.Date.Msg
        base =
            Cally.Date.defaultConfig
                { id = "date-basic", today = today, locale = Locale.enGB, toMsg = identity, onChange = always Cally.Date.previous }

        config : Cally.Date.Config Cally.Date.Msg
        config =
            { base
                | min = Just (Helpers.date "2026-01-05")
                , max = Just (Helpers.date "2026-02-20")
                , showOutsideDays = True
                , showWeekNumbers = True
            }

        value : Cally.Date.Value
        value =
            Just (Helpers.date "2026-01-10")
    in
    Cally.Date.view config value (Cally.Date.init config value) (months config.months)



-- date-disallowed-parts: no value, isDateDisallowed = weekends, getDayParts
-- "holiday" on 2026-01-01.


dateDisallowedParts : Html Cally.Date.Msg
dateDisallowedParts =
    let
        base : Cally.Date.Config Cally.Date.Msg
        base =
            Cally.Date.defaultConfig
                { id = "date-disallowed-parts", today = today, locale = Locale.enGB, toMsg = identity, onChange = always Cally.Date.previous }

        config : Cally.Date.Config Cally.Date.Msg
        config =
            { base
                | isDateDisallowed = \date -> Date.weekday date == Time.Sat || Date.weekday date == Time.Sun
                , getDayParts =
                    \date ->
                        if date == Helpers.date "2026-01-01" then
                            [ "holiday" ]

                        else
                            []
            }

        value : Cally.Date.Value
        value =
            Nothing
    in
    Cally.Date.view config value (Cally.Date.init config value) (months config.months)



-- range-value: value 2026-01-08/2026-01-12.


rangeValue : Html Cally.Range.Msg
rangeValue =
    let
        config : Cally.Range.Config Cally.Range.Msg
        config =
            Cally.Range.defaultConfig
                { id = "range-value", today = today, locale = Locale.enGB, toMsg = identity, onChange = always Cally.Range.previous }

        value : Cally.Range.Value
        value =
            Just ( Helpers.date "2026-01-08", Helpers.date "2026-01-12" )
    in
    Cally.Range.view config value (Cally.Range.init config value) (months config.months)



-- range-tentative-hover: no value; click "20 January" then hover
-- "24 January", reproduced with `updateWith` via `Context.onSelectDay` /
-- `.onHoverDay` (see tests-browser/parity/Main.elm for the same technique).


rangeTentativeHover : Html Cally.Range.Msg
rangeTentativeHover =
    let
        config : Cally.Range.Config Cally.Range.Msg
        config =
            Cally.Range.defaultConfig
                { id = "range-tentative-hover", today = today, locale = Locale.enGB, toMsg = identity, onChange = always Cally.Range.previous }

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
            (Cally.Range.updateWith config value (ctx.onSelectDay (Helpers.date "2026-01-20")) model0).model

        hovered : Cally.Range.Model
        hovered =
            (Cally.Range.updateWith config value (ctx.onHoverDay (Helpers.date "2026-01-24")) clicked).model
    in
    Cally.Range.view config value hovered (months config.months)



-- multi-value: value 2026-01-03 2026-01-09.


multiValue : Html Cally.Multi.Msg
multiValue =
    let
        config : Cally.Multi.Config Cally.Multi.Msg
        config =
            Cally.Multi.defaultConfig
                { id = "multi-value", today = today, locale = Locale.enGB, toMsg = identity, onChange = always Cally.Multi.previous }

        value : Cally.Multi.Value
        value =
            [ Helpers.date "2026-01-03", Helpers.date "2026-01-09" ]
    in
    Cally.Multi.view config value (Cally.Multi.init config value) (months config.months)



-- date-two-months: months = 2, value 2026-01-31, two rendered <calendar-month>.


dateTwoMonths : Html Cally.Date.Msg
dateTwoMonths =
    let
        base : Cally.Date.Config Cally.Date.Msg
        base =
            Cally.Date.defaultConfig
                { id = "date-two-months", today = today, locale = Locale.enGB, toMsg = identity, onChange = always Cally.Date.previous }

        config : Cally.Date.Config Cally.Date.Msg
        config =
            { base | months = 2 }

        value : Cally.Date.Value
        value =
            Just (Helpers.date "2026-01-31")
    in
    Cally.Date.view config value (Cally.Date.init config value) (months config.months)



-- date-with-selects: no value, heading = SelectYear + SelectMonth.


dateWithSelects : Html Cally.Date.Msg
dateWithSelects =
    let
        heading : Context Cally.Date.Msg -> Html Cally.Date.Msg
        heading context =
            Html.div []
                [ Cally.SelectYear.view { maxYears = 20 } context
                , Cally.SelectMonth.view { formatMonth = Locale.MonthLong } context
                ]

        base : Cally.Date.Config Cally.Date.Msg
        base =
            Cally.Date.defaultConfig
                { id = "date-with-selects", today = today, locale = Locale.enGB, toMsg = identity, onChange = always Cally.Date.previous }

        config : Cally.Date.Config Cally.Date.Msg
        config =
            { base | heading = Just heading }

        value : Cally.Date.Value
        value =
            Nothing
    in
    Cally.Date.view config value (Cally.Date.init config value) (months config.months)



-- ASSERTIONS


{-| States whose `texts.visibleHeading` fixture value elm-cally cannot
reproduce: real Cally's shadow DOM keeps the default heading's
`<div aria-hidden>` in the tree (inert, unrendered) even when a custom
heading is slotted over it; elm-cally has no shadow DOM, so when
`Config.heading` is `Just custom` that div is never rendered at all, and
there is nothing to check against. See `upstream/scripts/check-parts-parity.mjs`,
which documents and skips the same field for the same reason.
-}
statesWithoutVisibleHeading : List String
statesWithoutVisibleHeading =
    [ "date-with-selects" ]


{-| Node's ICU (`Cally.Locale.enGB`) and Chromium's ICU (real Cally, captured
by `capture-parts.mjs` in Playwright) render a `formatRange` separator with
different space-family characters around the en dash. The fixture, generated
from the Chromium capture, uses a plain space; rewrite it to the thin-space
form `Cally.Locale.enGB` actually produces before comparing, exactly like
`check-parts-parity.mjs`'s `normalizeText` does from the other direction.
-}
normalizeHeadingText : String -> String
normalizeHeadingText =
    String.replace " – " "\u{2009}–\u{2009}"


checkState : String -> Html msg -> Test
checkState name html =
    let
        fixture : Fixture.State
        fixture =
            fixtureFor name

        rendered : Query.Single msg
        rendered =
            Helpers.query html
    in
    describe name
        (foundFixtureTest name fixture
            :: dayPartTests rendered fixture
            ++ liveHeadingTest name rendered fixture
            ++ visibleHeadingTest name rendered fixture
            ++ List.concat (List.indexedMap (monthTests name rendered) fixture.texts.months)
        )


foundFixtureTest : String -> Fixture.State -> Test
foundFixtureTest name fixture =
    test "state exists in the fixture" <|
        \_ -> Expect.equal name fixture.name


fixtureFor : String -> Fixture.State
fixtureFor name =
    Fixture.states
        |> List.filter (\s -> s.name == name)
        |> List.head
        |> Maybe.withDefault
            { name = "(missing: " ++ name ++ ")"
            , parts = []
            , texts = { visibleHeading = Nothing, liveHeading = Nothing, months = [] }
            }


expectedPartFor : Fixture.State -> String -> Maybe String
expectedPartFor fixture key =
    fixture.parts
        |> List.filter (\p -> p.tag == "button" && p.key == key)
        |> List.head
        |> Maybe.map .part


dayPartTests : Query.Single msg -> Fixture.State -> List Test
dayPartTests rendered fixture =
    fixture.texts.months
        |> List.concatMap .days
        |> List.filterMap
            (\day ->
                Maybe.map2 (\label expected -> ( label, expected ))
                    day.ariaLabel
                    (expectedPartFor fixture day.key)
            )
        |> List.map
            (\( label, expectedPart ) ->
                test ("day \"" ++ label ++ "\" has part \"" ++ expectedPart ++ "\"") <|
                    \_ ->
                        rendered
                            |> Query.find
                                [ Selector.tag "button"
                                , Selector.attribute (Attr.attribute "aria-label" label)
                                ]
                            |> Query.has [ Selector.attribute (Attr.attribute "part" expectedPart) ]
            )


liveHeadingTest : String -> Query.Single msg -> Fixture.State -> List Test
liveHeadingTest name rendered fixture =
    case fixture.texts.liveHeading of
        Nothing ->
            []

        Just text ->
            [ test "live heading text" <|
                \_ ->
                    rendered
                        |> Query.find [ Selector.id (name ++ "-h") ]
                        |> Query.has [ Selector.text (normalizeHeadingText text) ]
            ]


visibleHeadingTest : String -> Query.Single msg -> Fixture.State -> List Test
visibleHeadingTest name rendered fixture =
    if List.member name statesWithoutVisibleHeading then
        []

    else
        case fixture.texts.visibleHeading of
            Nothing ->
                []

            Just text ->
                [ test "visible heading text" <|
                    \_ ->
                        rendered
                            |> Query.find [ Helpers.part [ "header" ] ]
                            |> Query.find [ Helpers.part [ "heading" ] ]
                            |> Query.find [ Selector.attribute (Attr.attribute "aria-hidden" "true") ]
                            |> Query.has [ Selector.text (normalizeHeadingText text) ]
                ]


{-| `monthText.heading` (a sibling of `<table>`, not a descendant, so it needs
`rendered`, not the per-month `table` scope `headerCellTest` uses) is found by
its stable id; the header cells are found scoped to the right month's table,
since the same weekday names appear in every rendered month.
-}
monthTests : String -> Query.Single msg -> Int -> Fixture.MonthText -> List Test
monthTests name rendered offset monthText =
    monthHeadingTest name rendered offset monthText
        ++ List.concatMap (headerCellTest offset (Helpers.monthTable offset rendered)) monthText.headers


monthHeadingTest : String -> Query.Single msg -> Int -> Fixture.MonthText -> List Test
monthHeadingTest name rendered offset monthText =
    case monthText.heading of
        Nothing ->
            []

        Just text ->
            [ test ("month " ++ String.fromInt offset ++ " heading text") <|
                \_ ->
                    rendered
                        |> Query.find [ Selector.id (Base.monthHeadingId name offset) ]
                        |> Query.has [ Selector.text (normalizeHeadingText text) ]
            ]


headerCellTest : Int -> Query.Single msg -> Fixture.Header -> List Test
headerCellTest offset table header =
    case ( header.hidden, header.visible ) of
        ( Just hidden, Just visible ) ->
            [ test ("month " ++ String.fromInt offset ++ " header \"" ++ hidden ++ "\"") <|
                \_ ->
                    table
                        |> Query.find
                            [ Selector.tag "th"
                            , Selector.containing [ Selector.class "vh", Selector.text hidden ]
                            ]
                        |> Query.has
                            [ Selector.containing
                                [ Selector.attribute (Attr.attribute "aria-hidden" "true")
                                , Selector.text visible
                                ]
                            ]
            ]

        _ ->
            []
