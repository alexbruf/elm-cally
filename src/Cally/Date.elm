module Cally.Date exposing
    ( Value, Model, Msg, Config
    , PageBy(..), FocusTarget(..)
    , defaultConfig, init
    , view, update, updateWith
    , focus, focusDate, context
    , previous, next
    )

{-| The single-date picker, a port of `calendar-date/calendar-date.tsx`.

Renders as `<calendar-date>` with the same `part` attributes, aria attributes
and keyboard behaviour as Cally, in the light DOM.

    type Msg
        = CalendarMsg Cally.Date.Msg
        | Picked Cally.Date.Value

    config : Cally.Date.Config Msg
    config =
        Cally.Date.defaultConfig
            { id = "start-date"
            , today = model.today
            , locale = Cally.Locale.enGB
            , toMsg = CalendarMsg
            , onChange = Picked
            }

    view =
        Cally.Date.view config
            model.value
            model.calendar
            [ Cally.Month.view { offset = 0 } ]

The value is yours: `view` and `update` both take it, and `onChange` hands you
the new one.

@docs Value, Model, Msg, Config
@docs PageBy, FocusTarget
@docs defaultConfig, init
@docs view, update, updateWith
@docs focus, focusDate, context
@docs previous, next

-}

import Cally.Context exposing (Context, Page, Selection(..))
import Cally.Internal.Base as Base
import Cally.Internal.Calendar as Calendar
import Cally.Internal.Page as PageInternal
import Cally.Locale as Locale exposing (Locale, WeekdayFormat)
import Date exposing (Date)
import Html exposing (Html)
import Task
import Time exposing (Weekday)


{-| What this picker selects: one date, or none.
-}
type alias Value =
    Maybe Date


{-| Everything the picker remembers for itself: which day the roving
`tabindex` is on, and which months are on screen.
-}
type alias Model =
    { focusedDate : Date, page : Page }


{-| Opaque. Route it back with `update` through `Config.toMsg`.
-}
type Msg
    = SelectDay Date
    | FocusDay Date
    | Hovered
    | PreviousPage
    | NextPage
    | Focused


{-| How the previous and next buttons move: a whole page of `months` at a time,
or one month at a time. Cally's `page-by`.
-}
type PageBy
    = Months
    | Single


{-| What `focus` should put the browser focus on.
-}
type FocusTarget
    = Day
    | Next
    | Previous


{-| Everything Cally takes as a prop, plus the messages this picker sends you.

`id` prefixes every DOM id the picker renders, so it must be unique on the page
and stable across renders; `focus` uses those ids.

-}
type alias Config msg =
    { id : String
    , today : Date
    , locale : Locale
    , min : Maybe Date
    , max : Maybe Date
    , months : Int
    , pageBy : PageBy
    , firstDayOfWeek : Weekday
    , formatWeekday : WeekdayFormat
    , showOutsideDays : Bool
    , showWeekNumbers : Bool
    , isDateDisallowed : Date -> Bool
    , getDayParts : Date -> List String
    , previous : Html msg
    , next : Html msg
    , heading : Maybe (Context msg -> Html msg)
    , toMsg : Msg -> msg
    , onChange : Value -> msg
    , onFocusDay : Maybe (Date -> msg)
    , onPageChange : Maybe (( Date, Date ) -> msg)
    }


{-| A `Config` with Cally's defaults: one month, paged by `months`, narrow
weekday names, no outside days, no week numbers, and the locale's own first day
of the week.
-}
defaultConfig :
    { id : String
    , today : Date
    , locale : Locale
    , toMsg : Msg -> msg
    , onChange : Value -> msg
    }
    -> Config msg
defaultConfig given =
    { id = given.id
    , today = given.today
    , locale = given.locale
    , min = Nothing
    , max = Nothing
    , months = 1
    , pageBy = Months
    , firstDayOfWeek = given.locale.firstDayOfWeek
    , formatWeekday = Locale.WeekdayNarrow
    , showOutsideDays = False
    , showWeekNumbers = False
    , isDateDisallowed = always False
    , getDayParts = always []
    , previous = Html.text given.locale.previousLabel
    , next = Html.text given.locale.nextLabel
    , heading = Nothing
    , toMsg = given.toMsg
    , onChange = given.onChange
    , onFocusDay = Nothing
    , onPageChange = Nothing
    }


{-| The starting model. Focus lands on the value, or on `today` when there is
no value, clamped to `min` and `max`.
-}
init : Config msg -> Value -> Model
init config value =
    let
        focused : Date
        focused =
            Calendar.clamp config.min
                config.max
                (Maybe.withDefault config.today value)
    in
    { focusedDate = focused
    , page = PageInternal.create (options config).months (Calendar.toYearMonth focused)
    }


{-| Move the roving focus, Cally's `focused-date` property. The date is clamped
to `min` and `max`, and the page follows it.
-}
focusDate : Config msg -> Date -> Model -> Model
focusDate config date model =
    let
        moved : PageInternal.Moved
        moved =
            PageInternal.toFocus (options config)
                model.page
                (Calendar.clamp config.min config.max date)
    in
    { model | focusedDate = moved.focusedDate, page = moved.page }


{-| The `Context` this picker hands its children. Exposed so you can build a
child on your own, and so tests can inspect it.
-}
context : Config msg -> Value -> Model -> Context msg
context config value model =
    { id = config.id
    , selection = SelectedDate value
    , today = config.today
    , locale = config.locale
    , min = config.min
    , max = config.max
    , firstDayOfWeek = config.firstDayOfWeek
    , isDateDisallowed = config.isDateDisallowed
    , getDayParts = config.getDayParts
    , page = model.page
    , focusedDate = model.focusedDate
    , showOutsideDays = config.showOutsideDays
    , showWeekNumbers = config.showWeekNumbers
    , formatWeekday = config.formatWeekday
    , onSelectDay = config.toMsg << SelectDay
    , onFocusDay = config.toMsg << FocusDay
    , onHoverDay = always (config.toMsg Hovered)
    }


