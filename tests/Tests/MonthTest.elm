module Tests.MonthTest exposing (suite)

{-| `calendar-month/calendar-month.test.tsx`, ported.

Upstream mounts a bare `<calendar-month>` inside a context provider and sets
`focusedDate` directly. Here the month is always a child of a picker, so each
case renders `Cally.Date`/`Cally.Range`/`Cally.Multi` with
`Helpers.dateConfig`/`rangeConfig`/`multiConfig` and moves the focus with
`focusDate`, which is what the upstream `focusedDate` prop does.

-}

import Cally.Date
import Cally.Locale as Locale
import Cally.Multi
import Cally.Range
import Date exposing (Date)
import Expect exposing (Expectation)
import Html exposing (Html)
import Html.Attributes as Attr
import Test exposing (Test, describe, test)
import Test.Html.Query as Query
import Test.Html.Selector as Selector exposing (Selector)
import Tests.Helpers as Helpers exposing (DateEvent(..), date, dateConfig)
import Time


suite : Test
suite =
    describe "CalendarMonth"
        [ test "is defined" <|
            \_ ->
                renderAt dateConfig Nothing Helpers.today
                    |> Helpers.query
                    |> Query.has [ Selector.tag "calendar-month" ]
        , describe "value types"
            [ describe "range"
                [ test "handles an empty value" <|
                    \_ ->
                        let
                            model : Cally.Range.Model
                            model =
                                Cally.Range.focusDate Helpers.rangeConfig
                                    (date "2024-01-01")
                                    (Cally.Range.init Helpers.rangeConfig Nothing)
                        in
                        Helpers.renderRange Helpers.rangeConfig Nothing model
                            |> Helpers.query
                            |> Helpers.selectedDays
                            |> Query.count (Expect.equal 0)
                , test "marks a range as selected" <|
                    \_ ->
                        let
                            value : Cally.Range.Value
                            value =
                                Just ( date "2020-01-01", date "2020-01-03" )

                            model : Cally.Range.Model
                            model =
                                Cally.Range.focusDate Helpers.rangeConfig
                                    (date "2020-01-01")
                                    (Cally.Range.init Helpers.rangeConfig value)
                        in
                        Helpers.renderRange Helpers.rangeConfig value model
                            |> Helpers.query
                            |> Helpers.selectedDays
                            |> Expect.all
                                [ Query.count (Expect.equal 3)
                                , Query.index 0
                                    >> Query.has
                                        [ Helpers.ariaLabel "1 January"
                                        , Helpers.part [ "button", "day", "day-3", "selected", "range-start" ]
                                        ]
                                , Query.index 1
                                    >> Query.has
                                        [ Helpers.ariaLabel "2 January"
                                        , Helpers.part [ "button", "day", "day-4", "selected", "range-inner" ]
                                        ]
                                , Query.index 2
                                    >> Query.has
                                        [ Helpers.ariaLabel "3 January"
                                        , Helpers.part [ "button", "day", "day-5", "selected", "range-end" ]
                                        ]
                                ]
                ]
            , describe "single date"
                [ test "handles an empty value" <|
                    \_ ->
                        renderAt dateConfig Nothing (date "2024-01-01")
                            |> Helpers.query
                            |> Helpers.selectedDays
                            |> Query.count (Expect.equal 0)
                , test "marks a single date as selected" <|
                    \_ ->
                        renderAt dateConfig (Just (date "2020-01-01")) (date "2020-01-01")
                            |> Helpers.query
                            |> Helpers.selectedDays
                            |> Expect.all
                                [ Query.count (Expect.equal 1)
                                , Query.index 0
                                    >> Query.has
                                        [ Helpers.ariaLabel "1 January"
                                        , Helpers.part [ "button", "day", "day-3", "selected" ]
                                        ]
                                ]
                ]
            , describe "multi date"
                [ test "handles an empty value" <|
                    \_ ->
                        let
                            model : Cally.Multi.Model
                            model =
                                Cally.Multi.focusDate Helpers.multiConfig
                                    (date "2024-01-01")
                                    (Cally.Multi.init Helpers.multiConfig [])
                        in
                        Helpers.renderMulti Helpers.multiConfig [] model
                            |> Helpers.query
                            |> Helpers.selectedDays
                            |> Query.count (Expect.equal 0)
                , test "marks multiple dates as selected" <|
                    \_ ->
                        let
                            value : Cally.Multi.Value
                            value =
                                [ date "2020-01-01", date "2020-01-02", date "2020-01-03" ]

                            model : Cally.Multi.Model
                            model =
                                Cally.Multi.focusDate Helpers.multiConfig
                                    (date "2020-01-01")
                                    (Cally.Multi.init Helpers.multiConfig value)
                        in
                        Helpers.renderMulti Helpers.multiConfig value model
                            |> Helpers.query
                            |> Helpers.selectedDays
                            |> Expect.all
                                [ Query.count (Expect.equal 3)
                                , Query.index 0 >> Query.has [ Helpers.ariaLabel "1 January" ]
                                , Query.index 1 >> Query.has [ Helpers.ariaLabel "2 January" ]
                                , Query.index 2 >> Query.has [ Helpers.ariaLabel "3 January" ]
                                ]
                ]
            ]
        , describe "a11y/ARIA requirements"
            [ describe "grid"
                [ test "is labelled" <|
                    \_ ->
                        renderAt dateConfig Nothing Helpers.today
                            |> Helpers.query
                            |> Expect.all
                                [ Helpers.monthTable 0
                                    >> Query.has
                                        [ Selector.attribute (Attr.attribute "aria-labelledby" "cal-m0-h") ]
                                , Helpers.monthHeading 0 >> Query.has [ Selector.text "January" ]
                                ]
                , test "marks today" <|
                    \_ ->
                        renderAt dateConfig Nothing Helpers.today
                            |> Helpers.query
                            |> Helpers.dayNamed "15 January"
                            |> Query.has
                                [ Helpers.part [ "button", "day", "day-4", "today" ]
                                , Selector.attribute (Attr.attribute "aria-current" "date")
                                ]
                , test "uses a roving tab index" <|
                    \_ ->
                        renderAt dateConfig Nothing (date "2020-01-01")
                            |> Helpers.query
                            |> Helpers.monthTable 0
                            |> Expect.all
                                -- every button has a tabindex: 30 of "-1" plus
                                -- the one "0" account for all 31 days.
                                [ Query.findAll [ Selector.tag "button" ]
                                    >> Query.count (Expect.equal 31)
                                , Query.findAll [ Selector.tag "button", tabindex "-1" ]
                                    >> Query.count (Expect.equal 30)
                                , Query.findAll [ Selector.tag "button", tabindex "0" ]
                                    >> Query.count (Expect.equal 1)
                                , Query.find [ Selector.tag "button", tabindex "0" ]
                                    >> Query.has
                                        [ Selector.text "1"
                                        , Helpers.ariaLabel "1 January"
                                        ]
                                ]
                ]
            ]
        , describe "mouse interaction"
            [ test "can select a date" <|
                \_ ->
                    Helpers.runDate dateConfig
                        Nothing
                        (modelAt dateConfig Nothing (date "2020-04-01"))
                        (Helpers.clickDay "19 April")
                        |> Result.map .events
                        |> Expect.equal
                            (Ok
                                [ DateChanged (Just (date "2020-04-19"))
                                , DateFocused (date "2020-04-19")
                                ]
                            )
            , test "cannot select a disallowed date" <|
                \_ ->
                    let
                        config : Cally.Date.Config DateEvent
                        config =
                            { dateConfig | isDateDisallowed = isWeekend }

                        model : Cally.Date.Model
                        model =
                            modelAt config Nothing (date "2020-01-03")
                    in
                    Expect.all
                        [ \_ ->
                            Helpers.renderDate config Nothing model
                                |> Helpers.query
                                |> Helpers.dayNamed "4 January"
                                |> Query.has
                                    [ Helpers.part [ "button", "day", "day-6", "disallowed" ]
                                    , Selector.attribute (Attr.attribute "aria-disabled" "true")
                                    ]
                        , \_ ->
                            Helpers.runDate config Nothing model (Helpers.clickDay "4 January")
                                |> Result.map .events
                                |> Expect.equal (Ok [ DateFocused (date "2020-01-04") ])
                        ]
                        ()
            ]
        , describe "keyboard interaction"
            [ test "can select a date" <|
                \_ ->
                    -- Enter is not a keydown the month handles: the browser
                    -- turns it into a click on the focused day, which is what
                    -- selects it.
                    Helpers.runDate dateConfig
                        Nothing
                        (modelAt dateConfig Nothing (date "2020-04-19"))
                        (Helpers.clickDay "19 April")
                        |> Result.map (.events >> focusedDates)
                        |> Expect.equal (Ok [ date "2020-04-19" ])
            , test "cannot select a disabled date" <|
                \_ ->
                    let
                        config : Cally.Date.Config DateEvent
                        config =
                            { dateConfig | isDateDisallowed = isWeekend }
                    in
                    Helpers.runDate config
                        Nothing
                        (modelAt config Nothing (date "2020-01-04"))
                        (Helpers.clickDay "4 January")
                        |> Result.map .events
                        |> Expect.equal (Ok [ DateFocused (date "2020-01-04") ])
            , test "can move focus to previous day" <|
                \_ ->
                    pressKey dateConfig (date "2020-04-19") "ArrowLeft" False
                        |> Expect.equal (Ok ( [ date "2020-04-18" ], date "2020-04-18" ))
            , test "can move focus to next day " <|
                \_ ->
                    pressKey dateConfig (date "2020-04-19") "ArrowRight" False
                        |> Expect.equal (Ok ( [ date "2020-04-20" ], date "2020-04-20" ))
            , test "can move focus to previous week" <|
                \_ ->
                    pressKey dateConfig (date "2020-04-19") "ArrowUp" False
                        |> Expect.equal (Ok ( [ date "2020-04-12" ], date "2020-04-12" ))
            , test "can move focus to next week" <|
                \_ ->
                    pressKey dateConfig (date "2020-04-19") "ArrowDown" False
                        |> Expect.equal (Ok ( [ date "2020-04-26" ], date "2020-04-26" ))
            , test "can move focus to start of week" <|
                \_ ->
                    pressKey dateConfig (date "2020-04-16") "Home" False
                        |> Expect.equal (Ok ( [ date "2020-04-13" ], date "2020-04-13" ))
            , test "can move focus to end of week" <|
                \_ ->
                    pressKey dateConfig (date "2020-04-16") "End" False
                        |> Expect.equal (Ok ( [ date "2020-04-19" ], date "2020-04-19" ))
            , test "can move focus to previous month" <|
                \_ ->
                    pressKey dateConfig (date "2020-04-19") "PageUp" False
                        |> Expect.equal (Ok ( [ date "2020-03-19" ], date "2020-03-19" ))
            , test "can move focus to next month" <|
                \_ ->
                    pressKey dateConfig (date "2020-04-19") "PageDown" False
                        |> Expect.equal (Ok ( [ date "2020-05-19" ], date "2020-05-19" ))
            , test "can move focus to previous year" <|
                \_ ->
                    pressKey dateConfig (date "2020-04-19") "PageUp" True
                        |> Expect.equal (Ok ( [ date "2019-04-19" ], date "2019-04-19" ))
            , test "can move focus to next year" <|
                \_ ->
                    pressKey dateConfig (date "2020-04-19") "PageDown" True
                        |> Expect.equal (Ok ( [ date "2021-04-19" ], date "2021-04-19" ))
            , test "can move focus to disabled dates" <|
                \_ ->
                    pressKey { dateConfig | isDateDisallowed = isWeekend }
                        (date "2020-01-03")
                        "ArrowRight"
                        False
                        |> Expect.equal (Ok ( [ date "2020-01-04" ], date "2020-01-04" ))
            , test "cannot move focus outside of min/max range" <|
                \_ ->
                    let
                        focused : Date
                        focused =
                            date "2020-01-03"

                        config : Cally.Date.Config DateEvent
                        config =
                            { dateConfig | min = Just focused, max = Just focused }
                    in
                    ( pressKey config focused "ArrowLeft" False
                    , pressKey config focused "ArrowRight" False
                    )
                        |> Expect.equal
                            ( Ok ( [ focused ], focused )
                            , Ok ( [ focused ], focused )
                            )
            , describe "RTL"
                [ test "treats left arrow as next day" <|
                    \_ ->
                        pressKey rtlConfig (date "2020-04-19") "ArrowLeft" False
                            |> Expect.equal (Ok ( [ date "2020-04-20" ], date "2020-04-20" ))
                , test "treats right arrow as previous day" <|
                    \_ ->
                        pressKey rtlConfig (date "2020-04-19") "ArrowRight" False
                            |> Expect.equal (Ok ( [ date "2020-04-18" ], date "2020-04-18" ))
                ]
            ]
        , describe "min/max support"
            [ -- Upstream force-clicks the out-of-range day and asserts no
              -- event. The mechanism is the `disabled` attribute, which the
              -- browser honours and `Test.Html.Event` does not, so these
              -- assert the attribute and then that an in-range day still
              -- selects.
              test "supports a min date" <|
                \_ ->
                    let
                        config : Cally.Date.Config DateEvent
                        config =
                            { dateConfig | min = Just (date "2020-01-02") }
                    in
                    Expect.all
                        [ \model -> expectDisabled config model "1 January"
                        , \model -> expectSelects config model "2 January" (date "2020-01-02")
                        ]
                        (modelAt config Nothing (date "2020-01-15"))
            , test "supports a max date" <|
                \_ ->
                    let
                        config : Cally.Date.Config DateEvent
                        config =
                            { dateConfig | max = Just (date "2020-01-30") }
                    in
                    Expect.all
                        [ \model -> expectDisabled config model "31 January"
                        , \model -> expectSelects config model "30 January" (date "2020-01-30")
                        ]
                        (modelAt config Nothing (date "2020-01-15"))
            , test "supports min and max dates" <|
                \_ ->
                    let
                        config : Cally.Date.Config DateEvent
                        config =
                            { dateConfig
                                | min = Just (date "2020-01-02")
                                , max = Just (date "2020-01-30")
                            }
                    in
                    Expect.all
                        [ \model -> expectDisabled config model "1 January"
                        , \model -> expectDisabled config model "31 January"
                        , \model -> expectSelects config model "30 January" (date "2020-01-30")
                        ]
                        (modelAt config Nothing (date "2020-01-15"))
            ]
        , describe "today support"
            [ test "supports today date" <|
                \_ ->
                    let
                        config : Cally.Date.Config DateEvent
                        config =
                            { dateConfig | today = date "2020-01-02" }
                    in
                    Helpers.renderDate config Nothing (modelAt config Nothing (date "2020-01-01"))
                        |> Helpers.query
                        |> Query.find [ Helpers.part [ "button", "day", "day-4", "today" ] ]
                        |> Query.has [ Helpers.ariaLabel "2 January" ]
            ]
        , test "can show outside days" <|
            \_ ->
                let
                    config : Cally.Date.Config DateEvent
                    config =
                        { dateConfig | showOutsideDays = True }
                in
                Helpers.renderDate config Nothing (modelAt config Nothing (date "2020-04-01"))
                    |> Helpers.query
                    |> Expect.all
                        [ Helpers.dayNamed "30 March"
                            >> Query.has [ Helpers.part [ "button", "day", "day-1", "outside" ] ]
                        , Helpers.dayNamed "3 May"
                            >> Query.has [ Helpers.part [ "button", "day", "day-0", "outside" ] ]
                        ]
        , describe "localization"
            [ test "has configurable week day formatting" <|
                \_ ->
                    let
                        config : Cally.Date.Config DateEvent
                        config =
                            { dateConfig | formatWeekday = Locale.WeekdayShort }

                        names : List ( String, String )
                        names =
                            [ ( "Monday", "Mon" )
                            , ( "Tuesday", "Tue" )
                            , ( "Wednesday", "Wed" )
                            , ( "Thursday", "Thu" )
                            , ( "Friday", "Fri" )
                            , ( "Saturday", "Sat" )
                            , ( "Sunday", "Sun" )
                            ]
                    in
                    Helpers.renderDate config Nothing (modelAt config Nothing (date "2020-01-15"))
                        |> Helpers.query
                        |> Expect.all
                            (List.indexedMap
                                (\index ( long, short ) ->
                                    headerCells
                                        >> Query.index index
                                        >> Expect.all
                                            [ Query.find [ Selector.class "vh" ]
                                                >> Query.has [ Selector.text long ]
                                            , Query.find [ ariaHidden ]
                                                >> Query.has [ Selector.text short ]
                                            ]
                                )
                                names
                            )

            -- SKIP "CalendarMonth > localization > localizes days and months" reason: tests Intl output not reproduced
            , test "renders parts for each day corresponding to day number" <|
                \_ ->
                    let
                        -- upstream's firstDayOfWeek is 2, i.e. Tuesday
                        config : Cally.Date.Config DateEvent
                        config =
                            { dateConfig | firstDayOfWeek = Time.Tue }

                        dayNumber : Int -> String
                        dayNumber index =
                            String.fromInt (modBy 7 (index + 2))
                    in
                    Helpers.renderDate config Nothing (modelAt config Nothing (date "2020-01-15"))
                        |> Helpers.query
                        |> Expect.all
                            ([ headerCells >> Query.count (Expect.equal 7)
                             , secondWeekDays >> Query.count (Expect.equal 7)
                             ]
                                ++ List.concatMap
                                    (\index ->
                                        [ headerCells
                                            >> Query.index index
                                            >> Query.has
                                                [ Helpers.part [ "th", "day", "day-" ++ dayNumber index ] ]
                                        , secondWeekDays
                                            >> Query.index index
                                            >> Query.has
                                                [ Helpers.part [ "button", "day", "day-" ++ dayNumber index ] ]
                                        ]
                                    )
                                    (List.range 0 6)
                            )
            ]
        , describe "week numbers"
            [ test "supports week numbering" <|
                \_ ->
                    -- from: https://weeknumber.co.uk/?q=2020-04-01
                    expectWeekNumbers (date "2020-04-01") [ 14, 15, 16, 17, 18 ]
            , test "handles year boundary with week 53 correctly" <|
                \_ ->
                    -- January 2027 starts on a Friday, so the grid includes
                    -- days from late December 2026, which are in week 53.
                    expectWeekNumbers (date "2027-01-01") [ 53, 1, 2, 3, 4 ]
            , test "handles year boundary with week 1 starting in previous year" <|
                \_ ->
                    -- Week 1 of 2020 starts on 30 December 2019.
                    expectWeekNumbers (date "2020-01-01") [ 1, 2, 3, 4, 5 ]
            ]
        ]



