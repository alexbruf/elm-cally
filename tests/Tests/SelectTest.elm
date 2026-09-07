module Tests.SelectTest exposing (suite)

{-| Ported from `calendar-year-month/calendar-select-year-month.test.tsx`.

Upstream mounts a `CalendarDate` with `CalendarSelectMonth`, `CalendarSelectYear`
and `CalendarMonth` as siblings. Here the two selects are slotted into the
picker's `heading` config, exactly as `CLAUDE.md` describes:

    heading =
        Just
            (\\ctx ->
                Html.div []
                    [ Cally.SelectYear.view { maxYears = 20 } ctx
                    , Cally.SelectMonth.view { formatMonth = MonthLong } ctx
                    ]
            )

Doing that replaces the picker's own visible heading, but the always-present
visually-hidden live heading (`<id>-h`, `Cally.Internal.Base.headingId`) is
unaffected -- it is exactly what upstream's `getCalendarHeading` reads (the
`[role=group]`'s `aria-labelledby` target), so it stands in for upstream's
heading assertions here.

Selecting a month or year fires `focusday`, which upstream's `CalendarMonth`
picks up as a page change. The elm-cally equivalent is running the resulting
`Cally.Date.Msg` through `updateWith` and re-rendering with the new `Model`.

-}

import Cally.Context exposing (Context)
import Cally.Date
import Cally.Locale as Locale
import Cally.SelectMonth
import Cally.SelectYear
import Date
import Expect
import Html exposing (Html)
import Html.Attributes as Attr
import Test exposing (Test, describe, test)
import Test.Html.Query as Query
import Test.Html.Selector as Selector
import Tests.Helpers as Helpers


