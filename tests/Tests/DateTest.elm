module Tests.DateTest exposing (suite)

{-| The ported `calendar-date/calendar-date.test.tsx` cases.

`describe`/`test` titles are the upstream ones verbatim, so
`upstream/scripts/generate-ported-tests.mjs` can map them.

Upstream drives a real web component: it tabs to a button and presses Enter,
then reads `document.activeElement`. Here a Tab-then-Enter on the next button
is the next-page click, and Enter on the focused day is a click on the day that
holds `tabindex="0"`; `Cally.Date.updateWith` reports the focus the picker asks
for instead of the browser moving it.

-}

import Cally.Date
import Cally.Internal.Base as Base
import Cally.Month
import Date exposing (Date)
import Expect exposing (Expectation)
import Html exposing (Html)
import Html.Attributes as Attr
import Test exposing (Test, describe, test)
import Test.Html.Event as Event
import Test.Html.Query as Query
import Test.Html.Selector as Selector
import Tests.Helpers as Helpers exposing (DateEvent(..), date)
import Time


suite : Test
suite =
    describe "CalendarDate"
        [ test "is defined" <|
            \_ ->
                render one Nothing (Cally.Date.init one Nothing)
                    |> Helpers.query
                    |> Query.has [ Selector.tag "calendar-date" ]
        , describe "a11y"
            [ describe "controls"
                [ test "has a label for next page button" <|
                    \_ ->
                        render one Nothing (Cally.Date.init one Nothing)
                            |> Helpers.query
                            |> Helpers.nextButton
                            |> Query.has [ Selector.text "Next" ]
                , test "has a label for previous page button" <|
                    \_ ->
                        render one Nothing (Cally.Date.init one Nothing)
                            |> Helpers.query
                            |> Helpers.previousButton
                            |> Query.has [ Selector.text "Previous" ]
                ]
            , test "has a label for the group" <|
                \_ ->
                    let
                        html : Html DateEvent
                        html =
                            render one (valued "2020-01-01") (Cally.Date.init one (valued "2020-01-01"))
                    in
                    Expect.all
                        [ always
                            (Helpers.query html
                                |> Query.find [ attr "role" "group" ]
                                |> Query.has [ attr "aria-labelledby" "cal-h" ]
                            )
                        , always
                            (Helpers.query html
                                |> Helpers.liveHeading
                                |> Query.has [ Selector.text "January 2020" ]
                            )
                        ]
                        ()
            , test "correctly labels a range of months" <|
                \_ ->
                    render two (valued "2023-12-01") (Cally.Date.init two (valued "2023-12-01"))
                        |> Helpers.query
                        |> Helpers.liveHeading
                        |> Query.has
                            [ Selector.text "December 2023\u{2009}–\u{2009}January 2024" ]
            ]
        , describe "mouse interaction"
            [ test "can select a date in the future" <|
                \_ ->
                    fromValue one "2020-01-01"
                        |> runSteps one
                            (valued "2020-01-01")
                            [ Helpers.clickNext
                            , Helpers.clickNext
                            , Helpers.clickNext
                            , Helpers.clickDay "19 April"
                            ]
                        |> Result.map (.events >> changes)
                        |> Expect.equal (Ok [ valued "2020-04-19" ])
            , test "can select a date in the past" <|
                \_ ->
                    fromValue one "2020-01-01"
                        |> runSteps one
                            (valued "2020-01-01")
                            [ Helpers.clickPrevious
                            , Helpers.clickPrevious
                            , Helpers.clickDay "19 November"
                            ]
                        |> Result.map (.events >> changes)
                        |> Expect.equal (Ok [ valued "2019-11-19" ])
            ]
        , describe "keyboard interaction"
            [ test "can select a date in the future" <|
                \_ ->
                    fromValue one "2020-01-01"
                        |> runSteps one
                            (valued "2020-01-01")
                            ([ Helpers.clickNext, Helpers.clickNext, Helpers.clickNext ]
                                ++ toNineteenth
                                ++ [ pressEnter ]
                            )
                        |> Result.map (.events >> changes)
                        |> Expect.equal (Ok [ valued "2020-04-19" ])
            , test "can select a date in the past" <|
                \_ ->
                    fromValue one "2019-05-01"
                        |> runSteps one
                            (valued "2019-05-01")
                            (Helpers.clickPrevious :: toNineteenth ++ [ pressEnter ])
                        |> Result.map (.events >> changes)
                        |> Expect.equal (Ok [ valued "2019-04-19" ])
            , test "supports navigating to disabled dates" <|
                \_ ->
                    let
                        config : Cally.Date.Config DateEvent
                        config =
                            { one | isDateDisallowed = isWeekend }
                    in
                    fromValue config "2020-01-01"
                        |> runSteps config
                            (valued "2020-01-01")
                            [ Helpers.clickNext
                            , Helpers.clickNext
                            , Helpers.clickNext

                            -- 2 April, thursday
                            , arrow "ArrowRight"

                            -- 3 April, friday
                            , arrow "ArrowRight"

                            -- 4 April, saturday
                            , arrow "ArrowRight"
                            , pressEnter

                            -- 5 April, sunday
                            , arrow "ArrowRight"
                            , pressEnter

                            -- 6 April, monday
                            , arrow "ArrowRight"
                            , pressEnter
                            ]
                        |> Result.map (.events >> changes)
                        |> Expect.equal (Ok [ valued "2020-04-06" ])
            ]
        , describe "page by"
            [ describe "months"
                [ test "can page by months" <|
                    \_ ->
                        expectSteps two
                            (valued "2020-01-01")
                            (fromValue two "2020-01-01")
                            [ ( Helpers.clickNext, monthsAre two [ "March", "April" ] ) ]
                , test "updates page as user navigates dates" <|
                    \_ ->
                        expectSteps two
                            (valued "2020-01-01")
                            (fromValue two "2020-01-01")
                            [ -- move to feb, within page
                              ( arrow "PageDown", monthsAre two [ "January", "February" ] )

                            -- move to march, out of page
                            , ( arrow "PageDown", monthsAre two [ "March", "April" ] )

                            -- move to april, should be on same page
                            , ( arrow "PageDown", monthsAre two [ "March", "April" ] )

                            -- move to march, within page
                            , ( arrow "PageUp", monthsAre two [ "March", "April" ] )

                            -- move to feb, out of page
                            , ( arrow "PageUp", monthsAre two [ "January", "February" ] )

                            -- move to jan, within page
                            , ( arrow "PageUp", monthsAre two [ "January", "February" ] )

                            -- move to dec, out of page, plus the sanity check
                            , ( arrow "PageUp"
                              , both (monthsAre two [ "November", "December" ])
                                    (focusedDateIs "2019-12-01")
                              )

                            -- move one year ahead
                            , ( shiftArrow "PageDown"
                              , both (monthsAre two [ "November", "December" ])
                                    (headingHas two [ "2020" ])
                              )

                            -- move one year back
                            , ( shiftArrow "PageUp"
                              , both (monthsAre two [ "November", "December" ])
                                    (headingHas two [ "2019" ])
                              )
                            ]
                , test "pages by number of months" <|
                    \_ ->
                        expectSteps two
                            (valued "2020-01-01")
                            (fromValue two "2020-01-01")
                            [ ( Helpers.clickNext, monthsAre two [ "March", "April" ] )
                            , ( Helpers.clickNext, monthsAre two [ "May", "June" ] )
                            , ( Helpers.clickPrevious, monthsAre two [ "March", "April" ] )
                            , ( Helpers.clickPrevious, monthsAre two [ "January", "February" ] )
                            , ( Helpers.clickPrevious, monthsAre two [ "November", "December" ] )
                            ]
                , test "handles focused date prop changing" <|
                    \_ ->
                        expectFocusDates two
                            (fromValue two "2020-01-01")
                            [ -- one year ahead
                              ( "2021-01-01"
                              , both (monthsAre two [ "January", "February" ])
                                    (headingHas two [ "2021" ])
                              )

                            -- one month outside of page
                            , ( "2021-03-01"
                              , both (monthsAre two [ "March", "April" ])
                                    (headingHas two [ "2021" ])
                              )

                            -- a few months ahead
                            , ( "2021-05-01"
                              , both (monthsAre two [ "May", "June" ])
                                    (headingHas two [ "2021" ])
                              )

                            -- a few months back
                            , ( "2020-12-01"
                              , both (monthsAre two [ "November", "December" ])
                                    (headingHas two [ "2020" ])
                              )
                            ]
                ]
            , describe "single"
                [ test "updates page as user navigates dates" <|
                    \_ ->
                        expectSteps single
                            (valued "2020-01-01")
                            (fromValue single "2020-01-01")
                            [ -- move to feb, within page
                              ( arrow "PageDown", monthsAre single [ "January", "February" ] )

                            -- move to march, out of page
                            , ( arrow "PageDown", monthsAre single [ "February", "March" ] )

                            -- move to april, should be on same page
                            , ( arrow "PageDown", monthsAre single [ "March", "April" ] )

                            -- move to march, within page
                            , ( arrow "PageUp", monthsAre single [ "March", "April" ] )

                            -- move to feb, out of page
                            , ( arrow "PageUp", monthsAre single [ "February", "March" ] )

                            -- move to jan, within page
                            , ( arrow "PageUp", monthsAre single [ "January", "February" ] )

                            -- move to dec, out of page, plus the sanity check
                            , ( arrow "PageUp"
                              , both (monthsAre single [ "December", "January" ])
                                    (focusedDateIs "2019-12-01")
                              )

                            -- move one year ahead
                            , ( shiftArrow "PageDown"
                              , both (monthsAre single [ "December", "January" ])
                                    (headingHas single [ "2020", "2021" ])
                              )

                            -- move one year back
                            , ( shiftArrow "PageUp"
                              , both (monthsAre single [ "December", "January" ])
                                    (headingHas single [ "2019", "2020" ])
                              )
                            ]
                , test "pages by single month" <|
                    \_ ->
                        expectSteps single
                            (valued "2020-01-01")
                            (fromValue single "2020-01-01")
                            [ ( Helpers.clickNext, monthsAre single [ "February", "March" ] )
                            , ( Helpers.clickNext, monthsAre single [ "March", "April" ] )
                            , ( Helpers.clickPrevious, monthsAre single [ "February", "March" ] )
                            , ( Helpers.clickPrevious, monthsAre single [ "January", "February" ] )
                            , ( Helpers.clickPrevious, monthsAre single [ "December", "January" ] )
                            ]
                , test "handles focused date prop changing" <|
                    \_ ->
                        expectFocusDates single
                            (fromValue single "2020-01-01")
                            [ -- one year ahead
                              ( "2021-01-01"
                              , both (monthsAre single [ "January", "February" ])
                                    (headingHas single [ "2021" ])
                              )

                            -- one month outside of page
                            , ( "2021-03-01"
                              , both (monthsAre single [ "February", "March" ])
                                    (headingHas single [ "2021" ])
                              )

                            -- a few months ahead
                            , ( "2021-05-01"
                              , both (monthsAre single [ "April", "May" ])
                                    (headingHas single [ "2021" ])
                              )

                            -- a few months back
                            , ( "2020-12-01"
                              , both (monthsAre single [ "December", "January" ])
                                    (headingHas single [ "2020", "2021" ])
                              )
                            ]
                ]
            ]
        , describe "events"
            [ test "raises a focusday event" <|
                \_ ->
                    fromValue one "2022-01-01"
                        |> Helpers.stepMsgs
                            (Cally.Date.updateWith one (valued "2022-01-01"))
                            [ Cally.Date.next ]
                        |> .events
                        |> focusedDays
                        |> Expect.equal [ date "2022-02-01" ]
            , test "raises a change event" <|
                \_ ->
                    fromValue one "2022-01-01"
                        |> runSteps one
                            (valued "2022-01-01")
                            [ Helpers.clickPrevious, Helpers.clickDay "31 December" ]
                        |> Result.map (.events >> changes)
                        |> Expect.equal (Ok [ valued "2021-12-31" ])
            ]
        , describe "focus management"
            [ test "doesn't shift focus when interacting with next/prev buttons" <|
                \_ ->
                    -- Upstream checks the next button is still `activeElement`.
                    -- Here paging simply never asks for the focus to move.
                    fromValue one "2020-01-01"
                        |> runSteps one (valued "2020-01-01") [ Helpers.clickNext ]
                        |> Result.map .focus
                        |> Expect.equal (Ok Nothing)
            , test "moves focus to the selected date when clicking outside of the month" <|
                \_ ->
                    let
                        config : Cally.Date.Config DateEvent
                        config =
                            { one | showOutsideDays = True }
                    in
                    case
                        Helpers.runDate config
                            (valued "2020-01-01")
                            (fromValue config "2020-01-01")
                            (Helpers.clickDay "1 February")
                    of
                        Ok outcome ->
                            Expect.all
                                [ always (changes outcome.events |> Expect.equal [ valued "2020-02-01" ])
                                , always (outcome.focus |> Expect.equal (Just Cally.Date.Day))
                                , always
                                    (render config (valued "2020-02-01") outcome.model
                                        |> hasFocusedDay "1 February"
                                    )
                                ]
                                ()

                        Err reason ->
                            Expect.fail reason
            ]
        , describe "min/max support"
            [ test "disables prev month button if same month and year as min" <|
                \_ ->
                    let
                        config : Cally.Date.Config DateEvent
                        config =
                            { one | min = Just (date "2020-04-01") }
                    in
                    render config (valued "2020-04-19") (fromValue config "2020-04-19")
                        |> Helpers.query
                        |> Helpers.previousButton
                        |> Query.has [ attr "aria-disabled" "true" ]
            , test "disables next month button if same month and year as max" <|
                \_ ->
                    let
                        config : Cally.Date.Config DateEvent
                        config =
                            { one | max = Just (date "2020-04-30") }
                    in
                    render config (valued "2020-04-19") (fromValue config "2020-04-19")
                        |> Helpers.query
                        |> Helpers.nextButton
                        |> Query.has [ attr "aria-disabled" "true" ]
            ]
        , describe "multiple months"
            [ test "supports multiple months" <|
                \_ ->
                    monthsAre two [ "January", "February" ] (fromValue two "2020-01-01")
            , test "respects `months` when paginating" <|
                \_ ->
                    expectSteps two
                        (valued "2020-01-01")
                        (fromValue two "2020-01-01")
                        [ ( Helpers.clickNext, monthsAre two [ "March", "April" ] )
                        , ( Helpers.clickPrevious, monthsAre two [ "January", "February" ] )
                        ]
            ]
        , describe "focused date"
            [ test "defaults to `value` if not set" <|
                \_ ->
                    render one (valued "2020-01-01") (fromValue one "2020-01-01")
                        |> hasFocusedDay "1 January"
            , test "defaults to today if no value set" <|
                \_ ->
                    let
                        html : Html DateEvent
                        html =
                            render one Nothing (Cally.Date.init one Nothing)
                    in
                    Expect.all
                        [ always
                            (Helpers.query html
                                |> Helpers.monthHeading 0
                                |> Query.has [ Selector.text "January" ]
                            )
                        , always (hasFocusedDay "15 January" html)
                        ]
                        ()
            , test "can be changed via props" <|
                \_ ->
                    expectFocusDates one
                        (fromValue one "2020-01-01")
                        [ ( "2020-02-15"
                          , \model ->
                                render one (valued "2020-01-01") model
                                    |> hasFocusedDay "15 February"
                          )
                        , ( "2020-04-15"
                          , \model ->
                                render one (valued "2020-01-01") model
                                    |> hasFocusedDay "15 April"
                          )
                        ]
            , test "updates as user navigates" <|
                \_ ->
                    fromValue one "2020-01-01"
                        |> Cally.Date.focusDate one (date "2020-02-15")
                        |> runSteps one (valued "2020-01-01") [ Helpers.clickPrevious ]
                        |> Result.map
                            (\outcome ->
                                Expect.all
                                    [ always
                                        (render one (valued "2020-01-01") outcome.model
                                            |> hasFocusedDay "15 January"
                                        )
                                    , always
                                        (Helpers.focusedDateOf outcome.model
                                            |> Expect.equal (date "2020-01-15")
                                        )
                                    ]
                                    ()
                            )
                        |> Result.withDefault (Expect.fail "no click handler")
            ]

        -- SKIP "CalendarDate > localization > localizes heading" reason: tests Intl output not reproduced
        , describe "grid"
            [ test "allows arbitrary DOM structure" <|
                \_ ->
                    let
                        html : Html DateEvent
                        html =
                            Cally.Date.view one
                                (valued "2020-01-01")
                                (fromValue one "2020-01-01")
                                [ \context ->
                                    Html.div []
                                        [ Html.div []
                                            [ Html.div [] [ Cally.Month.view { offset = 0 } context ] ]
                                        ]
                                ]
                    in
                    Expect.all
                        [ always
                            (Helpers.query html
                                |> Helpers.monthHeading 0
                                |> Query.has [ Selector.text "January" ]
                            )
                        , always
                            (Helpers.query html
                                |> Helpers.dayNamed "1 January"
                                |> Query.has [ Helpers.ariaPressed True ]
                            )
                        ]
                        ()
            ]
        , describe "focus()"
            [ test "allows targeting different elements" <|
                \_ ->
                    -- `Cally.Date.focus` returns a `Cmd`, which elm-test cannot
                    -- inspect, so this checks that every id the command targets
                    -- is in the rendered DOM. tests-browser/ drives the real
                    -- `Browser.Dom.focus`.
                    let
                        model : Cally.Date.Model
                        model =
                            fromValue one "2020-01-01"

                        html : Html DateEvent
                        html =
                            render one (valued "2020-01-01") model
                    in
                    Expect.all
                        [ always
                            (Helpers.query html
                                |> Query.find [ Selector.id (Base.previousId "cal") ]
                                |> Query.has [ Selector.text "Previous" ]
                            )
                        , always
                            (Helpers.query html
                                |> Query.find [ Selector.id (Base.nextId "cal") ]
                                |> Query.has [ Selector.text "Next" ]
                            )
                        , always
                            (Helpers.query html
                                |> Query.find
                                    [ Selector.id (Base.dayIdFor "cal" model.page model.focusedDate) ]
                                |> Query.has [ Helpers.ariaLabel "1 January" ]
                            )
                        ]
                        ()
            ]
        , test "allows customizing day parts" <|
            \_ ->
                let
                    config : Cally.Date.Config DateEvent
                    config =
                        { one | getDayParts = dayParts }

                    html : Html DateEvent
                    html =
                        render config (valued "2020-01-01") (fromValue config "2020-01-01")
                in
                Expect.all
                    [ always (hasDayPart html "10 January" [ "button", "day", "day-5", "available" ])
                    , always (hasDayPart html "11 January" [ "button", "day", "day-6", "available" ])
                    , always (hasDayPart html "12 January" [ "button", "day", "day-0", "available" ])
                    , always (hasDayPart html "13 January" [ "button", "day", "day-1", "almost-gone" ])
                    , always (hasDayPart html "14 January" [ "button", "day", "day-2", "almost-gone" ])
                    ]
                    ()
        ]



