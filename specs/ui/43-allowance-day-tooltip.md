## Objective

Explain the daily average and the cumulative target for the current 24-hour period without changing usage colours or the visible row.

## Context

- `Sources/App/BudgetPace.swift` — weekly and monthly rows already have the exact time left, window length, usage and elapsed marker (ui 19, ui 39).
- `Sources/App/UsageLineRow.swift` — the bar has no tooltip and the daily allowance tooltip repeats the footer.
- `Sources/App/PacedUsageLineText.swift` — builds the footer and VoiceOver text from the same pace snapshot.
- `Sources/App/Resources/Localizable.xcstrings` — holds the translated row text.
- `Tests/AppTests/BudgetPaceTests.swift` and `Tests/AppTests/MonthlyBudgetPaceTests.swift` — cover timing, allowances and colour thresholds.
- `Tests/AppTests/AllowanceDayTooltipTests.swift` — covers tooltip text, allowance day boundaries, and VoiceOver text.

## Acceptance Criteria

### AC1: Explain the current allowance day on hover

- **Given** a weekly row with 9% used and exactly 6 days 8 hours left
- **When** the user hovers over the bar or the allowance text
- **Then** both show the same tooltip, with this English content:

  ```text
  Day 1 of 7 · Ends in 8h
  Used: 9%
  Even pace now: 9.5%
  Target by day’s end: 14.3%
  Remaining to target: 5.3%

  14.4%/day is the average you can use until reset.
  ```

- **And** the last line uses the same rate as the footer, calculated before rounding the countdown. With 6 days 8 hours 30 minutes left, both show 14.3%/day.

### AC2: Count from the window start, not midnight

- **Given** a window starting Monday at 8 PM with no clock change
- **When** the user checks on Tuesday at 9 AM
- **Then** the tooltip shows day 1 with 11 hours left in that day.
- **When** exactly 24 hours have elapsed
- **Then** day 2 starts with 24 hours left, a 28.6% cumulative weekly target and 19.6% remaining to target at 9% used.
- **And** the day advances on the existing minute refresh, never from the rounded countdown or the local calendar date.

### AC3: Distinguish targets from limits

- **Given** an active paced window with `D` whole 24-hour periods since the start
- **When** the tooltip is calculated
- **Then** the day number is `D + 1`. The target is 100 times the fraction of the window that will elapse by that day’s end. Even pace now is the existing elapsed marker as a percentage.
- **And** the gap is the target minus actual cumulative usage, calculated before rounding. Unused budget carries forward.
- **And** 20% used on day 1 of 7 reads “Over target by 5.7%”, not a negative allowance. A gap that rounds to zero reads “At target”.
- **And** targets and gaps use one decimal place and round ties to even. Gaps of positive and negative 0.25 points show a magnitude of 0.2%. Actual usage keeps the row’s precision.

### AC4: Respect monthly windows and the final day

- **Given** an eligible monthly row
- **When** the tooltip appears
- **Then** it counts 24-hour days from the start of the window, not from the weekly bar dividers. Day 2 of a 31-day window has a 6.5% target.
- **And** a 30.5-day window starts at day 1 of 31 with a 3.3% target and 24 hours left in day 1. Day 31 lasts 12 hours and has a 100% target.
- **Given** less than 24 hours remain in either window
- **When** the tooltip appears
- **Then** the tooltip shows the budget available until reset instead of a daily rate. This switch does not advance the day.
- **And** the tooltip still shows the gap if the current day ends before reset. On the last day, the target is 100% and the tooltip omits the duplicate gap.

### AC5: Preserve existing behaviour and accessibility

- **Given** the same usage and time before and after this change
- **When** a row renders
- **Then** the visible layout, footer, marker, dividers, forecasts, warning thresholds and expanded and compact colours are unchanged. Hourly and other unpaced rows are unchanged.
- **And** the tooltip follows the selected display language and number and duration formats in all supported languages.
- **And** VoiceOver exposes the new day and target information without requiring hover or repeating the existing usage, allowance or forecast.
- **And** during the final minute, VoiceOver announces the localized “Less than a minute left” once instead of “0 minutes left”.

## Plan

1. [x] Test the screenshot, midnight, the exact 24-hour boundary, gaps on both sides of the target, monthly lengths and the final day.
2. [x] Derive day details from the existing `BudgetPace` snapshot, independently of tier calculation. Use exact elapsed seconds and 86,400-second days.
3. [x] Compose localized help and accessibility text in `PacedUsageLineText`. Attach native help to both the bar and the allowance label.
4. [x] Run the project validation gate.
5. [ ] Check hover, VoiceOver and a longer translation in the macOS popover.

The initial validation gate passed outside Delta’s restricted terminal sandbox. All 1,369 Swift tests passed unchanged. The sandbox prevented `FSEventStreamStart` from starting the Codex watcher and blocked `zsh` from lowering background job priority with `nice(5)`, producing unexpected stderr in the Claude Code tests.

### Review corrections

1. [x] Count partial monthly days from the window start. The previous formula could report day 0 and set the wrong target.
2. [x] Round gaps with the standard percentage formatter. The previous formula rounded ties away from zero.
3. [x] Use the localized sub-minute countdown once in VoiceOver. The previous reset countdown could say “0 minutes left”.
4. [x] Pass the validation gate for these corrections.

The 6 new regression tests failed before the corrections. All 17 tooltip tests passed after the corrections. German and Russian now use a countdown that applies to both the allowance day and the reset. The other 8 translations already apply to both.

Outside the restricted terminal sandbox, the CI test sequence and plain `swift test` each passed all 1,375 tests, including the 17 tooltip tests. Pinned SwiftFormat, SwiftLint, debug and release builds, and all 4 Python scripts passed. SwiftLint reported 3 warnings in unchanged files.

A minute-by-minute check of day numbers, countdowns and targets found no mismatches for 7, 28, 29, 30, 30.5 or 31 days. Manual checks of hover, VoiceOver speech, and the German tooltip in the macOS popover are still open.

## Risks

- Being over the daily target can still be green. Describe it as an even-spending target, never a limit or warning.
- The bar is only six points tall. The allowance label provides a larger hover target without changing the layout.
- Near a boundary, show less than a minute rather than an empty duration. A shift in local clock time must not shorten or extend a 24-hour period.