suite : Test
suite =
    describe "CalendarSelectMonth / CalendarSelectYear"
        [ test "updates as the calendar changes" <|
            \_ ->
                let
                    value : Cally.Date.Value
                    value =
                        Just (Helpers.date "2025-12-15")

                    config : Cally.Date.Config Helpers.DateEvent
                    config =
                        defaultSelectConfig

                    model : Cally.Date.Model
                    model =
                        Cally.Date.init config value

                    before : Html Helpers.DateEvent
                    before =
                        Helpers.renderDate config value model
                in
                Expect.all
                    [ \_ -> expectSelectedValue monthSelectId "12" before
                    , \_ -> expectSelectedValue yearSelectId "2025" before
                    , \_ ->
                        runOrFail (Helpers.runDate config value model Helpers.clickNext)
                            (\outcome ->
                                let
                                    after : Html Helpers.DateEvent
                                    after =
                                        Helpers.renderDate config value outcome.model
                                in
                                Expect.all
                                    [ \_ -> expectSelectedValue monthSelectId "1" after
                                    , \_ -> expectSelectedValue yearSelectId "2026" after
                                    ]
                                    ()
                            )
                    ]
                    ()
        , test "can change the month" <|
            \_ ->
                let
                    value : Cally.Date.Value
                    value =
                        Just (Helpers.date "2025-12-15")

                    config : Cally.Date.Config Helpers.DateEvent
                    config =
                        defaultSelectConfig

                    model : Cally.Date.Model
                    model =
                        Cally.Date.init config value

                    before : Html Helpers.DateEvent
                    before =
                        Helpers.renderDate config value model
                in
                Expect.all
                    [ \_ -> expectSelectedValue monthSelectId "12" before
                    , \_ -> expectLiveHeading "December 2025" before
                    , \_ ->
                        runOrFail (Helpers.runDate config value model (Helpers.selectValue monthSelectId "11"))
                            (\outcome ->
                                let
                                    after : Html Helpers.DateEvent
                                    after =
                                        Helpers.renderDate config value outcome.model
                                in
                                Expect.all
                                    [ \_ -> expectSelectedValue monthSelectId "11" after
                                    , \_ -> expectLiveHeading "November 2025" after
                                    ]
                                    ()
                            )
                    ]
                    ()
        , test "can change the year" <|
            \_ ->
                let
                    value : Cally.Date.Value
                    value =
                        Just (Helpers.date "2025-12-15")

                    config : Cally.Date.Config Helpers.DateEvent
                    config =
                        defaultSelectConfig

                    model : Cally.Date.Model
                    model =
                        Cally.Date.init config value

                    before : Html Helpers.DateEvent
                    before =
                        Helpers.renderDate config value model
                in
                Expect.all
                    [ \_ -> expectSelectedValue yearSelectId "2025" before
                    , \_ -> expectLiveHeading "December 2025" before
                    , \_ ->
                        runOrFail (Helpers.runDate config value model (Helpers.selectValue yearSelectId "2026"))
                            (\outcome ->
                                let
                                    after : Html Helpers.DateEvent
                                    after =
                                        Helpers.renderDate config value outcome.model
                                in
                                Expect.all
                                    [ \_ -> expectSelectedValue yearSelectId "2026" after
                                    , \_ -> expectLiveHeading "December 2026" after
                                    ]
                                    ()
                            )
                    ]
                    ()
        , test "handles min and max dates" <|
            \_ ->
                let
                    value : Cally.Date.Value
                    value =
                        Just (Helpers.date "2025-06-01")

                    config : Cally.Date.Config Helpers.DateEvent
                    config =
                        { defaultSelectConfig
                            | min = Just (Helpers.date "2024-06-01")
                            , max = Just (Helpers.date "2026-02-01")
                        }

                    model : Cally.Date.Model
                    model =
                        Cally.Date.init config value

                    before : Html Helpers.DateEvent
                    before =
                        Helpers.renderDate config value model
                in
                Expect.all
                    [ \_ -> expectLabels (allYears 2024 2026) (optionsOf yearSelectId before)
                    , \_ ->
                        expectLabelsWithDisabled
                            (List.map (\label -> ( label, False )) monthNamesLong)
                            (optionsOf monthSelectId before)
                    , \_ ->
                        runOrFail (Helpers.runDate config value model (Helpers.selectValue yearSelectId "2024"))
                            (\outcome ->
                                let
                                    after : Html Helpers.DateEvent
                                    after =
                                        Helpers.renderDate config value outcome.model
                                in
                                expectLabelsWithDisabled
                                    (List.map2 Tuple.pair
                                        monthNamesLong
                                        [ True, True, True, True, True, False, False, False, False, False, False, False ]
                                    )
                                    (optionsOf monthSelectId after)
                            )
                    ]
                    ()
        , test "does not disable months with valid days when min is not first of month" <|
            \_ ->
                let
                    value : Cally.Date.Value
                    value =
                        Just (Helpers.date "2026-01-15")

                    config : Cally.Date.Config Helpers.DateEvent
                    config =
                        { defaultSelectConfig
                            | min = Just (Helpers.date "2026-01-02")
                            , max = Just (Helpers.date "2026-03-15")
                        }

                    model : Cally.Date.Model
                    model =
                        Cally.Date.init config value

                    html : Html Helpers.DateEvent
                    html =
                        Helpers.renderDate config value model
                in
                expectLabelsWithDisabled
                    (List.map2 Tuple.pair
                        monthNamesLong
                        [ False, False, False, True, True, True, True, True, True, True, True, True ]
                    )
                    (optionsOf monthSelectId html)
        , test "can render month names in long format" <|
            \_ ->
                let
                    value : Cally.Date.Value
                    value =
                        Just (Helpers.date "2025-12-15")

                    config : Cally.Date.Config Helpers.DateEvent
                    config =
                        configFor { maxYears = 20, formatMonth = Locale.MonthLong }

                    model : Cally.Date.Model
                    model =
                        Cally.Date.init config value

                    html : Html Helpers.DateEvent
                    html =
                        Helpers.renderDate config value model
                in
                expectLabels monthNamesLong (optionsOf monthSelectId html)
        , test "can render month names in short format" <|
            \_ ->
                let
                    value : Cally.Date.Value
                    value =
                        Just (Helpers.date "2025-12-15")

                    config : Cally.Date.Config Helpers.DateEvent
                    config =
                        configFor { maxYears = 20, formatMonth = Locale.MonthShort }

                    model : Cally.Date.Model
                    model =
                        Cally.Date.init config value

                    html : Html Helpers.DateEvent
                    html =
                        Helpers.renderDate config value model
                in
                expectLabels monthNamesShort (optionsOf monthSelectId html)
        , test "respects maxYears prop" <|
            \_ ->
                let
                    value : Cally.Date.Value
                    value =
                        Just (Helpers.date "2025-12-15")

                    config : Cally.Date.Config Helpers.DateEvent
                    config =
                        configFor { maxYears = 6, formatMonth = Locale.MonthLong }

                    model : Cally.Date.Model
                    model =
                        Cally.Date.init config value

                    html : Html Helpers.DateEvent
                    html =
                        Helpers.renderDate config value model
                in
                expectLabels (allYears 2022 2027) (optionsOf yearSelectId html)
        , test "centers years around current year when no min/max" <|
            \_ ->
                let
                    value : Cally.Date.Value
                    value =
                        Just (Helpers.date "2025-12-15")

                    config : Cally.Date.Config Helpers.DateEvent
                    config =
                        configFor { maxYears = 10, formatMonth = Locale.MonthLong }

                    model : Cally.Date.Model
                    model =
                        Cally.Date.init config value

                    html : Html Helpers.DateEvent
                    html =
                        Helpers.renderDate config value model
                in
                expectLabels (allYears 2020 2029) (optionsOf yearSelectId html)
        , test "respects min/max range when smaller than maxYears" <|
            \_ ->
                let
                    value : Cally.Date.Value
                    value =
                        Just (Helpers.date "2025-06-01")

                    config : Cally.Date.Config Helpers.DateEvent
                    config =
                        configWithBounds
                            { maxYears = 20
                            , formatMonth = Locale.MonthLong
                            , min = Just (Helpers.date "2024-01-01")
                            , max = Just (Helpers.date "2026-12-31")
                            }

                    model : Cally.Date.Model
                    model =
                        Cally.Date.init config value

                    html : Html Helpers.DateEvent
                    html =
                        Helpers.renderDate config value model
                in
                expectLabels (allYears 2024 2026) (optionsOf yearSelectId html)
        , test "constrains centered range when min is set" <|
            \_ ->
                let
                    value : Cally.Date.Value
                    value =
                        Just (Helpers.date "2025-01-01")

                    config : Cally.Date.Config Helpers.DateEvent
                    config =
                        configWithBounds
                            { maxYears = 10
                            , formatMonth = Locale.MonthLong
                            , min = Just (Helpers.date "2023-01-01")
                            , max = Nothing
                            }

                    model : Cally.Date.Model
                    model =
                        Cally.Date.init config value

                    html : Html Helpers.DateEvent
                    html =
                        Helpers.renderDate config value model
                in
                expectLabels (allYears 2023 2029) (optionsOf yearSelectId html)
        , test "constrains centered range when max is set" <|
            \_ ->
                let
                    value : Cally.Date.Value
                    value =
                        Just (Helpers.date "2025-12-31")

                    config : Cally.Date.Config Helpers.DateEvent
                    config =
                        configWithBounds
                            { maxYears = 10
                            , formatMonth = Locale.MonthLong
                            , min = Nothing
                            , max = Just (Helpers.date "2027-12-31")
                            }

                    model : Cally.Date.Model
                    model =
                        Cally.Date.init config value

                    html : Html Helpers.DateEvent
                    html =
                        Helpers.renderDate config value model
                in
                expectLabels (allYears 2020 2027) (optionsOf yearSelectId html)
        ]