-- FIXTURES


{-| The upstream fixture: `<calendar-date locale="en-GB">` with one month.
-}
one : Cally.Date.Config DateEvent
one =
    Helpers.dateConfig


{-| `months={2}`, paged a whole page at a time.
-}
two : Cally.Date.Config DateEvent
two =
    { one | months = 2 }


{-| `months={2} pageBy="single"`.
-}
single : Cally.Date.Config DateEvent
single =
    { one | months = 2, pageBy = Cally.Date.Single }


valued : String -> Cally.Date.Value
valued iso =
    Just (date iso)


fromValue : Cally.Date.Config DateEvent -> String -> Cally.Date.Model
fromValue config iso =
    Cally.Date.init config (valued iso)


render : Cally.Date.Config DateEvent -> Cally.Date.Value -> Cally.Date.Model -> Html DateEvent
render =
    Helpers.renderDate


isWeekend : Date -> Bool
isWeekend day =
    List.member (Date.weekday day) [ Time.Sat, Time.Sun ]


dayParts : Date -> List String
dayParts day =
    if List.member (Date.toIsoString day) [ "2020-01-10", "2020-01-11", "2020-01-12" ] then
        [ "available" ]

    else if List.member (Date.toIsoString day) [ "2020-01-13", "2020-01-14" ] then
        [ "almost-gone" ]

    else
        []



