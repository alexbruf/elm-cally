module Main exposing (main)

{-| Demo app for `elm-cally`, and the fixture Playwright drives (see
`tests-browser/`).

Shows every picker shape called out in `SPEC.md` section 8: a single date
picker, a range picker, a multi picker, a 2-month range picker, a date picker
with week numbers and outside days, a date picker whose heading is
`Cally.SelectYear` + `Cally.SelectMonth`, and an RTL date picker using a
sample Arabic locale.

`today` comes from `Time.now` + `Time.here` at init (there is no `Intl` and no
`Date.now` in Elm), so nothing renders until it arrives.

-}

import Browser
import Cally.Context exposing (Context)
import Cally.Date as CallyDate
import Cally.Locale as Locale
import Cally.Month as Month
import Cally.Multi as CallyMulti
import Cally.Range as CallyRange
import Cally.SelectMonth as SelectMonth
import Cally.SelectYear as SelectYear
import Date exposing (Date)
import Html exposing (Html)
import Html.Attributes as Attr
import Html.Events as Events
import LocaleAr
import Task
import Time



-- MODEL


{-| A picker's own model plus the value it currently holds. The value lives
in the consumer (us), per the API contract.
-}
type alias Picker model value =
    { model : model, value : value }


{-| Everything that needs `today` to exist, so it is only ever constructed
once `GotToday` arrives.
-}
type alias State =
    { today : Date
    , single : Picker CallyDate.Model CallyDate.Value
    , range : Picker CallyRange.Model CallyRange.Value
    , multi : Picker CallyMulti.Model CallyMulti.Value
    , range2 : Picker CallyRange.Model CallyRange.Value
    , weeknum : Picker CallyDate.Model CallyDate.Value
    , selectyear : Picker CallyDate.Model CallyDate.Value
    , rtl : Picker CallyDate.Model CallyDate.Value
    }


{-| `Nothing` until `Time.now`/`Time.here` resolve; the view renders nothing
until then.
-}
type alias Model =
    { state : Maybe State }


init : () -> ( Model, Cmd Msg )
init _ =
    ( { state = Nothing }
    , Task.perform GotToday (Task.map2 Date.fromPosix Time.here Time.now)
    )


initState : Date -> State
initState today =
    { today = today
    , single = { model = CallyDate.init (configSingle today) Nothing, value = Nothing }
    , range = { model = CallyRange.init (configRange today) Nothing, value = Nothing }
    , multi = { model = CallyMulti.init (configMulti today) [], value = [] }
    , range2 = { model = CallyRange.init (configRange2 today) Nothing, value = Nothing }
    , weeknum = { model = CallyDate.init (configWeeknum today) Nothing, value = Nothing }
    , selectyear = { model = CallyDate.init (configSelectyear today) Nothing, value = Nothing }
    , rtl = { model = CallyDate.init (configRtl today) Nothing, value = Nothing }
    }



-- CONFIG
--
-- One `Config` per section. Each is a function of `today` because `Config`
-- requires it and `today` is not known until `GotToday`.


configSingle : Date -> CallyDate.Config Msg
configSingle today =
    CallyDate.defaultConfig
        { id = "single"
        , today = today
        , locale = Locale.enGB
        , toMsg = SingleMsg
        , onChange = SingleChanged
        }


configRange : Date -> CallyRange.Config Msg
configRange today =
    CallyRange.defaultConfig
        { id = "range"
        , today = today
        , locale = Locale.enGB
        , toMsg = RangeMsg
        , onChange = RangeChanged
        }


configMulti : Date -> CallyMulti.Config Msg
configMulti today =
    CallyMulti.defaultConfig
        { id = "multi"
        , today = today
        , locale = Locale.enGB
        , toMsg = MultiMsg
        , onChange = MultiChanged
        }


configRange2 : Date -> CallyRange.Config Msg
configRange2 today =
    let
        base : CallyRange.Config Msg
        base =
            CallyRange.defaultConfig
                { id = "range2"
                , today = today
                , locale = Locale.enGB
                , toMsg = Range2Msg
                , onChange = Range2Changed
                }
    in
    { base | months = 2 }


configWeeknum : Date -> CallyDate.Config Msg
configWeeknum today =
    let
        base : CallyDate.Config Msg
        base =
            CallyDate.defaultConfig
                { id = "weeknum"
                , today = today
                , locale = Locale.enGB
                , toMsg = WeeknumMsg
                , onChange = WeeknumChanged
                }
    in
    { base | showWeekNumbers = True, showOutsideDays = True }


