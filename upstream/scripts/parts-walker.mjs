// The DOM walker shared by upstream/scripts/capture-parts.mjs (real Cally,
// shadow DOM) and upstream/scripts/capture-elm-parts.mjs (elm-cally, light
// DOM only). Both scripts pass `walkPicker` straight to Playwright's
// `page.evaluate`, so it must be entirely self-contained: no references to
// anything outside its own body, because Playwright serialises the function
// source and re-evaluates it inside the browser page.
//
// `walkPicker({ pickerId, mode })` walks the picker whose root element has
// `id === pickerId` in document order and returns `{ parts, texts }`, the
// same shape `capture-parts.mjs` has always written to
// `upstream/parts-fixture.json`:
//
//   parts: [ { tag, part, key }, ... ]
//   texts: { visibleHeading, liveHeading, months: [ { heading, headers, days } ] }
//
// `mode` is `"cally"` (real Cally, shadow DOM + <slot>, day keys derived from
// `data-view-year`/`data-view-month` stamped on each `<calendar-month>` plus
// grid-position phase tracking) or `"elm"` (elm-cally's light DOM: no shadow
// roots, no `<slot>` elements -- both of those branches below are simply
// never taken -- and day keys read straight off the day button's stable
// `id`, which elm-cally always sets to `<pickerId>-m<offset>-<yyyy-mm-dd>`).
export function walkPicker({ pickerId, mode }) {
  function collapseWhitespace(s) {
    return s
      .trim()
      .split(/\s+/)
      .filter(Boolean)
      .join(" ");
  }

  function childIndex(el) {
    return Array.prototype.indexOf.call(el.parentElement.children, el);
  }

  const parts = [];
  const monthsText = [];
  let pickerTexts = { visibleHeading: null, liveHeading: null };
  let sawPickerTexts = false;

  function capturePickerTexts(el) {
    if (sawPickerTexts) return;

    const root = mode === "cally" ? el.shadowRoot : el;
    if (!root) return;

    const liveHeadingId = mode === "cally" ? "h" : pickerId + "-h";
    const liveHeadingEl = root.querySelector("#" + liveHeadingId);
    // Scoped to `[aria-hidden]` (both real Cally's and elm-cally's default
    // heading carry it) so this doesn't also match a *custom* heading's own
    // markup, such as a wrapper `<div>` around `Cally.SelectYear` /
    // `Cally.SelectMonth` (no shadow DOM means there is no "unrendered
    // fallback content" a plain query could otherwise land on by accident).
    const visibleHeadingEl = root.querySelector('[part="heading"] div[aria-hidden]');

    if (liveHeadingEl || visibleHeadingEl) {
      pickerTexts = {
        visibleHeading: visibleHeadingEl ? visibleHeadingEl.textContent : null,
        liveHeading: liveHeadingEl ? liveHeadingEl.textContent : null,
      };
      sawPickerTexts = true;
    }
  }

  // Walks one <calendar-month>'s own root (its shadow root for real Cally,
  // itself for elm-cally, which never creates one) and derives each day
  // button's ISO date key.
  function walkMonth(monthEl) {
    const root = mode === "cally" ? monthEl.shadowRoot : monthEl;
    const viewYear = Number(monthEl.dataset.viewYear);
    const viewMonth = Number(monthEl.dataset.viewMonth); // 1-based, cally mode only

    const headingEl = root.querySelector('[part="heading"]');
    const monthText = { heading: headingEl ? headingEl.textContent : null, headers: [], days: [] };

    let phase = "before"; // before -> current -> after, cally mode's grid-position tracker

    function visit(node) {
      if (node.nodeType === 1) {
        const rawPart = node.getAttribute("part");
        if (rawPart !== null) {
          const part = collapseWhitespace(rawPart);
          const tokens = part.split(" ").filter(Boolean);
          const tag = node.tagName.toLowerCase();
          let key = "";

          if (tag === "col") {
            key = String(childIndex(node));
          } else if (tag === "th" && tokens.includes("day")) {
            key = String(childIndex(node));
            const long = node.querySelector(".vh");
            const short = node.querySelector("[aria-hidden='true']");
            monthText.headers.push({
              key,
              visible: short ? short.textContent : null,
              hidden: long ? long.textContent : null,
            });
          } else if (tag === "button" && tokens.includes("day")) {
            if (mode === "elm") {
              const m = (node.id || "").match(/(\d{4}-\d{2}-\d{2})$/);
              key = m ? m[1] : "";
            } else {
              const outside = tokens.includes("outside");
              if (!outside) {
                phase = "current";
              } else if (phase === "current") {
                phase = "after";
              }

              let y = viewYear;
              let m = viewMonth;
              if (phase === "before") {
                m -= 1;
                if (m === 0) {
                  m = 12;
                  y -= 1;
                }
              } else if (phase === "after") {
                m += 1;
                if (m === 13) {
                  m = 1;
                  y += 1;
                }
              }

              const dayNum = parseInt(node.textContent, 10);
              key = `${y}-${String(m).padStart(2, "0")}-${String(dayNum).padStart(2, "0")}`;
            }

            monthText.days.push({ key, ariaLabel: node.getAttribute("aria-label") });
          }

          parts.push({ tag, part, key });
        }
      }
      for (const child of node.childNodes) visit(child);
    }

    visit(root);
    monthsText.push(monthText);
  }

  // Generic document-order walk for everything outside a calendar-month:
  // descends into <slot> assigned elements (or fallback content, cally mode
  // only -- elm-cally never renders a <slot> at all, so this branch is a
  // no-op there) and into nested shadow roots (elm-cally never has one, so
  // that branch is a no-op too; the walk falls through to plain children).
  function walkElement(el) {
    const tag = el.tagName.toLowerCase();

    if (tag === "calendar-month") {
      const rawPart = el.getAttribute("part");
      if (rawPart !== null) {
        parts.push({ tag, part: collapseWhitespace(rawPart), key: "" });
      }
      walkMonth(el);
      return;
    }

    const rawPart = el.getAttribute("part");
    if (rawPart !== null) {
      parts.push({ tag, part: collapseWhitespace(rawPart), key: "" });
    }

    if (tag === "slot") {
      const assigned = el.assignedElements({ flatten: false });
      if (assigned.length > 0) {
        for (const child of assigned) walkElement(child);
      } else {
        for (const child of el.children) walkElement(child);
      }
      return;
    }

    if (el.shadowRoot) {
      capturePickerTexts(el);
      for (const child of el.shadowRoot.children) walkElement(child);
      return;
    }

    if (el.id === pickerId) {
      capturePickerTexts(el);
    }

    for (const child of el.children) walkElement(child);
  }

  const picker = document.getElementById(pickerId);
  walkElement(picker);

  return {
    parts,
    texts: { ...pickerTexts, months: monthsText },
  };
}