{-| Render the picker. The children are the months, and anything else that
reads the `Context`; each one is applied to the `Context` so it can sit
anywhere in the tree.
-}
view : Config msg -> Value -> Model -> List (Context msg -> Html msg) -> Html msg
view config value model children =
    let
        opts : PageInternal.Options
        opts =
            options config
    in
    Base.view
        { element = "calendar-date"
        , context = context config value model
        , previous = config.previous
        , next = config.next
        , heading = config.heading
        , onPrevious =
            if PageInternal.previousDisabled opts model.page then
                Nothing

            else
                Just (config.toMsg PreviousPage)
        , onNext =
            if PageInternal.nextDisabled opts model.page then
                Nothing

            else
                Just (config.toMsg NextPage)
        , children = children
        }


{-| The pure core of `update`.

`events` are the callbacks the message produced, in the order Cally dispatches
them, and `focus` is the element the picker wants the browser focus on
afterwards (Cally's `setTimeout(focus)`). `update` is this function with the
two turned into commands; tests use this one.

-}
updateWith :
    Config msg
    -> Value
    -> Msg
    -> Model
    -> { model : Model, events : List msg, focus : Maybe FocusTarget }
updateWith config _ msg model =
    case msg of
        Focused ->
            unchanged model

        Hovered ->
            unchanged model

        FocusDay date ->
            focusDay config model date

        SelectDay date ->
            let
                moved : { model : Model, events : List msg, focus : Maybe FocusTarget }
                moved =
                    focusDay config model date
            in
            { moved | events = config.onChange (Just date) :: moved.events }

        PreviousPage ->
            pageBy config model -(options config).step

        NextPage ->
            pageBy config model (options config).step


{-| The `update` you wire into your own.

Consumer callbacks (`onChange`, `onFocusDay`, `onPageChange`) come back as
commands, so they arrive as ordinary messages on the next update. The command
also carries the `Browser.Dom.focus` call that keyboard navigation needs.

-}
update : Config msg -> Value -> Msg -> Model -> ( Model, Cmd msg )
update config value msg model =
    let
        result : { model : Model, events : List msg, focus : Maybe FocusTarget }
        result =
            updateWith config value msg model
    in
    ( result.model
    , Cmd.batch
        (List.map send result.events
            ++ (case result.focus of
                    Just target ->
                        [ focus config result.model target ]

                    Nothing ->
                        []
               )
        )
    )


{-| Put the browser focus on the day that holds `tabindex="0"`, or on one of
the paging buttons. Cally's `focus({ target })`.
-}
focus : Config msg -> Model -> FocusTarget -> Cmd msg
focus config model target =
    Base.focusCmd (config.toMsg Focused) <|
        case target of
            Day ->
                Base.dayIdFor config.id model.page model.focusedDate

            Next ->
                Base.nextId config.id

            Previous ->
                Base.previousId config.id


{-| The message the previous button sends, for driving the picker yourself.
-}
previous : Msg
previous =
    PreviousPage


{-| The message the next button sends, for driving the picker yourself.
-}
next : Msg
next =
    NextPage



-- INTERNALS


send : msg -> Cmd msg
send msg =
    Task.perform identity (Task.succeed msg)


options : Config msg -> PageInternal.Options
options config =
    let
        months : Int
        months =
            Basics.max 1 config.months
    in
    { months = months
    , step =
        case config.pageBy of
            Single ->
                1

            Months ->
                months
    , min = config.min
    , max = config.max
    }


unchanged : Model -> { model : Model, events : List msg, focus : Maybe FocusTarget }
unchanged model =
    { model = model, events = [], focus = Nothing }


focusDay :
    Config msg
    -> Model
    -> Date
    -> { model : Model, events : List msg, focus : Maybe FocusTarget }
focusDay config model date =
    let
        clamped : Date
        clamped =
            Calendar.clamp config.min config.max date

        moved : PageInternal.Moved
        moved =
            PageInternal.toFocus (options config) model.page clamped
    in
    { model = { model | focusedDate = moved.focusedDate, page = moved.page }
    , events =
        focusEvents config
            { requested = clamped
            , moved = moved
            , wasPage = model.page
            }
    , focus = Just Day
    }


pageBy :
    Config msg
    -> Model
    -> Int
    -> { model : Model, events : List msg, focus : Maybe FocusTarget }
pageBy config model by =
    let
        moved : PageInternal.Moved
        moved =
            PageInternal.byStep (options config) model.page model.focusedDate by
    in
    { model = { model | focusedDate = moved.focusedDate, page = moved.page }
    , events =
        List.filterMap identity
            [ if moved.shifted then
                Maybe.map (\f -> f moved.focusedDate) config.onFocusDay

              else
                Nothing
            , Maybe.map (\f -> f (PageInternal.bounds moved.page)) config.onPageChange
            ]
    , focus = Nothing
    }


focusEvents :
    Config msg
    -> { requested : Date, moved : PageInternal.Moved, wasPage : Page }
    -> List msg
focusEvents config { requested, moved, wasPage } =
    List.filterMap identity
        [ Maybe.map (\f -> f requested) config.onFocusDay
        , if moved.shifted then
            Maybe.map (\f -> f moved.focusedDate) config.onFocusDay

          else
            Nothing
        , if moved.page /= wasPage then
            Maybe.map (\f -> f (PageInternal.bounds moved.page)) config.onPageChange

          else
            Nothing
        ]