-- FIXTURE


monthSelectId : String
monthSelectId =
    "cal-select-month"


yearSelectId : String
yearSelectId =
    "cal-select-year"


liveHeadingId : String
liveHeadingId =
    "cal-h"


monthNamesLong : List String
monthNamesLong =
    [ "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" ]


monthNamesShort : List String
monthNamesShort =
    [ "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sept", "Oct", "Nov", "Dec" ]


heading : { maxYears : Int, formatMonth : Locale.MonthFormat } -> Context Helpers.DateEvent -> Html Helpers.DateEvent
heading opts ctx =
    Html.div []
        [ Cally.SelectYear.view { maxYears = opts.maxYears } ctx
        , Cally.SelectMonth.view { formatMonth = opts.formatMonth } ctx
        ]


configFor : { maxYears : Int, formatMonth : Locale.MonthFormat } -> Cally.Date.Config Helpers.DateEvent
configFor opts =
    let
        base : Cally.Date.Config Helpers.DateEvent
        base =
            Helpers.dateConfig
    in
    { base | heading = Just (heading opts) }


configWithBounds :
    { maxYears : Int, formatMonth : Locale.MonthFormat, min : Maybe Date.Date, max : Maybe Date.Date }
    -> Cally.Date.Config Helpers.DateEvent