-- INTERACTIONS


type alias Interaction =
    Html DateEvent -> Result String DateEvent


type alias Outcome =
    Helpers.Outcome Cally.Date.Model DateEvent Cally.Date.FocusTarget


arrow : String -> Interaction
arrow key =
    Helpers.keyDown key { shift = False }


shiftArrow : String -> Interaction
shiftArrow key =
    Helpers.keyDown key { shift = True }


{-| Enter on the day that holds `tabindex="0"`, which the browser turns into a
click on that button.
-}
pressEnter : Interaction
pressEnter html =
    Helpers.query html
        |> Helpers.focusedDay
        |> Event.simulate Event.click
        |> Event.toResult


{-| Two rows down and four columns right, upstream's way of reaching the 19th
from the 1st of a month.
-}
toNineteenth : List Interaction
toNineteenth =
    [ arrow "ArrowDown"
    , arrow "ArrowDown"
    , arrow "ArrowRight"
    , arrow "ArrowRight"
    , arrow "ArrowRight"
    , arrow "ArrowRight"
    ]


{-| Render, interact, update, and repeat, collecting every callback in order.
-}
runSteps :
    Cally.Date.Config DateEvent
    -> Cally.Date.Value
    -> List Interaction
    -> Cally.Date.Model
    -> Result String Outcome
