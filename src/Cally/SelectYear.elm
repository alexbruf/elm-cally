module Cally.SelectYear exposing (view)

{-| A year `<select>`, a port of
`calendar-year-month/calendar-select-year.tsx`.

It is a child of a picker, so it goes where any other child goes. Cally puts it
in the heading slot:

    Cally.Date.view { config | heading = Just heading } value model
        [ Cally.Month.view { offset = 0 } ]

    heading context =
        Html.div []
            [ Cally.SelectYear.view { maxYears = 20 } context
            , Cally.SelectMonth.view { formatMonth = Cally.Locale.MonthLong } context
            ]

@docs view

-}

import Cally.Context exposing (Context)
import Cally.Internal.Base as Base exposing (parts)
import Date
import Html exposing (Html)
import Html.Attributes as Attr
import Html.Events
import Json.Decode as Decode


{-| Render the year select. `maxYears` is how many years to offer, centred on
the focused year and then clipped to `min` and `max`. Cally's default is 20.
-}
view : { maxYears : Int } -> Context msg -> Html msg
view { maxYears } context =
    let
        currentYear : Int
        currentYear =
            Date.year context.focusedDate

        halfRange : Int
        halfRange =
            maxYears // 2

        low : Int
        low =
            case context.min of
                Just min ->
                    Basics.max (currentYear - halfRange) (Date.year min)

                Nothing ->
                    currentYear - halfRange

        high : Int
        high =
            case context.max of
                Just max ->
                    Basics.min (currentYear + (maxYears - halfRange - 1)) (Date.year max)

                Nothing ->
                    currentYear + (maxYears - halfRange - 1)
    in
    Html.node "calendar-select-year"
        []
        [ Html.label
            [ parts [ "label" ], Attr.for (Base.selectYearId context.id) ]
            [ Html.text context.locale.yearLabel ]
        , Html.select
            [ Attr.id (Base.selectYearId context.id)
            , parts [ "select" ]
            , onChange currentYear context
            ]
            (List.map (option currentYear) (List.range low high))
        ]


option : Int -> Int -> Html msg
option currentYear year =
    Html.option
        [ parts [ "option" ]
        , Attr.value (String.fromInt year)
        , Attr.selected (year == currentYear)
        ]
        [ Html.text (String.fromInt year) ]


onChange : Int -> Context msg -> Html.Attribute msg
onChange currentYear context =
    Html.Events.on "change"
        (Html.Events.targetValue
            |> Decode.andThen
                (\value ->
                    case String.toInt value of
                        Just year ->
                            Decode.succeed
                                (context.onFocusDay
                                    (Date.add Date.Years
                                        (year - currentYear)
                                        context.focusedDate
                                    )
                                )

                        Nothing ->
                            Decode.fail ("not a year: " ++ value)
                )
        )
