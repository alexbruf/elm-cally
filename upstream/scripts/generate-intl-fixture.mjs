// Captures ICU output for the locales elm-cally ships (en-GB, en-US) so that
// Cally.Locale can be checked against real Intl output without a JS port.
//
//   node upstream/scripts/generate-intl-fixture.mjs
//
// Writes upstream/intl-fixture.json. Requires a node build with full ICU
// (node >= 13 ships it by default).
import { writeFileSync, mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const out = join(here, "..", "intl-fixture.json");

const LOCALES = ["en-GB", "en-US"];

const utc = (y, m, d) => new Date(Date.UTC(y, m - 1, d));
const fmt = (locale, options) =>
  new Intl.DateTimeFormat(locale, { timeZone: "UTC", ...options });

// 2024-01-01 is a Monday, so this walks Mon..Sun.
const WEEKDAYS = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
const weekdayDates = WEEKDAYS.map((_, i) => utc(2024, 1, 1 + i));

const MONTHS = [
  "Jan", "Feb", "Mar", "Apr", "May", "Jun",
  "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
];
const monthDates = MONTHS.map((_, i) => utc(2024, i + 1, 1));

const DAY_LABEL_DATES = [
  "2026-01-05", "2026-01-15", "2026-11-30", "2024-02-29", "2020-12-01",
];

// Every { year, month } combination Cally.Locale.HeadingFormat can express.
const YEAR_STYLES = [null, "numeric", "2-digit"];
const MONTH_STYLES = [null, "long", "short", "narrow", "numeric", "2-digit"];
const HEADING_FORMATS = {};
for (const year of YEAR_STYLES) {
  for (const month of MONTH_STYLES) {
    if (!year && !month) continue;
    const options = {};
    if (year) options.year = year;
    if (month) options.month = month;
    const key = [year && `year=${year}`, month && `month=${month}`]
      .filter(Boolean)
      .join(",");
    HEADING_FORMATS[key] = options;
  }
}

// [start, end] pairs: same month, same year different months, different years.
const RANGE_PAIRS = [
  ["2026-01-01", "2026-01-31"],
  ["2026-01-01", "2026-02-28"],
  ["2026-01-01", "2026-12-31"],
  ["2023-12-01", "2024-01-31"],
  ["2019-11-01", "2020-12-31"],
  ["2026-06-01", "2026-06-30"],
];

const parse = (iso) => {
  const [y, m, d] = iso.split("-").map(Number);
  return utc(y, m, d);
};

const fixture = { generatedBy: "upstream/scripts/generate-intl-fixture.mjs", locales: {} };

for (const locale of LOCALES) {
  const entry = {
    weekday: {},
    month: {},
    dayLabel: {},
    yearMonth: {},
    yearMonthRange: {},
  };

  for (const style of ["long", "short", "narrow"]) {
    const f = fmt(locale, { weekday: style });
    entry.weekday[style] = Object.fromEntries(
      WEEKDAYS.map((name, i) => [name, f.format(weekdayDates[i])])
    );
  }

  for (const style of ["long", "short", "narrow", "numeric", "2-digit"]) {
    const f = fmt(locale, { month: style });
    entry.month[style] = Object.fromEntries(
      MONTHS.map((name, i) => [name, f.format(monthDates[i])])
    );
  }

  const dayFormatter = fmt(locale, { month: "long", day: "numeric" });
  for (const iso of DAY_LABEL_DATES) {
    entry.dayLabel[iso] = dayFormatter.format(parse(iso));
  }

  for (const [key, options] of Object.entries(HEADING_FORMATS)) {
    const f = fmt(locale, options);
    entry.yearMonth[key] = Object.fromEntries(
      RANGE_PAIRS.map(([a]) => [a, f.format(parse(a))])
    );
    entry.yearMonthRange[key] = Object.fromEntries(
      RANGE_PAIRS.map(([a, b]) => [`${a}/${b}`, f.formatRange(parse(a), parse(b))])
    );
  }

  fixture.locales[locale] = entry;
}

mkdirSync(dirname(out), { recursive: true });
writeFileSync(out, JSON.stringify(fixture, null, 2) + "\n");
console.log(`wrote ${out}`);