-- FIXTURES


{-| The upstream `focusedDate` prop, applied to a fresh model.
-}
modelAt : Cally.Date.Config DateEvent -> Cally.Date.Value -> Date -> Cally.Date.Model
modelAt config value focused =
    Cally.Date.focusDate config focused (Cally.Date.init config value)


renderAt : Cally.Date.Config DateEvent -> Cally.Date.Value -> Date -> Html DateEvent
renderAt config value focused =
    Helpers.renderDate config value (modelAt config value focused)


{-| Upstream's `isWeekend`, which it uses as `isDateDisallowed`.
-}
isWeekend : Date -> Bool
isWeekend day =
    Date.weekday day == Time.Sat || Date.weekday day == Time.Sun


{-| `Helpers.dateConfig` in a right-to-left locale, which is upstream's
`dir="rtl"`.
-}
rtlConfig : Cally.Date.Config DateEvent
rtlConfig =
    let
        enGB : Locale.Locale
        enGB =
            Locale.enGB
    in
    { dateConfig | locale = { enGB | dir = Locale.Rtl } }



-- DRIVING


{-| Press `key` on the day holding the roving `tabindex`, and report the dates
the picker said it focused along with where the focus ended up.
-}
pressKey :
    Cally.Date.Config DateEvent
    -> Date
    -> String
    -> Bool
    -> Result String ( List Date, Date )
