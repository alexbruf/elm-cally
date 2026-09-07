module Tests.Helpers exposing
    ( today, date, months
    , DateEvent(..), RangeEvent(..), MultiEvent(..)
    , describeDate, describeRange, describeMulti
    , dateConfig, rangeConfig, multiConfig
    , renderDate, renderRange, renderMulti
    , runDate, runRange, runMulti
    , Outcome, stepMsgs, focusedDateOf
    , query, dayNamed, focusedDay, selectedDays, nextButton, previousButton
    , liveHeading, visibleHeading, monthHeading, monthTable
    , part, ariaLabel, ariaPressed
    , clickDay, hoverDay, keyDown, clickNext, clickPrevious, selectValue
    )

{-| The shared harness for the ported Cally tests.

The upstream tests mount a web component and query its shadow root; these
helpers do the equivalent against `Test.Html.Query`, using the stable DOM ids
elm-cally renders (`Config.id` is `"cal"` in every fixture here).

Every fixture uses `Cally.Locale.enGB` and `today = 2026-01-15`, which is the
convention in `CLAUDE.md`.


# Fixtures

@docs today, date, months
@docs DateEvent, RangeEvent, MultiEvent
@docs describeDate, describeRange, describeMulti
@docs dateConfig, rangeConfig, multiConfig


# Rendering and driving

@docs renderDate, renderRange, renderMulti
@docs runDate, runRange, runMulti
@docs Outcome, stepMsgs, focusedDateOf


# Selectors

These mirror the queries in upstream's `utils/test.ts`.

@docs query, dayNamed, focusedDay, selectedDays, nextButton, previousButton
@docs liveHeading, visibleHeading, monthHeading, monthTable
@docs part, ariaLabel, ariaPressed


# Interactions

@docs clickDay, hoverDay, keyDown, clickNext, clickPrevious, selectValue

-}

import Cally.Context exposing (Context)
import Cally.Date
import Cally.Locale as Locale
import Cally.Month
import Cally.Multi
import Cally.Range
import Date exposing (Date)
import Html exposing (Html)
import Html.Attributes as Attr
import Json.Encode as Encode
import Test.Html.Event as Event
import Test.Html.Query as Query
import Test.Html.Selector as Selector exposing (Selector)



-- FIXTURES


{-| `2026-01-15`, the default `today` for ported tests.
-}
today : Date
today =
    date "2026-01-15"


{-| Parse `YYYY-MM-DD`. An unparseable string becomes rata die 1, which makes
the failing assertion obvious rather than crashing the suite.
-}
date : String -> Date
date iso =
    Date.fromIsoString iso |> Result.withDefault (Date.fromRataDie 1)


{-| `n` months as children, `offset = 0` through `offset = n - 1`.
-}
months : Int -> List (Context msg -> Html msg)
months count =
    List.map (\offset -> Cally.Month.view { offset = offset })
        (List.range 0 (count - 1))


{-| Everything `Cally.Date` can send.
-}
type DateEvent
    = DateChanged Cally.Date.Value
    | DateFocused Date
    | DatePaged ( Date, Date )
    | DateInternal Cally.Date.Msg


{-| Everything `Cally.Range` can send.
-}
type RangeEvent
    = RangeChanged Cally.Range.Value
    | RangeFocused Date
    | RangePaged ( Date, Date )
    | RangeStarted Date
    | RangeEnded Date
    | RangeInternal Cally.Range.Msg


{-| Everything `Cally.Multi` can send.
-}
type MultiEvent
    = MultiChanged Cally.Multi.Value
    | MultiFocused Date
    | MultiPaged ( Date, Date )
    | MultiInternal Cally.Multi.Msg


{-| A one-line summary of an event, for readable expectations and failure
messages.
-}
describeDate : DateEvent -> String
describeDate event =
    case event of
        DateChanged value ->
            "changed " ++ isoMaybe value

        DateFocused focused ->
            "focused " ++ Date.toIsoString focused

        DatePaged bounds ->
            "paged " ++ isoBounds bounds

        DateInternal _ ->
            "internal"


