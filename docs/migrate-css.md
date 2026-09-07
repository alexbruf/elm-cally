# Migrating `::part()` CSS to `elm-cally`

Cally (the JS web-component version) renders into shadow DOM, so consumer
stylesheets style it through the CSS Shadow Parts API:

```css
calendar-date::part(day selected) {
  background: hotpink;
}
```

`elm-cally` renders the exact same markup and the exact same `part`
attribute values, but as plain light DOM (no shadow root, since Elm can't
create one). `::part()` doesn't work on light DOM, but the attribute
selector `[part~="x"]` matches space-separated tokens exactly the way
`::part()` does, so the rewrite is mechanical:

```css
calendar-date [part~="day"][part~="selected"] {
  background: hotpink;
}
```

## The rule

For a selector `<element>::part(<tokens>)`:

1. Drop `::part(...)`.
2. Add one `[part~="<token>"]` per space-separated token, as a chained
   attribute selector (not a descendant selector) directly after
   `<element>`.
3. Everything else in the rule (properties, combinators, pseudo-classes
   elsewhere in the selector, media queries, etc.) is unchanged.

`[part~=]` is an exact-token match on the whitespace-separated `part` list,
identical to what `::part()` does -- `[part~="day"]` matches
`part="button day day-3 today"` the same way `::part(day)` would. Nothing
else in the stylesheet needs to change.

## Regex

A `sed`/`perl` one-liner that performs the rewrite (run over `.css` files
that reference Cally's parts):

```sh
perl -pi -e 's/::part\(([^)]+)\)/join("", map { qq{[part~="$_"]} } split \/\s+\/, $1)/ge' path/to/file.css
```

Or with GNU `sed` (single-token `::part(x)` only -- for multi-token parts
like `::part(day selected)` prefer the `perl` version above):

```sh
sed -E 's/::part\(([a-zA-Z0-9_-]+)\)/[part~="\1"]/g' path/to/file.css
```

## Before / after

Before (targets Cally's web component):

```css
calendar-date::part(container) {
  border: 1px solid #ccc;
  border-radius: 0.5rem;
}

calendar-date::part(day selected) {
  background: hotpink;
  color: white;
}

calendar-date::part(button previous disabled),
calendar-date::part(button next disabled) {
  opacity: 0.3;
}
```

After (targets `elm-cally`'s light-DOM markup):

```css
calendar-date [part~="container"] {
  border: 1px solid #ccc;
  border-radius: 0.5rem;
}

calendar-date [part~="day"][part~="selected"] {
  background: hotpink;
  color: white;
}

calendar-date [part~="button"][part~="previous"][part~="disabled"],
calendar-date [part~="button"][part~="next"][part~="disabled"] {
  opacity: 0.3;
}
```

## Note

`elm-cally` ships `cally.css` at the package root, itself produced by this
same rewrite applied to Cally's own `:host`/`::part()` stylesheet -- see
that file for a complete worked example. Include it (or your own rewritten
stylesheet) alongside your Elm app's CSS; `elm-cally` emits no styles of
its own.
