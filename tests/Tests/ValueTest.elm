module Tests.ValueTest exposing (suite)

{-| Ported from `utils/temporal.test.ts`: `PlainDate.from` and
`PlainDate.toString`, the string parse/format half, mapped onto
`Cally.Internal.Value.parseDate` and `formatDate`.

The date-math half of `temporal.test.ts` (`add()`, `toPlainYearMonth()`,
`equals()`, all of `PlainYearMonth`) is ported in `Tests.CalendarTest`
instead, against `Cally.Internal.Calendar` and `Date`.

Upstream's `PlainDate.from(Date)` overload has no Elm equivalent -- elm-cally
has no separate "plain date" and "JS Date" types, `Date.Date` already plays
both roles -- so that case is ported as a round trip through the same ISO
string `parseDate` accepts, rather than skipped.

-}

import Cally.Internal.Value as Value
import Date
import Expect
import Test exposing (Test, describe, test)
import Time


suite : Test
suite =
    describe "PlainDate"
        [ describe "PlainDate.from"
            [ test "can parse strings" <|
                \_ ->
                    Value.parseDate "2020-01-01"
                        |> Expect.equal (Just (Date.fromCalendarDate 2020 Time.Jan 1))
            , test "throws on invalid strings" <|
                \_ ->
                    Value.parseDate "invalid"
                        |> Expect.equal Nothing
            , test "can parse Date objects" <|
                \_ ->
                    let
                        jsDate : Date.Date
                        jsDate =
                            Date.fromCalendarDate 2020 Time.Jan 1
                    in
                    Value.parseDate (Date.toIsoString jsDate)
                        |> Expect.equal (Just jsDate)
            ]
        , describe "PlainDate.toString"
            [ test "uses ISO format" <|
                \_ ->
                    Value.formatDate (Date.fromCalendarDate 2020 Time.Jan 1)
                        |> Expect.equal "2020-01-01"
            ]
        ]
