module Cally.Month exposing (view)

{-| The month grid, a port of `calendar-month/calendar-month.tsx` and
`calendar-month/useCalendarMonth.ts`.

A month is a child of a picker, so it takes the `Context` the picker hands it:

    Cally.Date.view config
        value
        model
        [ Cally.Month.view { offset = 0 }
        , Cally.Month.view { offset = 1 }
        ]

@docs view

-}

import Cally.Context exposing (Context, Selection(..))
import Cally.Internal.Base as Base exposing (parts)
import Cally.Internal.Calendar as Calendar
import Cally.Locale as Locale
import Date exposing (Date)
import Html exposing (Html)
import Html.Attributes as Attr
import Html.Events
import Json.Decode as Decode
import Time exposing (Weekday)


{-| Render the month `offset` months after the start of the picker's page.

`{ offset = 0 }` is the first month on the page, `{ offset = 1 }` the second,
and so on. Rendering more months than `Config.months` is allowed; they simply
show later months and never hold the roving `tabindex`.

-}
view : { offset : Int } -> Context msg -> Html msg
view { offset } context =
    let
        yearMonth : Locale.YearMonth
        yearMonth =
            Calendar.addMonths offset context.page.start

        weeks : List (List Date)
        weeks =
            Calendar.viewOfMonth context.firstDayOfWeek yearMonth
    in
    Html.node "calendar-month"
        []
        [ Html.div
            [ Attr.id (Base.monthHeadingId context.id offset)
            , parts [ "heading" ]
            ]
            [ Html.text (context.locale.monthName Locale.MonthLong yearMonth.month) ]
        , Html.table
            [ Attr.attribute "aria-labelledby" (Base.monthHeadingId context.id offset)
            , parts [ "table" ]
            ]
            [ Html.node "colgroup" [] (columns context)
            , Html.node "thead" [] [ headerRow context ]
            , Html.node "tbody" [] (List.map (weekRow context offset yearMonth) weeks)
            ]
        ]



-- HEADER


columns : Context msg -> List (Html msg)
columns context =
    weekNumberColumn context
        ++ List.map
            (\i -> Html.node "col" [ parts [ "col-" ++ String.fromInt i ] ] [])
            (List.range 1 7)


weekNumberColumn : Context msg -> List (Html msg)
weekNumberColumn context =
    if context.showWeekNumbers then
        [ Html.node "col" [ parts [ "col-weeknumber" ] ] [] ]

    else
        []


headerRow : Context msg -> Html msg
headerRow context =
    Html.tr [ parts [ "tr", "head" ] ]
        (weekNumberHeader context
            ++ List.map (dayHeader context) (List.range 0 6)
        )


weekNumberHeader : Context msg -> List (Html msg)
weekNumberHeader context =
    if context.showWeekNumbers then
        [ Html.th [ parts [ "th", "weeknumber" ] ]
            [ Html.span [ Attr.class "vh" ] [ Html.text context.locale.weekLabel ]
            , Html.span [ Attr.attribute "aria-hidden" "true" ] [ Html.text "#" ]
            ]
        ]

    else
        []


dayHeader : Context msg -> Int -> Html msg
dayHeader context index =
    let
        number : Int
        number =
            modBy 7 (index + Calendar.weekdayIndex context.firstDayOfWeek)

        weekday : Weekday
        weekday =
            weekdayFromNumber number
    in
    Html.th
        [ parts [ "th", "day", "day-" ++ String.fromInt number ]
        , Attr.scope "col"
        ]
        [ Html.span [ Attr.class "vh" ]
            [ Html.text (context.locale.weekdayName Locale.WeekdayLong weekday) ]
        , Html.span [ Attr.attribute "aria-hidden" "true" ]
            [ Html.text (context.locale.weekdayName context.formatWeekday weekday) ]
        ]


weekdayFromNumber : Int -> Weekday
weekdayFromNumber number =
    Date.numberToWeekday
        (if number == 0 then
            7

         else
            number
        )



-- BODY


weekRow : Context msg -> Int -> Locale.YearMonth -> List Date -> Html msg
weekRow context offset yearMonth week =
    Html.tr [ parts [ "tr", "week" ] ]
        (weekNumberCell context week
            ++ List.map (dayCell context offset yearMonth) week
        )


weekNumberCell : Context msg -> List Date -> List (Html msg)
weekNumberCell context week =
    case ( context.showWeekNumbers, List.head week ) of
        ( True, Just first ) ->
            [ Html.th
                [ Attr.class "num"
                , parts [ "th", "weeknumber" ]
                , Attr.scope "row"
                ]
                [ Html.text (String.fromInt (Calendar.weekNumber first)) ]
            ]

        _ ->
            []


dayCell : Context msg -> Int -> Locale.YearMonth -> Date -> Html msg
dayCell context offset yearMonth date =
    Html.td [ parts [ "td" ] ]
        (if not context.showOutsideDays && not (isInMonth yearMonth date) then
            []

         else
            [ dayButton context offset yearMonth date ]
        )