runSteps config value interactions model =
    List.foldl
        (\interaction acc ->
            Result.andThen
                (\outcome ->
                    Helpers.runDate config value outcome.model interaction
                        |> Result.map
                            (\stepped ->
                                { model = stepped.model
                                , events = outcome.events ++ stepped.events
                                , focus =
                                    case stepped.focus of
                                        Just _ ->
                                            stepped.focus

                                        Nothing ->
                                            outcome.focus
                                }
                            )
                )
                acc
        )
        (Ok { model = model, events = [], focus = Nothing })
        interactions



-- EXPECTATIONS


{-| Run each interaction in turn and check the model it produced, the way
upstream asserts after every keypress.
-}
expectSteps :
    Cally.Date.Config DateEvent
    -> Cally.Date.Value
    -> Cally.Date.Model
    -> List ( Interaction, Cally.Date.Model -> Expectation )
    -> Expectation
expectSteps config value model steps =
    List.foldl
        (\( interaction, check ) ( current, checks ) ->
            case Helpers.runDate config value current interaction of
                Ok outcome ->
                    ( outcome.model, checks ++ [ always (check outcome.model) ] )

                Err reason ->
                    ( current, checks ++ [ always (Expect.fail reason) ] )
        )
        ( model, [] )
        steps
        |> Tuple.second
        |> (\checks -> Expect.all checks ())