configSelectyear : Date -> CallyDate.Config Msg
configSelectyear today =
    let
        base : CallyDate.Config Msg
        base =
            CallyDate.defaultConfig
                { id = "selectyear"
                , today = today
                , locale = Locale.enGB
                , toMsg = SelectyearMsg
                , onChange = SelectyearChanged
                }
    in
    { base | heading = Just selectYearMonthHeading }


selectYearMonthHeading : Context Msg -> Html Msg
selectYearMonthHeading context =
    Html.div [ Attr.class "select-heading" ]
        [ SelectYear.view { maxYears = 20 } context
        , SelectMonth.view { formatMonth = Locale.MonthLong } context
        ]


configRtl : Date -> CallyDate.Config Msg
configRtl today =
    CallyDate.defaultConfig
        { id = "rtl"
        , today = today
        , locale = LocaleAr.locale
        , toMsg = RtlMsg
        , onChange = RtlChanged
        }



-- UPDATE


type Msg
    = GotToday Date
    | SingleMsg CallyDate.Msg
    | SingleChanged CallyDate.Value
    | SingleFocus CallyDate.FocusTarget
    | RangeMsg CallyRange.Msg
    | RangeChanged CallyRange.Value
    | RangeFocus CallyRange.FocusTarget
    | MultiMsg CallyMulti.Msg
    | MultiChanged CallyMulti.Value
    | MultiFocus CallyMulti.FocusTarget
    | Range2Msg CallyRange.Msg
    | Range2Changed CallyRange.Value
    | Range2Focus CallyRange.FocusTarget
    | WeeknumMsg CallyDate.Msg
    | WeeknumChanged CallyDate.Value
    | WeeknumFocus CallyDate.FocusTarget
    | SelectyearMsg CallyDate.Msg
    | SelectyearChanged CallyDate.Value
    | SelectyearFocus CallyDate.FocusTarget
    | RtlMsg CallyDate.Msg
    | RtlChanged CallyDate.Value
    | RtlFocus CallyDate.FocusTarget


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    case model.state of
        Nothing ->
            case msg of
                GotToday today ->
                    ( { model | state = Just (initState today) }, Cmd.none )

                _ ->
                    ( model, Cmd.none )

        Just state ->
            let
                ( newState, cmd ) =
                    updateState msg state
            in
            ( { model | state = Just newState }, cmd )


