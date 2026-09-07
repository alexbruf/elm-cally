module Cally.Internal.Value exposing
    ( formatDate
    , formatMulti
    , formatRange
    , parseDate
    , parseMulti
    , parseRange
    )

{-| The string forms of a picker's `value`, ported from `utils/hooks.ts`
(`useDateProp`, `useDateRangeProp`, `useDateMultiProp`) and
`PlainDate.from` / `PlainDate.toString` in `utils/temporal.ts`.

Parsing is lenient in exactly the way Cally is: a value that does not parse
becomes `Nothing` (or is dropped, for the multi form) instead of failing.

-}

import Date exposing (Date)


{-| `YYYY-MM-DD`, Cally's `PlainDate.toString`.
-}
formatDate : Date -> String
formatDate =
    Date.toIsoString


{-| Cally's `ISO_DATE` regex, `^(\d{4})-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[0-1])$`.
-}
parseDate : String -> Maybe Date
parseDate value =
    case String.split "-" value of
        [ year, month, day ] ->
            Maybe.map3
                (\y m d -> Date.fromCalendarDate y (Date.numberToMonth m) d)
                (digits 4 year)
                (digits 2 month |> boundedBy 1 12)
                (digits 2 day |> boundedBy 1 31)

        _ ->
            Nothing


digits : Int -> String -> Maybe Int
digits length text =
    if String.length text == length && String.all Char.isDigit text then
        String.toInt text

    else
        Nothing


boundedBy : Int -> Int -> Maybe Int -> Maybe Int
boundedBy low high =
    Maybe.andThen
        (\value ->
            if value >= low && value <= high then
                Just value

            else
                Nothing
        )


{-| `start/end`. Both halves must parse or the whole value is `Nothing`.
-}
parseRange : String -> Maybe ( Date, Date )
parseRange value =
    case String.split "/" value of
        [ start, end ] ->
            Maybe.map2 Tuple.pair (parseDate start) (parseDate end)

        _ ->
            Nothing


{-| `start/end`.
-}
formatRange : ( Date, Date ) -> String
formatRange ( start, end ) =
    formatDate start ++ "/" ++ formatDate end


{-| Whitespace-separated dates. Anything that does not parse is dropped.
-}
parseMulti : String -> List Date
parseMulti value =
    value
        |> String.words
        |> List.filterMap parseDate


{-| Space-separated dates.
-}
formatMulti : List Date -> String
formatMulti =
    List.map formatDate >> String.join " "
