# ADR-0167: Site date and number formatting per language (OD-091)

- Status: Accepted — approved by the owner 2026-12-01 3:47 PM EST (all recommended defaults: D1 F1, D2 a, D3 a, D4 a).
  Built by lane E3M (wave E3, 2026-12-01); unverified until Codex builds and runs the selectors below.
- Requirement: SF-1506-002 (authored-site date/number formatting is outside OD-038; needs its own OD — LANE-V11).
- Related: ADR-0080/0081/0082/0087 (site languages, translations, per-language export), ADR-0072/0073 (collections,
  expressions), design `handoff/phaseE/E2.md` §2.

## Context
Collection templates and lists write text from expressions. `formatDate(date, style)` wrote US English only
(`M/D/YYYY`, `Mon D, YYYY`, `Month D, YYYY`, `D Month YYYY`), `format(number, decimals)` used a `.` decimal mark, and
item pages in `/fr/` trees showed English dates. Output must stay deterministic: the same project writes the same bytes on
every Mac and macOS version (export snapshot tests, byte-identical exports), so Foundation/ICU formatters at export time
are not acceptable (their data changes with the OS).

## Decision
1. **F1 — automatic, built-in, versioned table; no setting, no schema change.** New pure type `SiteValueFormats`
   (`SiteForge/SiteValueFormatting.swift`): month names and abbreviations, four date patterns (`short`, `medium`, `long`,
   `dayMonthYear`; tokens `d dd M MM MMM MMMM y`, quoted literals), decimal and grouping separators, primary/secondary
   grouping and minimum grouping digits. `tableVersion = 1`. Data transcribed from CLDR 44 (Gregorian format-wide and
   abbreviated month names, date formats, `latn` number symbols); SiteForge's short style always writes the full year.
2. **Seed languages (D4 a):** en, en-GB, en-AU, en-CA, fr, fr-CA, de, es, es-MX, it, pt, pt-BR, nl, sv, da, nb, fi, pl, cs,
   tr, ru, uk, el, ar, he, ja, ko, zh-Hans, zh-Hant, hi, id, vi (32 entries). Lookup: exact code, then language + script
   (or a region alias: zh-TW/HK/MO → zh-Hant, zh/zh-CN/SG → zh-Hans, no → nb, iw → he, in → id, en-US → en, pt-PT → pt),
   then the language alone; otherwise **English**, and Check Website shows an information finding
   `formatting-unsupported-language` for that language ("SiteForge has no built-in date and number formats for this
   language; English formats are used…"). Diagnostics carry the language address only.
3. **What is localized (D2 a):** `formatDate` short/medium/long/dayMonthYear (`iso` and `year` never change); the decimal mark
   of `format(number, decimals)` (no grouping, so English output is unchanged); and the **new** `formatNumber(number,
   decimals) → text` with grouping (en `1,234.50`, de `1.234,50`, fr `1 234,50` with U+202F, hi `12,34,567.00`, es groups
   from five digits). Plain numbers, `text(number)` and numbers bound directly into text stay machine form.
4. **Digits (D3 a):** Western digits 0–9 in every language; ASCII hyphen-minus for negative numbers.
5. **Plumbing:** `SiteExpressionContext.formats` (defaulted `.english`); `ContentCollection.expressionContext(for:in:formats:)`;
   `CollectionTemplates.outputPages(_:document:orderingCollections:formats:)` → item pages and list pages; the static
   build passes the default language's formats at the site root and each language's formats in its tree
   (`SiteLanguageOutputPass.formats`, computed from `language`). Sites without languages have one `en` pass → English →
   byte-identical output. List filters and ordering keep evaluating with English formats (they are language-independent so
   every language lists the same items, OD-080 part B).
6. **`SiteValueFormats.english` reproduces the previous strings exactly** (`M/d/y`, `MMM d, y` with three-letter
   abbreviations, `MMMM d, y`, `d MMMM y`, `.`).

## Consequences
- Output changes only for localized sites whose languages have a non-English table entry and that use `formatDate`
  short/medium/long/dayMonthYear or `format(…)` with decimals (or the new `formatNumber`). Schemas 27–29 are unreleased, so
  no released project changes; Codex re-baselines affected snapshot tests if any.
- Changing table data changes output for that language: bump `tableVersion` and record it here.
- Arabic and Hebrew month names with Western digits need a visual check in an RTL page (Mac).
- Not built here: Languages sheet sample line (`SiteValueFormats.sample(forLanguage:)`, `unsupportedNote`) and the
  "Formatted for <language>" preview note — UI lane (E3U) hook-ins; canvas template previews in the shown language.
- Rejected: F2 site switch, F3 per-language authored formats (later, additive), ICU at export (non-deterministic).

## Verification (Mac)
- `SiteForgeTests/BlankProjectTests/testSiteValueFormatsAreDeterministicPerLanguageAndEnglishKeepsThePreviousStrings`
- Existing `SiteForgeTests/BlankProjectTests/testExpressionLanguageTransformsTextNumbersDatesAndExplainsWhichRuleWon` (English unchanged).
- Codex: compare every table entry against the pinned CLDR release (month names, abbreviations, separators) — data, not logic.
