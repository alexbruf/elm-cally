module Cally.Internal.Base exposing
    ( View
    , dayId
    , dayIdFor
    , focusCmd
    , monthHeadingId
    , nextId
    , parts
    , previousId
    , selectMonthId
    , selectYearId
    , view
    )

{-| The plumbing every picker shares: the `part` attribute helper, the stable
DOM ids focus management needs, and a port of `calendar-base/calendar-base.tsx`.

Cally renders the base into a shadow root and slots the months, the heading and
the two button labels into it. elm-cally has no shadow DOM, so the slots become
ordinary children: `<slot part="heading">` is a `<div part="heading">` and
`<slot part="months">` is a `<div part="months">`.

-}

import Browser.Dom
import Cally.Context exposing (Context, Page)
import Cally.Internal.Calendar as Calendar
import Cally.Internal.Value as Value
import Cally.Locale as Locale exposing (Locale)
import Date exposing (Date)
import Html exposing (Html)
import Html.Attributes as Attr
import Html.Events
import Task


{-| Build a `part` attribute out of tokens, dropping the empty ones. Cally
builds the same strings with template literals, which leaves double spaces in
its output; the tokens and their order are identical.
-}
parts : List String -> Html.Attribute msg
parts tokens =
    tokens
        |> List.filter (not << String.isEmpty)
        |> String.join " "
        |> Attr.attribute "part"



-- IDS


previousId : String -> String
previousId id =
    id ++ "-previous"


nextId : String -> String
nextId id =
    id ++ "-next"


{-| The visually hidden live heading, which labels the group.
-}
headingId : String -> String
headingId id =
    id ++ "-h"


{-| The heading of the month at `offset`, which labels its table.
-}
monthHeadingId : String -> Int -> String
monthHeadingId id offset =
    id ++ "-m" ++ String.fromInt offset ++ "-h"


dayId : String -> Int -> Date -> String
dayId id offset date =
    id ++ "-m" ++ String.fromInt offset ++ "-" ++ Value.formatDate date


{-| The day button that currently holds `tabindex="0"`, found by working out
which rendered month the date falls in.
-}
dayIdFor : String -> Page -> Date -> String
dayIdFor id page date =
    dayId id (Calendar.diffInMonths page.start (Calendar.toYearMonth date)) date


selectYearId : String -> String
selectYearId id =
    id ++ "-select-year"


selectMonthId : String -> String
selectMonthId id =
    id ++ "-select-month"


{-| `Browser.Dom.focus`, ignoring the result. Cally does the same thing with
`setTimeout(focus)` and no error handling.
-}
focusCmd : msg -> String -> Cmd msg
focusCmd noop id =
    Task.attempt (always noop) (Browser.Dom.focus id)



-- VIEW


{-| Everything `view` needs that is not already in the `Context`. `onPrevious`
and `onNext` are `Nothing` when the page already contains `min` or `max`, which
is how Cally disables the buttons.
-}
type alias View msg =
    { element : String
    , context : Context msg
    , previous : Html msg
    , next : Html msg
    , heading : Maybe (Context msg -> Html msg)
    , onPrevious : Maybe msg
    , onNext : Maybe msg
    , children : List (Context msg -> Html msg)
    }


view : View msg -> Html msg
view config =
    let
        context : Context msg
        context =
            config.context

        locale : Locale
        locale =
            context.locale
    in
    Html.node config.element
        []
        [ Html.div
            [ Attr.attribute "role" "group"
            , Attr.attribute "aria-labelledby" (headingId context.id)
            , parts [ "container" ]
            ]
            [ Html.div
                [ Attr.id (headingId context.id)
                , Attr.class "vh"
                , Attr.attribute "aria-live" "polite"
                , Attr.attribute "aria-atomic" "true"
                ]
                [ Html.text (rangeHeading locale verboseFormat context.page) ]
            , Html.div [ parts [ "header" ] ]
                [ button (previousId context.id) "previous" config.onPrevious config.previous
                , Html.div [ parts [ "heading" ] ]
                    [ case config.heading of
                        Just custom ->
                            custom context

                        Nothing ->
                            Html.div [ Attr.attribute "aria-hidden" "true" ]
                                [ Html.text (rangeHeading locale visibleFormat context.page) ]
                    ]
                , button (nextId context.id) "next" config.onNext config.next
                ]
            , Html.div [ parts [ "months" ] ]
                (List.map (\child -> child context) config.children)
            ]
        ]


{-| Cally's `formatVerbose`, `{ year: "numeric", month: "long" }`.
-}
verboseFormat : Locale.HeadingFormat
verboseFormat =
    { year = Just Locale.YearNumeric, month = Just Locale.MonthLong }


{-| Cally's `format`, `{ year: "numeric" }`.
-}
visibleFormat : Locale.HeadingFormat
visibleFormat =
    { year = Just Locale.YearNumeric, month = Nothing }


rangeHeading : Locale -> Locale.HeadingFormat -> Page -> String
rangeHeading locale format page =
    locale.yearMonthRange format page.start page.end


button : String -> String -> Maybe msg -> Html msg -> Html msg
button id name onPress label =
    Html.button
        (Attr.id id
            :: parts [ "button", name, disabledToken onPress ]
            :: (case onPress of
                    Just msg ->
                        [ Html.Events.onClick msg ]

                    Nothing ->
                        [ Attr.attribute "aria-disabled" "true" ]
               )
        )
        [ label ]


disabledToken : Maybe msg -> String
disabledToken onPress =
    case onPress of
        Just _ ->
            ""

        Nothing ->
            "disabled"
