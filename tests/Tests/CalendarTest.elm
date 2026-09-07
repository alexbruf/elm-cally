module Tests.CalendarTest exposing (suite)

{-| Ported from `utils/temporal.test.ts`: the date-math cases of `PlainDate`
and all of `PlainYearMonth`.

`PlainDate.add({...})` maps onto `Date.add` (`justinmimbs/date`), which
already clamps the day to the end of the target month exactly like upstream's
hand-rolled clamp (31 Mar + 1 month = 30 Apr, 29 Feb + 1 year = 28 Feb).
`PlainDate.toPlainYearMonth()` maps onto `Cally.Internal.Calendar.toYearMonth`,
and `PlainDate.equals()` onto `Date.compare (== EQ)`.

`PlainYearMonth.add({...})` maps onto `Cally.Internal.Calendar.addMonths`
(`{ years = n }` becomes `addMonths (12 * n)`, since the port only tracks a
single "months" duration), `PlainYearMonth.toPlainDate()` onto
`Cally.Internal.Calendar.toDate`, and `PlainYearMonth.equals()` onto plain
record equality (`YearMonth` is `{ year : Int, month : Time.Month }`).

`PlainDate.from` and `PlainDate.toString` -- the string parse/format half of
`temporal.test.ts` -- are ported in `Tests.ValueTest` instead, against
`Cally.Internal.Value`.

-}

import Cally.Internal.Calendar as Calendar
import Date
import Expect
import Test exposing (Test, describe, test)
import Time


suite : Test
suite =
    Test.concat
        [ describe "PlainDate"
            [ describe "add()"
                [ test "adds days" <|
                    \_ ->
                        Date.add Date.Days 1 (Date.fromCalendarDate 2020 Time.Jan 1)
                            |> Expect.equal (Date.fromCalendarDate 2020 Time.Jan 2)
                , test "adds months" <|
                    \_ ->
                        Date.add Date.Months 1 (Date.fromCalendarDate 2020 Time.Jan 1)
                            |> Expect.equal (Date.fromCalendarDate 2020 Time.Feb 1)
                , test "adds years" <|
                    \_ ->
                        Date.add Date.Years 1 (Date.fromCalendarDate 2020 Time.Jan 1)
                            |> Expect.equal (Date.fromCalendarDate 2021 Time.Jan 1)
                , test "constrains month" <|
                    \_ ->
                        Date.add Date.Months 1 (Date.fromCalendarDate 2020 Time.Jan 31)
                            |> Expect.equal (Date.fromCalendarDate 2020 Time.Feb 29)
                , test "constrains month negative" <|
                    \_ ->
                        Date.add Date.Months -1 (Date.fromCalendarDate 2020 Time.Mar 31)
                            |> Expect.equal (Date.fromCalendarDate 2020 Time.Feb 29)
                , test "constrains month when adding years" <|
                    \_ ->
                        Date.add Date.Years 1 (Date.fromCalendarDate 2020 Time.Feb 29)
                            |> Expect.equal (Date.fromCalendarDate 2021 Time.Feb 28)
                ]
            , describe "toPlainYearMonth()"
                [ test "returns a PlainYearMonth" <|
                    \_ ->
                        Calendar.toYearMonth (Date.fromCalendarDate 2020 Time.Jan 1)
                            |> Expect.equal { year = 2020, month = Time.Jan }
                ]
            , describe "equals()"
                [ test "returns true when dates are equal" <|
                    \_ ->
                        Date.compare
                            (Date.fromCalendarDate 2020 Time.Jan 1)
                            (Date.fromCalendarDate 2020 Time.Jan 1)
                            |> Expect.equal EQ
                , test "returns false when dates are not equal" <|
                    \_ ->
                        Date.compare
                            (Date.fromCalendarDate 2020 Time.Jan 1)
                            (Date.fromCalendarDate 2020 Time.Jan 2)
                            |> Expect.notEqual EQ
                ]
            ]
        , describe "PlainYearMonth"
            [ describe "add()"
                [ test "adds months" <|
                    \_ ->
                        Calendar.addMonths 1 { year = 2020, month = Time.Jan }
                            |> Expect.equal { year = 2020, month = Time.Feb }
                , test "adds years" <|
                    \_ ->
                        Calendar.addMonths 12 { year = 2020, month = Time.Jan }
                            |> Expect.equal { year = 2021, month = Time.Jan }
                ]
            , describe "toPlainDate()"
                [ test "returns a PlainDate" <|
                    \_ ->
                        Calendar.toDate { year = 2020, month = Time.Jan }
                            |> Expect.equal (Date.fromCalendarDate 2020 Time.Jan 1)
                ]
            , describe "equals()"
                [ test "returns true when dates are equal" <|
                    \_ ->
                        let
                            yearMonth : { year : Int, month : Time.Month }
                            yearMonth =
                                { year = 2020, month = Time.Jan }

                            yearMonth2 : { year : Int, month : Time.Month }
                            yearMonth2 =
                                Calendar.toYearMonth (Calendar.toDate yearMonth)
                        in
                        (yearMonth == yearMonth2)
                            |> Expect.equal True
                , test "returns false when dates are not equal" <|
                    \_ ->
                        ({ year = 2020, month = Time.Jan } == { year = 2020, month = Time.Feb })
                            |> Expect.equal False
                ]
            ]
        ]