{-| A one-line summary of an event, for readable expectations and failure
messages.
-}
describeRange : RangeEvent -> String
describeRange event =
    case event of
        RangeChanged value ->
            "changed " ++ Maybe.withDefault "nothing" (Maybe.map isoBounds value)

        RangeFocused focused ->
            "focused " ++ Date.toIsoString focused

        RangePaged bounds ->
            "paged " ++ isoBounds bounds

        RangeStarted start ->
            "started " ++ Date.toIsoString start

        RangeEnded end ->
            "ended " ++ Date.toIsoString end

        RangeInternal _ ->
            "internal"


{-| A one-line summary of an event, for readable expectations and failure
messages.
-}
describeMulti : MultiEvent -> String
describeMulti event =
    case event of
        MultiChanged value ->
            "changed " ++ String.join " " (List.map Date.toIsoString value)

        MultiFocused focused ->
            "focused " ++ Date.toIsoString focused

        MultiPaged bounds ->
            "paged " ++ isoBounds bounds

        MultiInternal _ ->
            "internal"


isoMaybe : Maybe Date -> String
isoMaybe value =
    Maybe.withDefault "nothing" (Maybe.map Date.toIsoString value)


isoBounds : ( Date, Date ) -> String
isoBounds ( start, end ) =
    Date.toIsoString start ++ "/" ++ Date.toIsoString end


{-| `Cally.Date.defaultConfig` with every optional callback wired up.
-}
dateConfig : Cally.Date.Config DateEvent
dateConfig =
    let
        base : Cally.Date.Config DateEvent
        base =
            Cally.Date.defaultConfig
                { id = "cal"
                , today = today
                , locale = Locale.enGB
                , toMsg = DateInternal
                , onChange = DateChanged
                }
    in
    { base
        | onFocusDay = Just DateFocused
        , onPageChange = Just DatePaged
    }


{-| `Cally.Range.defaultConfig` with every optional callback wired up.
-}
rangeConfig : Cally.Range.Config RangeEvent
rangeConfig =
    let
        base : Cally.Range.Config RangeEvent
        base =
            Cally.Range.defaultConfig
                { id = "cal"
                , today = today
                , locale = Locale.enGB
                , toMsg = RangeInternal
                , onChange = RangeChanged
                }
    in
    { base
        | onFocusDay = Just RangeFocused
        , onPageChange = Just RangePaged
        , onRangeStart = Just RangeStarted
        , onRangeEnd = Just RangeEnded
    }


{-| `Cally.Multi.defaultConfig` with every optional callback wired up.
-}
multiConfig : Cally.Multi.Config MultiEvent
multiConfig =
    let
        base : Cally.Multi.Config MultiEvent
        base =
            Cally.Multi.defaultConfig
                { id = "cal"
                , today = today
                , locale = Locale.enGB
                , toMsg = MultiInternal
                , onChange = MultiChanged
                }
    in
    { base
        | onFocusDay = Just MultiFocused
        , onPageChange = Just MultiPaged
    }



-- RENDER AND DRIVE


{-| Render the picker with `Config.months` months as children.
-}
renderDate : Cally.Date.Config DateEvent -> Cally.Date.Value -> Cally.Date.Model -> Html DateEvent
renderDate config value model =
    Cally.Date.view config value model (months config.months)


{-| Render the picker with `Config.months` months as children.
-}
renderRange : Cally.Range.Config RangeEvent -> Cally.Range.Value -> Cally.Range.Model -> Html RangeEvent
renderRange config value model =
    Cally.Range.view config value model (months config.months)


{-| Render the picker with `Config.months` months as children.
-}
renderMulti : Cally.Multi.Config MultiEvent -> Cally.Multi.Value -> Cally.Multi.Model -> Html MultiEvent
renderMulti config value model =
    Cally.Multi.view config value model (months config.months)