pressKey config focused key shift =
    Helpers.runDate config
        Nothing
        (modelAt config Nothing focused)
        (Helpers.keyDown key { shift = shift })
        |> Result.map
            (\outcome -> ( focusedDates outcome.events, Helpers.focusedDateOf outcome.model ))


{-| Upstream's `onfocusday` spy: every date the picker reported focusing.
-}
focusedDates : List DateEvent -> List Date
focusedDates =
    List.filterMap
        (\event ->
            case event of
                DateFocused focused ->
                    Just focused

                _ ->
                    Nothing
        )



-- EXPECTATIONS


expectDisabled : Cally.Date.Config DateEvent -> Cally.Date.Model -> String -> Expectation
expectDisabled config model label =
    Helpers.renderDate config Nothing model
        |> Helpers.query
        |> Helpers.dayNamed label
        |> Query.has [ Selector.disabled True ]


expectSelects : Cally.Date.Config DateEvent -> Cally.Date.Model -> String -> Date -> Expectation
expectSelects config model label expected =
    Helpers.runDate config Nothing model (Helpers.clickDay label)
        |> Result.map .events
        |> Expect.equal (Ok [ DateChanged (Just expected), DateFocused expected ])


expectWeekNumbers : Date -> List Int -> Expectation
expectWeekNumbers focused expected =
    let
        config : Cally.Date.Config DateEvent
        config =
            { dateConfig | showWeekNumbers = True }
    in
    Helpers.renderDate config Nothing (modelAt config Nothing focused)
        |> Helpers.query
        |> Expect.all
            (weekNumberCells
                >> Query.count (Expect.equal (List.length expected))
                :: List.indexedMap
                    (\index number ->
                        weekNumberCells
                            >> Query.index index
                            >> Query.has
                                [ Helpers.part [ "th", "weeknumber" ]
                                , Selector.attribute (Attr.attribute "scope" "row")
                                , Selector.text (String.fromInt number)
                                ]
                    )
                    expected
            )