{-| The same, for upstream's `calendar.focusedDate = "..."` property writes.
-}
expectFocusDates :
    Cally.Date.Config DateEvent
    -> Cally.Date.Model
    -> List ( String, Cally.Date.Model -> Expectation )
    -> Expectation
expectFocusDates config model steps =
    List.foldl
        (\( iso, check ) ( current, checks ) ->
            let
                moved : Cally.Date.Model
                moved =
                    Cally.Date.focusDate config (date iso) current
            in
            ( moved, checks ++ [ always (check moved) ] )
        )
        ( model, [] )
        steps
        |> Tuple.second
        |> (\checks -> Expect.all checks ())


both : (a -> Expectation) -> (a -> Expectation) -> a -> Expectation
both first second subject =
    Expect.all [ always (first subject), always (second subject) ] ()


{-| The heading of every rendered month, in order.
-}
monthsAre : Cally.Date.Config DateEvent -> List String -> Cally.Date.Model -> Expectation
monthsAre config names model =
    let
        html : Html DateEvent
        html =
            render config Nothing model
    in
    Expect.all
        (List.indexedMap
            (\offset name ->
                always
                    (Helpers.query html
                        |> Helpers.monthHeading offset
                        |> Query.has [ Selector.text name ]
                    )
            )
            names
        )
        ()


