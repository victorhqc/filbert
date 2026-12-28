## Objective

Replace the long hover tooltip with a native macOS popover that shows how much of the full allowance remains to this day’s target and what daily average is sustainable until reset.

## Context

- `Sources/App/UsageLineRow.swift` — the weekly and monthly bar and allowance label both show the long tooltip (ui 43 AC1). The row currently hides its children from VoiceOver.
- `Sources/App/SettingsFormComponents.swift` — `SettingsInfoButton` pairs a borderless `info.circle` with a SwiftUI popover.
- `Sources/App/AppMain.swift` — the menu-bar panel is a 280-point-wide `MenuBarExtra` window.
- `Sources/App/BudgetPace.swift` — `allowanceDay`, `allowance` and `elapsedFraction` already supply the figures. Keep the calculations, tiers and colours from (ui 19, ui 39, ui 43).
- `Sources/App/PacedUsageLineText.swift` and `Sources/App/Resources/Localizable.xcstrings` — replace the multiline help string with localized values for the popover and VoiceOver.
- `Tests/AppTests/AllowanceDetailsPresentationTests.swift` — retain the timing, rounding and accessibility cases from (ui 43) and verify the structured popover content.

## Design reference

### Usage row

```text
Weekly ⓘ                           11% used
[████│──┆──────┆──────┆──────┆──────┆──────]
6d 6h left              About 14.2%/day available
```

### Popover opened from ⓘ

```text
╭──────────────────────────────────────╮
│                                      │
│  Day 1 of 7           Ends in 6h 32m │
│                                      │
│  3.3%                                │
│  More to reach this day’s target     │
│                                      │
│  Used so far                    11%  │
│  █████████████████████░░░░░░         │
│                                      │
│  Even pace now                10.4%  │
│  ████████████████████░░░░░░░         │
│                                      │
│  Day-end target               14.3%  │
│  ███████████████████████████         │
│                                      │
│  Days are counted in 24-hour blocks  │
│  from the start of your allowance    │
│  period.                             │
│                                      │
│  ──────────────────────────────────  │
│                                      │
│  About 14.2% per day                 │
│  89% left to spread over 6d 6h       │
│                                      │
╰──────────────────────────────────────╯
```

Use the sketches for layout and reading order, not literal characters or fixed widths. Make **3.3%** the largest figure. Use native macOS typography, materials and rounded bars. The main row keeps its full 0–100% scale; the three comparison bars share the scale in AC3.

## Acceptance Criteria

### AC1: Open details on demand

- **Given** a weekly or monthly row with budget pacing
- **When** the row appears
- **Then** a secondary `info.circle` button sits immediately after the row title. The percentage, bar, forecast, footer, colours and panel width stay unchanged.
- **And** hovering over the bar or allowance no longer opens the breakdown. The icon has only a short hint, such as “Show allowance details”.
- **When** the user clicks the icon or activates it with the keyboard
- **Then** a native SwiftUI popover opens anchored to that button, without collapsing the provider or closing the menu-bar panel. Escape dismisses the details first. Clicking back in the panel dismisses them.
- **And** hourly and other unpaced rows have no new controls.

### AC2: Lead with the gap, not the average

- **Given** the reported weekly example with 11% used and 6 days, 6 hours and 32 minutes until reset
- **When** the popover opens
- **Then** the header reads “Day 1 of 7 · Ends in 6h 32m”. The largest figure is “3.3%” with the caption “More to reach this day’s target”.
- **And** a short explanation makes the boundary explicit: “Days are counted in 24-hour blocks from the start of your allowance period.”
- **And** below the comparison, a divider separates the longer-term average: “About 14.2% per day” and “89% left to spread over 6d 6h”. The rate uses the exact remaining time, not the rounded duration.
- **And** the target is guidance, not a hard cap, a new warning or a provider-imposed daily reset.

### AC3: Compare like quantities

- **Given** the same example
- **When** the user reads the compact chart
- **Then** three aligned horizontal bars compare “Used so far” (11%), “Even pace now” (10.4%) and “Day-end target” (14.3%). Each has a label and a numeric value outside the bar.
- **And** all start at zero and use one scale ending at the largest of the three values. The chart compares cumulative shares of the full budget, not daily rates or usage history.
- **And** usage keeps the row’s colour. Reference bars use neutral styling. Exceeding the target does not clip usage or introduce a warning colour.

### AC4: Cover boundary states

- **Given** a paced window
- **When** the gap rounds to zero or usage exceeds the target
- **Then** the headline reads “At target” or “X% over this day’s target”, never a negative allowance or signed zero.
- **When** the footer switches to the until-reset allowance
- **Then** the popover stops showing a daily average. If the day ends at reset, lead with the remaining budget once, not a second identical gap. If a partial last day still follows, keep the distinct day-end gap and reset budget (ui 43 AC4).
- **When** the day changes or new usage arrives while the popover is open
- **Then** the popover and row reflect the same updated pace on the existing refresh cadence. There is no new timer or fetch. Expiry, switching providers or removing the row must not leave stale details open.

### AC5: Keep the details accessible

- **Given** a supported language and light or dark appearance
- **When** the user opens the popover
- **Then** labels wrap without clipping, numeric precision follows the row and (ui 43), and the popover uses native typography, spacing and materials.
- **And** VoiceOver can reach the row summary and its named info button separately. Opening the popover exposes the headline, day timing, comparison values and reset explanation in reading order. Decorative bars are silent. Closing returns focus to the button.

## Plan

1. [x] Move the existing tooltip assertions to structured presentation tests. Cover the example, over/at target, zero remaining, rollover, partial days, accessibility and localized text.
2. [x] Present the existing pace snapshot as a headline, three comparison values and a reset summary. Retire the multiline tooltip, not the underlying timing or rounding rules.
3. [x] Add the native button and popover to the paced row. Keep the button reachable outside the row’s ignored accessibility children. Localize new strings in all supported languages.
4. [x] Use the row’s usage precision for the remaining budget in the popover, including spoken text. Keep the footer and daily rate formats.
5. [x] Run the validation gate.
6. [ ] In the menu-bar panel, check click, keyboard, Escape, focus, VoiceOver, live updates, edge-of-screen placement, both appearances and a longer translation.

## Validation

- The test-first build failed because the row did not yet supply structured details.
- Three precision tests reported `0%` before the correction and `0.40%` after it. They cover the daily explanation, including spoken text, the last-day headline and the reset summary before a partial last day. The 11% example still shows `89%` left.
- Pinned SwiftFormat and SwiftLint passed. SwiftLint reported 3 warnings in unchanged files.
- Outside Delta’s restricted terminal sandbox, debug and release builds passed. The CI test sequence and plain `swift test` each passed all 1,379 tests, including 21 presentation tests and the 6 provider tests blocked under Restricted permissions.
- All 77 Python tests passed across automatic updates, release highlights, Homebrew cask and local signing.
- Manual verification in the macOS menu-bar panel remains open.

## Risks

- A nested popover can take focus from the menu-bar window. Verify dismissal in the actual panel, not only in a SwiftUI preview.
- A scaled comparison can look like a full quota bar. Keep the numeric labels visible and separate it from the main 0–100% bar.