-- SELECTORS


{-| The `<th>` cells of the header row, upstream's `grid.querySelectorAll("th")`.
-}
headerCells : Query.Single msg -> Query.Multiple msg
headerCells =
    Helpers.monthTable 0
        >> Query.find [ Selector.tag "thead" ]
        >> Query.findAll [ Selector.tag "th" ]


{-| The day buttons of `grid.rows[2]`, the second week of the month.
-}
secondWeekDays : Query.Single msg -> Query.Multiple msg
secondWeekDays =
    Helpers.monthTable 0
        >> Query.find [ Selector.tag "tbody" ]
        >> Query.findAll [ Selector.tag "tr" ]
        >> Query.index 1
        >> Query.findAll [ Selector.tag "button" ]


{-| Upstream's `getWeekNumbers`: `grid.querySelectorAll("tbody tr th")`.
-}
weekNumberCells : Query.Single msg -> Query.Multiple msg
weekNumberCells =
    Helpers.monthTable 0
        >> Query.find [ Selector.tag "tbody" ]
        >> Query.findAll [ Selector.tag "th" ]


tabindex : String -> Selector
tabindex value =
    Selector.attribute (Attr.attribute "tabindex" value)


ariaHidden : Selector
ariaHidden =
    Selector.attribute (Attr.attribute "aria-hidden" "true")
