module Cally.Heading exposing (view, format)

{-| The picker heading as a child you can place yourself.

Cally has no `calendar-heading` element: its heading is a slot on the base,
filled with `Intl.formatRange` output. elm-cally exposes the same formatter as
a child so you can drop a heading next to the selects, or format the page
yourself.

    Cally.Date.view { config | heading = Just custom } value model
        [ Cally.Month.view { offset = 0 } ]

    custom context =
        Cally.Heading.view
            { year = Just Cally.Locale.YearNumeric
            , month = Just Cally.Locale.MonthLong
            }
            context

@docs view, format

-}

import Cally.Context exposing (Context, Page)
import Cally.Internal.Base exposing (parts)
import Cally.Locale exposing (HeadingFormat, Locale)
import Html exposing (Html)


{-| Render `<calendar-heading part="heading">` around the formatted page.
-}
view : HeadingFormat -> Context msg -> Html msg
view headingFormat context =
    Html.node "calendar-heading"
        [ parts [ "heading" ] ]
        [ Html.text (format headingFormat context.locale context.page) ]


{-| The heading text for a page: one year-month when the page is a single
month, otherwise the locale's range format.
-}
format : HeadingFormat -> Locale -> Page -> String
format headingFormat locale page =
    if page.start == page.end then
        locale.yearMonth headingFormat page.start

    else
        locale.yearMonthRange headingFormat page.start page.end
