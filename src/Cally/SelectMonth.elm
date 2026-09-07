module Cally.SelectMonth exposing (view)

{-| A month `<select>`, a port of
`calendar-year-month/calendar-select-month.tsx`.

It is a child of a picker, so it goes where any other child goes; see
`Cally.SelectYear` for an example that puts both selects in the heading.

@docs view

-}

import Cally.Context exposing (Context)
import Cally.Internal.Base as Base exposing (parts)
import Cally.Internal.Calendar as Calendar
import Cally.Locale as Locale exposing (MonthFormat)
import Date
import Html exposing (Html)
import Html.Attributes as Attr
import Html.Events
import Json.Decode as Decode


{-| Render the month select. Every month of the focused year is offered;
months outside `min` and `max` are `disabled` rather than dropped, exactly as
Cally does it. `formatMonth` defaults to `MonthLong` in Cally.
-}
view : { formatMonth : MonthFormat } -> Context msg -> Html msg
view { formatMonth } context =
    let
        focused : Locale.YearMonth
        focused =
            Calendar.toYearMonth context.focusedDate
    in
    Html.node "calendar-select-month"
        []
        [ Html.label
            [ parts [ "label" ], Attr.for (Base.selectMonthId context.id) ]
            [ Html.text context.locale.monthLabel ]
        , Html.select
            [ Attr.id (Base.selectMonthId context.id)
            , parts [ "select" ]
            , onChange focused context
            ]
            (List.map (option formatMonth focused context) (List.range 1 12))
        ]


option : MonthFormat -> Locale.YearMonth -> Context msg -> Int -> Html msg
option formatMonth focused context number =
    let
        month : Date.Month
        month =
            Date.numberToMonth number

        yearMonth : Locale.YearMonth
        yearMonth =
            { focused | month = month }

        outOfRange : Maybe Date.Date -> Order -> Bool
        outOfRange bound order =
            case bound of
                Just date ->
                    Calendar.compareYearMonth yearMonth (Calendar.toYearMonth date) == order

                Nothing ->
                    False
    in
    Html.option
        [ parts [ "option" ]
        , Attr.value (String.fromInt number)
        , Attr.selected (month == focused.month)
        , Attr.disabled (outOfRange context.min LT || outOfRange context.max GT)
        ]
        [ Html.text (context.locale.monthName formatMonth month) ]


onChange : Locale.YearMonth -> Context msg -> Html.Attribute msg
onChange focused context =
    Html.Events.on "change"
        (Html.Events.targetValue
            |> Decode.andThen
                (\value ->
                    case String.toInt value of
                        Just number ->
                            Decode.succeed
                                (context.onFocusDay
                                    (Date.add Date.Months
                                        (number - Date.monthToNumber focused.month)
                                        context.focusedDate
                                    )
                                )

                        Nothing ->
                            Decode.fail ("not a month: " ++ value)
                )
        )