isInMonth : Locale.YearMonth -> Date -> Bool
isInMonth yearMonth date =
    Calendar.toYearMonth date == yearMonth


dayButton : Context msg -> Int -> Locale.YearMonth -> Date -> Html msg
dayButton context offset yearMonth date =
    let
        inMonth : Bool
        inMonth =
            isInMonth yearMonth date

        isToday : Bool
        isToday =
            date == context.today

        isDisallowed : Bool
        isDisallowed =
            context.isDateDisallowed date

        isDisabled : Bool
        isDisabled =
            not (Calendar.inRange context.min context.max date)

        selection : { selected : Bool, parts : List String }
        selection =
            selectionOf context.selection date

        pressed : Bool
        pressed =
            inMonth && selection.selected
    in
    Html.button
        ([ Attr.class "num"
         , Attr.id (Base.dayId context.id offset date)
         , parts
            ([ "button"
             , "day"
             , "day-" ++ String.fromInt (Calendar.dayNumber date)
             , if inMonth then
                if selection.selected then
                    "selected"

                else
                    ""

               else
                "outside"
             , if isDisallowed then
                "disallowed"

               else
                ""
             , if isToday then
                "today"

               else
                ""
             ]
                ++ context.getDayParts date
                ++ selection.parts
            )
         , Attr.attribute "tabindex"
            (if inMonth && date == context.focusedDate then
                "0"

             else
                "-1"
            )
         , Attr.disabled isDisabled
         , Attr.attribute "aria-pressed"
            (if pressed then
                "true"

             else
                "false"
            )
         , Attr.attribute "aria-label" (context.locale.dayLabel date)
         , onKeyDown context
         , Html.Events.onClick
            (if isDisallowed then
                context.onFocusDay date

             else
                context.onSelectDay date
            )
         ]
            ++ (if isDisallowed then
                    [ Attr.attribute "aria-disabled" "true" ]

                else
                    []
               )
            ++ (if isToday then
                    [ Attr.attribute "aria-current" "date" ]

                else
                    []
               )
            ++ (if isDisallowed || isDisabled then
                    []

                else
                    [ Html.Events.on "mouseover" (Decode.succeed (context.onHoverDay date)) ]
               )
        )
        [ Html.text (String.fromInt (Date.day date)) ]


selectionOf : Selection -> Date -> { selected : Bool, parts : List String }
selectionOf selection date =
    case selection of
        SelectedDate value ->
            { selected = value == Just date, parts = [] }

        SelectedMulti values ->
            { selected = List.member date values, parts = [] }

        SelectedRange Nothing ->
            { selected = False, parts = [ "", "", "" ] }

        SelectedRange (Just ( start, end )) ->
            let
                isStart : Bool
                isStart =
                    date == start

                isEnd : Bool
                isEnd =
                    date == end

                selected : Bool
                selected =
                    Calendar.inRange (Just start) (Just end) date
            in
            { selected = selected
            , parts =
                [ if isStart then
                    "range-start"

                  else
                    ""
                , if isEnd then
                    "range-end"

                  else
                    ""
                , if selected && not isStart && not isEnd then
                    "range-inner"

                  else
                    ""
                ]
            }



-- KEYBOARD


onKeyDown : Context msg -> Html.Attribute msg
onKeyDown context =
    Html.Events.preventDefaultOn "keydown"
        (Decode.map2 Tuple.pair
            (Decode.field "key" Decode.string)
            (Decode.field "shiftKey" Decode.bool)
            |> Decode.andThen
                (\( key, shift ) ->
                    case keyTarget context key shift of
                        Just date ->
                            Decode.succeed
                                ( context.onFocusDay
                                    (Calendar.clamp context.min context.max date)
                                , True
                                )

                        Nothing ->
                            Decode.fail ("unhandled key: " ++ key)
                )
        )


keyTarget : Context msg -> String -> Bool -> Maybe Date
keyTarget context key shift =
    let
        focused : Date
        focused =
            context.focusedDate

        ltr : Bool
        ltr =
            context.locale.dir == Locale.Ltr

        days : Int -> Maybe Date
        days n =
            Just (Date.add Date.Days n focused)
    in
    case key of
        "ArrowRight" ->
            days
                (if ltr then
                    1

                 else
                    -1
                )

        "ArrowLeft" ->
            days
                (if ltr then
                    -1

                 else
                    1
                )

        "ArrowDown" ->
            days 7

        "ArrowUp" ->
            days -7

        "PageUp" ->
            Just
                (if shift then
                    Date.add Date.Years -1 focused

                 else
                    Date.add Date.Months -1 focused
                )

        "PageDown" ->
            Just
                (if shift then
                    Date.add Date.Years 1 focused

                 else
                    Date.add Date.Months 1 focused
                )

        "Home" ->
            Just (Calendar.startOfWeek context.firstDayOfWeek focused)

        "End" ->
            Just (Calendar.endOfWeek context.firstDayOfWeek focused)

        _ ->
            Nothing