{-| The heading people can see, which is years only.
-}
headingHas : Cally.Date.Config DateEvent -> List String -> Cally.Date.Model -> Expectation
headingHas config texts model =
    render config Nothing model
        |> Helpers.query
        |> Helpers.visibleHeading
        |> Query.has (List.map Selector.text texts)


focusedDateIs : String -> Cally.Date.Model -> Expectation
focusedDateIs iso model =
    Helpers.focusedDateOf model |> Expect.equal (date iso)


hasFocusedDay : String -> Html DateEvent -> Expectation
hasFocusedDay label html =
    Helpers.query html
        |> Helpers.dayNamed label
        |> Query.has [ attr "tabindex" "0" ]


hasDayPart : Html DateEvent -> String -> List String -> Expectation
hasDayPart html label tokens =
    Helpers.query html
        |> Helpers.dayNamed label
        |> Query.has [ Helpers.part tokens ]


attr : String -> String -> Selector.Selector
attr name value =
    Selector.attribute (Attr.attribute name value)



-- EVENTS


changes : List DateEvent -> List Cally.Date.Value
changes events =
    List.filterMap
        (\event ->
            case event of
                DateChanged value ->
                    Just value

                _ ->
                    Nothing
        )
        events


focusedDays : List DateEvent -> List Date
focusedDays events =
    List.filterMap
        (\event ->
            case event of
                DateFocused focused ->
                    Just focused

                _ ->
                    Nothing
        )
        events