{-| What `updateWith` returns.
-}
type alias Outcome model msg target =
    { model : model, events : List msg, focus : Maybe target }


{-| Render, run one interaction, and feed the resulting message through
`updateWith`.

    Helpers.runDate Helpers.dateConfig Nothing model (Helpers.clickDay "5 January")

-}
runDate :
    Cally.Date.Config DateEvent
    -> Cally.Date.Value
    -> Cally.Date.Model
    -> (Html DateEvent -> Result String DateEvent)
    -> Result String (Outcome Cally.Date.Model DateEvent Cally.Date.FocusTarget)
runDate config value model interaction =
    renderDate config value model
        |> interaction
        |> Result.andThen
            (\event ->
                case event of
                    DateInternal msg ->
                        Ok (Cally.Date.updateWith config value msg model)

                    _ ->
                        Err "expected a Cally.Date.Msg"
            )


{-| Render, run one interaction, and feed the resulting message through
`updateWith`.
-}
runRange :
    Cally.Range.Config RangeEvent
    -> Cally.Range.Value
    -> Cally.Range.Model
    -> (Html RangeEvent -> Result String RangeEvent)
    -> Result String (Outcome Cally.Range.Model RangeEvent Cally.Range.FocusTarget)
runRange config value model interaction =
    renderRange config value model
        |> interaction
        |> Result.andThen
            (\event ->
                case event of
                    RangeInternal msg ->
                        Ok (Cally.Range.updateWith config value msg model)

                    _ ->
                        Err "expected a Cally.Range.Msg"
            )


{-| Render, run one interaction, and feed the resulting message through
`updateWith`.
-}
runMulti :
    Cally.Multi.Config MultiEvent
    -> Cally.Multi.Value
    -> Cally.Multi.Model
    -> (Html MultiEvent -> Result String MultiEvent)
    -> Result String (Outcome Cally.Multi.Model MultiEvent Cally.Multi.FocusTarget)
runMulti config value model interaction =
    renderMulti config value model
        |> interaction
        |> Result.andThen
            (\event ->
                case event of
                    MultiInternal msg ->
                        Ok (Cally.Multi.updateWith config value msg model)

                    _ ->
                        Err "expected a Cally.Multi.Msg"
            )


{-| Fold a list of picker messages through `updateWith`, collecting every
callback in order and keeping the last focus request.

    Helpers.stepMsgs (Cally.Date.updateWith config value) [ Cally.Date.next ] model

-}
stepMsgs :
    (m -> model -> Outcome model msg target)
    -> List m
    -> model
    -> Outcome model msg target
stepMsgs step msgs model =
    List.foldl
        (\msg acc ->
            let
                next : Outcome model msg target
                next =
                    step msg acc.model
            in
            { model = next.model
            , events = acc.events ++ next.events
            , focus =
                case next.focus of
                    Just _ ->
                        next.focus

                    Nothing ->
                        acc.focus
            }
        )
        { model = model, events = [], focus = Nothing }
        msgs


{-| Any picker model's focused date.
-}
focusedDateOf : { r | focusedDate : Date } -> Date
focusedDateOf model =
    model.focusedDate



-- SELECTORS


{-| `Test.Html.Query.fromHtml`.
-}
query : Html msg -> Query.Single msg
query =
    Query.fromHtml


{-| `button[aria-label="5 January"]`, how upstream finds a day.
-}
dayNamed : String -> Query.Single msg -> Query.Single msg
dayNamed label =
    Query.find [ Selector.tag "button", ariaLabel label ]


{-| `[tabindex="0"]`, the day the roving focus is on.
-}
focusedDay : Query.Single msg -> Query.Single msg
focusedDay =
    Query.find [ Selector.tag "button", Selector.attribute (Attr.attribute "tabindex" "0") ]