updateState : Msg -> State -> ( State, Cmd Msg )
updateState msg state =
    case msg of
        GotToday _ ->
            ( state, Cmd.none )

        SingleMsg subMsg ->
            let
                ( pickerModel, cmd ) =
                    CallyDate.update (configSingle state.today) state.single.value subMsg state.single.model

                single : Picker CallyDate.Model CallyDate.Value
                single =
                    state.single
            in
            ( { state | single = { single | model = pickerModel } }, cmd )

        SingleChanged value ->
            let
                single : Picker CallyDate.Model CallyDate.Value
                single =
                    state.single
            in
            ( { state | single = { single | value = value } }, Cmd.none )

        SingleFocus target ->
            ( state, CallyDate.focus (configSingle state.today) state.single.model target )

        RangeMsg subMsg ->
            let
                ( pickerModel, cmd ) =
                    CallyRange.update (configRange state.today) state.range.value subMsg state.range.model

                range : Picker CallyRange.Model CallyRange.Value
                range =
                    state.range
            in
            ( { state | range = { range | model = pickerModel } }, cmd )

        RangeChanged value ->
            let
                range : Picker CallyRange.Model CallyRange.Value
                range =
                    state.range
            in
            ( { state | range = { range | value = value } }, Cmd.none )

        RangeFocus target ->
            ( state, CallyRange.focus (configRange state.today) state.range.model target )

        MultiMsg subMsg ->
            let
                ( pickerModel, cmd ) =
                    CallyMulti.update (configMulti state.today) state.multi.value subMsg state.multi.model

                multi : Picker CallyMulti.Model CallyMulti.Value
                multi =
                    state.multi
            in
            ( { state | multi = { multi | model = pickerModel } }, cmd )

        MultiChanged value ->
            let
                multi : Picker CallyMulti.Model CallyMulti.Value
                multi =
                    state.multi
            in
            ( { state | multi = { multi | value = value } }, Cmd.none )

        MultiFocus target ->
            ( state, CallyMulti.focus (configMulti state.today) state.multi.model target )

        Range2Msg subMsg ->
            let
                ( pickerModel, cmd ) =
                    CallyRange.update (configRange2 state.today) state.range2.value subMsg state.range2.model

                range2 : Picker CallyRange.Model CallyRange.Value
                range2 =
                    state.range2
            in
            ( { state | range2 = { range2 | model = pickerModel } }, cmd )

        Range2Changed value ->
            let
                range2 : Picker CallyRange.Model CallyRange.Value
                range2 =
                    state.range2
            in
            ( { state | range2 = { range2 | value = value } }, Cmd.none )

        Range2Focus target ->
            ( state, CallyRange.focus (configRange2 state.today) state.range2.model target )

        WeeknumMsg subMsg ->
            let
                ( pickerModel, cmd ) =
                    CallyDate.update (configWeeknum state.today) state.weeknum.value subMsg state.weeknum.model

                weeknum : Picker CallyDate.Model CallyDate.Value
                weeknum =
                    state.weeknum
            in
            ( { state | weeknum = { weeknum | model = pickerModel } }, cmd )

        WeeknumChanged value ->
            let
                weeknum : Picker CallyDate.Model CallyDate.Value
                weeknum =
                    state.weeknum
            in
            ( { state | weeknum = { weeknum | value = value } }, Cmd.none )

        WeeknumFocus target ->
            ( state, CallyDate.focus (configWeeknum state.today) state.weeknum.model target )

        SelectyearMsg subMsg ->
            let
                ( pickerModel, cmd ) =
                    CallyDate.update (configSelectyear state.today) state.selectyear.value subMsg state.selectyear.model

                selectyear : Picker CallyDate.Model CallyDate.Value
                selectyear =
                    state.selectyear
            in
            ( { state | selectyear = { selectyear | model = pickerModel } }, cmd )

        SelectyearChanged value ->
            let
                selectyear : Picker CallyDate.Model CallyDate.Value
                selectyear =
                    state.selectyear
            in
            ( { state | selectyear = { selectyear | value = value } }, Cmd.none )

        SelectyearFocus target ->
            ( state, CallyDate.focus (configSelectyear state.today) state.selectyear.model target )

        RtlMsg subMsg ->
            let
                ( pickerModel, cmd ) =
                    CallyDate.update (configRtl state.today) state.rtl.value subMsg state.rtl.model

                rtl : Picker CallyDate.Model CallyDate.Value
                rtl =
                    state.rtl
            in
            ( { state | rtl = { rtl | model = pickerModel } }, cmd )

        RtlChanged value ->
            let
                rtl : Picker CallyDate.Model CallyDate.Value
                rtl =
                    state.rtl
            in
            ( { state | rtl = { rtl | value = value } }, Cmd.none )

        RtlFocus target ->
            ( state, CallyDate.focus (configRtl state.today) state.rtl.model target )



-- VIEW


view : Model -> Html Msg
view model =
    case model.state of
        Nothing ->
            Html.text ""

        Just state ->
            Html.node "main"
                [ Attr.id "app" ]
                [ Html.h1 [] [ Html.text "elm-cally demo" ]
                , viewSingleSection state
                , viewRangeSection state
                , viewMultiSection state
                , viewRange2Section state
                , viewWeeknumSection state
                , viewSelectyearSection state
                , viewRtlSection state
                ]


viewSingleSection : State -> Html Msg
viewSingleSection state =
    sectionWithHeading "single-section"
        "Single date picker"
        [ CallyDate.view (configSingle state.today)
            state.single.value
            state.single.model
            [ Month.view { offset = 0 } ]
        , valueBlock "single" (formatDateValue state.single.value)
        , focusButtons SingleFocus
            { day = CallyDate.Day, next = CallyDate.Next, previous = CallyDate.Previous }
        ]


viewRangeSection : State -> Html Msg
viewRangeSection state =
    sectionWithHeading "range-section"
        "Range picker"
        [ CallyRange.view (configRange state.today)
            state.range.value
            state.range.model
            [ Month.view { offset = 0 } ]
        , valueBlock "range" (formatRangeValue state.range.value)
        , focusButtons RangeFocus
            { day = CallyRange.Day, next = CallyRange.Next, previous = CallyRange.Previous }
        ]


viewMultiSection : State -> Html Msg
viewMultiSection state =
    sectionWithHeading "multi-section"
        "Multi picker"
        [ CallyMulti.view (configMulti state.today)
            state.multi.value
            state.multi.model
            [ Month.view { offset = 0 } ]
        , valueBlock "multi" (formatMultiValue state.multi.value)
        , focusButtons MultiFocus
            { day = CallyMulti.Day, next = CallyMulti.Next, previous = CallyMulti.Previous }
        ]