configWithBounds opts =
    let
        base : Cally.Date.Config Helpers.DateEvent
        base =
            configFor { maxYears = opts.maxYears, formatMonth = opts.formatMonth }
    in
    { base | min = opts.min, max = opts.max }


defaultSelectConfig : Cally.Date.Config Helpers.DateEvent
defaultSelectConfig =
    configFor { maxYears = 20, formatMonth = Locale.MonthLong }


allYears : Int -> Int -> List String
allYears low high =
    List.range low high |> List.map String.fromInt



-- QUERIES


optionsOf : String -> Html Helpers.DateEvent -> Query.Multiple Helpers.DateEvent
optionsOf selectId html =
    Query.fromHtml html
        |> Query.find [ Selector.id selectId ]
        |> Query.findAll [ Selector.tag "option" ]


selectedOption : String -> Html Helpers.DateEvent -> Query.Single Helpers.DateEvent
selectedOption selectId html =
    Query.fromHtml html
        |> Query.find [ Selector.id selectId ]
        |> Query.find [ Selector.tag "option", Selector.selected True ]


expectSelectedValue : String -> String -> Html Helpers.DateEvent -> Expect.Expectation
expectSelectedValue selectId value html =
    selectedOption selectId html
        |> Query.has [ Selector.attribute (Attr.value value) ]


expectLabels : List String -> Query.Multiple Helpers.DateEvent -> Expect.Expectation
expectLabels labels multiple =
    Expect.all
        (Query.count (Expect.equal (List.length labels))
            :: List.indexedMap
                (\i label m -> Query.index i m |> Query.has [ Selector.text label ])
                labels
        )
        multiple


expectLabelsWithDisabled : List ( String, Bool ) -> Query.Multiple Helpers.DateEvent -> Expect.Expectation
expectLabelsWithDisabled specs multiple =
    Expect.all
        (Query.count (Expect.equal (List.length specs))
            :: List.indexedMap
                (\i ( label, isDisabled ) m ->
                    Query.index i m |> Query.has [ Selector.text label, Selector.disabled isDisabled ]
                )
                specs
        )
        multiple


expectLiveHeading : String -> Html Helpers.DateEvent -> Expect.Expectation
expectLiveHeading text html =
    Query.fromHtml html
        |> Query.find [ Selector.id liveHeadingId ]
        |> Query.has [ Selector.text text ]


runOrFail :
    Result String (Helpers.Outcome Cally.Date.Model Helpers.DateEvent Cally.Date.FocusTarget)
    -> (Helpers.Outcome Cally.Date.Model Helpers.DateEvent Cally.Date.FocusTarget -> Expect.Expectation)
    -> Expect.Expectation
runOrFail result toExpectation =
    result
        |> Result.map toExpectation
        |> Result.withDefault (Expect.fail "expected the interaction to produce a Cally.Date.Msg")