{-| `button[aria-pressed="true"]`, upstream's `getSelectedDays`.
-}
selectedDays : Query.Single msg -> Query.Multiple msg
selectedDays =
    Query.findAll [ Selector.tag "button", ariaPressed True ]


{-| The next-page button.
-}
nextButton : Query.Single msg -> Query.Single msg
nextButton =
    Query.find [ Selector.id "cal-next" ]


{-| The previous-page button.
-}
previousButton : Query.Single msg -> Query.Single msg
previousButton =
    Query.find [ Selector.id "cal-previous" ]


{-| The visually hidden live region that labels the group.
-}
liveHeading : Query.Single msg -> Query.Single msg
liveHeading =
    Query.find [ Selector.id "cal-h" ]


{-| The heading people can see: the `[aria-hidden]` child of the base's
`[part="heading"]`. Scoped to `[part="header"]`, because every month heading
carries `part="heading"` too.
-}
visibleHeading : Query.Single msg -> Query.Single msg
visibleHeading =
    Query.find [ part [ "header" ] ]
        >> Query.find [ part [ "heading" ] ]
        >> Query.find [ Selector.attribute (Attr.attribute "aria-hidden" "true") ]


{-| The heading of the month at `offset`.
-}
monthHeading : Int -> Query.Single msg -> Query.Single msg
monthHeading offset =
    Query.find [ Selector.id ("cal-m" ++ String.fromInt offset ++ "-h") ]


{-| The grid of the month at `offset`.
-}
monthTable : Int -> Query.Single msg -> Query.Single msg
monthTable offset =
    Query.findAll [ Selector.tag "table" ] >> Query.index offset


{-| An exact `part` attribute, written as its tokens.
-}
part : List String -> Selector
part tokens =
    Selector.attribute (Attr.attribute "part" (String.join " " tokens))


{-| An `aria-label`.
-}
ariaLabel : String -> Selector
ariaLabel label =
    Selector.attribute (Attr.attribute "aria-label" label)


{-| An `aria-pressed`.
-}
ariaPressed : Bool -> Selector
ariaPressed pressed =
    Selector.attribute
        (Attr.attribute "aria-pressed"
            (if pressed then
                "true"

             else
                "false"
            )
        )



-- INTERACTIONS


{-| Click the day whose `aria-label` is `label`.
-}
clickDay : String -> Html msg -> Result String msg
clickDay label html =
    query html |> dayNamed label |> Event.simulate Event.click |> Event.toResult


{-| `mouseover` the day whose `aria-label` is `label`.
-}
hoverDay : String -> Html msg -> Result String msg
hoverDay label html =
    query html |> dayNamed label |> Event.simulate Event.mouseOver |> Event.toResult


{-| Press a key on the day that currently holds the focus.
-}
keyDown : String -> { shift : Bool } -> Html msg -> Result String msg
keyDown key { shift } html =
    query html
        |> focusedDay
        |> Event.simulate
            (Event.custom "keydown"
                (Encode.object
                    [ ( "key", Encode.string key )
                    , ( "shiftKey", Encode.bool shift )
                    ]
                )
            )
        |> Event.toResult


{-| Click the next-page button.
-}
clickNext : Html msg -> Result String msg
clickNext html =
    query html |> nextButton |> Event.simulate Event.click |> Event.toResult


{-| Click the previous-page button.
-}
clickPrevious : Html msg -> Result String msg
clickPrevious html =
    query html |> previousButton |> Event.simulate Event.click |> Event.toResult


{-| Change the `<select>` with the given id, as `"cal-select-year"`.
-}
selectValue : String -> String -> Html msg -> Result String msg
selectValue id value html =
    query html
        |> Query.find [ Selector.id id ]
        |> Event.simulate
            (Event.custom "change"
                (Encode.object
                    [ ( "target", Encode.object [ ( "value", Encode.string value ) ] ) ]
                )
            )
        |> Event.toResult