viewRange2Section : State -> Html Msg
viewRange2Section state =
    sectionWithHeading "range2-section"
        "2-month range picker"
        [ CallyRange.view (configRange2 state.today)
            state.range2.value
            state.range2.model
            [ Month.view { offset = 0 }, Month.view { offset = 1 } ]
        , valueBlock "range2" (formatRangeValue state.range2.value)
        , focusButtons Range2Focus
            { day = CallyRange.Day, next = CallyRange.Next, previous = CallyRange.Previous }
        ]


viewWeeknumSection : State -> Html Msg
viewWeeknumSection state =
    sectionWithHeading "weeknum-section"
        "Week numbers + outside days"
        [ CallyDate.view (configWeeknum state.today)
            state.weeknum.value
            state.weeknum.model
            [ Month.view { offset = 0 } ]
        , valueBlock "weeknum" (formatDateValue state.weeknum.value)
        , focusButtons WeeknumFocus
            { day = CallyDate.Day, next = CallyDate.Next, previous = CallyDate.Previous }
        ]


viewSelectyearSection : State -> Html Msg
viewSelectyearSection state =
    sectionWithHeading "selectyear-section"
        "Select year / month heading"
        [ CallyDate.view (configSelectyear state.today)
            state.selectyear.value
            state.selectyear.model
            [ Month.view { offset = 0 } ]
        , valueBlock "selectyear" (formatDateValue state.selectyear.value)
        , focusButtons SelectyearFocus
            { day = CallyDate.Day, next = CallyDate.Next, previous = CallyDate.Previous }
        ]


viewRtlSection : State -> Html Msg
viewRtlSection state =
    sectionWithHeading "rtl-section"
        "RTL (sample Arabic locale)"
        [ Html.div [ Attr.attribute "dir" "rtl" ]
            [ CallyDate.view (configRtl state.today)
                state.rtl.value
                state.rtl.model
                [ Month.view { offset = 0 } ]
            ]
        , valueBlock "rtl" (formatDateValue state.rtl.value)
        , focusButtons RtlFocus
            { day = CallyDate.Day, next = CallyDate.Next, previous = CallyDate.Previous }
        ]



-- VIEW HELPERS


sectionWithHeading : String -> String -> List (Html Msg) -> Html Msg
sectionWithHeading sectionId headingText children =
    Html.section
        [ Attr.id sectionId, Attr.attribute "aria-labelledby" (sectionId ++ "-heading") ]
        (Html.h2 [ Attr.id (sectionId ++ "-heading") ] [ Html.text headingText ] :: children)


{-| The current value as text, and a hidden input carrying the same string,
so Playwright can read both without depending on the calendar's own markup.
-}
valueBlock : String -> String -> Html Msg
valueBlock idPrefix text =
    Html.div [ Attr.class "value-block" ]
        [ Html.p [ Attr.id (idPrefix ++ "-text") ]
            [ Html.text
                ("Value: "
                    ++ (if String.isEmpty text then
                            "(none)"

                        else
                            text
                       )
                )
            ]
        , Html.input
            [ Attr.type_ "hidden"
            , Attr.id (idPrefix ++ "-value")
            , Attr.value text
            ]
            []
        ]


{-| Three buttons driving `focus config model target` directly, so Playwright
can assert focus lands on the right element for each `FocusTarget` without
needing real keyboard input.
-}
focusButtons : (target -> Msg) -> { day : target, next : target, previous : target } -> Html Msg
focusButtons toMsg targets =
    Html.div [ Attr.class "focus-buttons" ]
        [ Html.button [ Attr.type_ "button", Events.onClick (toMsg targets.day) ]
            [ Html.text "Focus day" ]
        , Html.button [ Attr.type_ "button", Events.onClick (toMsg targets.next) ]
            [ Html.text "Focus next" ]
        , Html.button [ Attr.type_ "button", Events.onClick (toMsg targets.previous) ]
            [ Html.text "Focus previous" ]
        ]


formatDateValue : CallyDate.Value -> String
formatDateValue value =
    case value of
        Just date ->
            Date.toIsoString date

        Nothing ->
            ""


formatRangeValue : CallyRange.Value -> String
formatRangeValue value =
    case value of
        Just ( start, end ) ->
            Date.toIsoString start ++ "/" ++ Date.toIsoString end

        Nothing ->
            ""


formatMultiValue : CallyMulti.Value -> String
formatMultiValue values =
    values
        |> List.map Date.toIsoString
        |> String.join " "



-- MAIN


main : Program () Model Msg
main =
    Browser.element
        { init = init
        , update = update
        , view = view
        , subscriptions = \_ -> Sub.none
        }
