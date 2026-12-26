## Objective

Show Google Antigravity quota usage and reset times by model group for the account signed in to Antigravity CLI.

## Context

- `Sources/Providers/Antigravity/` — new `AntigravityProvider` module, CLI runner, quota mapping, localized strings and monochrome glyph.
- `Sources/Core/ProviderProtocol.swift` — existing key-free setup, usage lines and activity metrics suffice (core 01, core 03). Follow the Codex CLI discovery pattern (providers 05), not Gemini CLI's OAuth flow (providers 12).
- `Package.swift` and `Sources/App/AppMain.swift` — link the module, register it once and add `Tests/AntigravityProviderTests/`. No changes to Core, views or other providers.
- `README.md` and `SETUP.md` — document CLI installation, Google sign-in, tracked limits and troubleshooting.
- Google documents [`agy usage --json`](https://antigravity.google/docs/cli/commands/usage/) for noninteractive quota checks. The CLI owns authentication. An IDE-only installation or Gemini API key is not sufficient for this integration.
- Google added `agy usage` in [1.5.22](https://github.com/google-antigravity/antigravity-cli/releases/tag/1.5.22). Recommend [1.5.28](https://github.com/google-antigravity/antigravity-cli/releases/tag/1.5.28) or newer: earlier versions could report missing counts as `remaining_amount: 0`.

### CLI payload evidence

These are public examples, not local captures. Use the recorded responses for the baseline and the synthetic cases for boundary tests.

| Source | What to test |
| --- | --- |
| Agetor [live 1.5.22 JSON](https://github.com/alamops/agetor/blob/2d7a54f3ddeb85638f1b0afa1d80bb54d00c5bbb/docs/plans/antigravity-acp-compliance-spike/results/usage-sample.json) and [signed-out run](https://github.com/alamops/agetor/blob/2d7a54f3ddeb85638f1b0afa1d80bb54d00c5bbb/docs/plans/antigravity-acp-compliance-spike/results/VERDICTS.md#L195-L209) | Four buckets, two independent groups, zero model turns. Signed out: exit 1, empty stdout, stderr starts with `Error: Please sign in to view account usage.` |
| T3 Code [recorded 1.5.22 response](https://github.com/pingdotgg/t3code/blob/62836059ace37c2964a06044f679573209f8cdc2/apps/server/src/provider/antigravityUsageLimits.test.ts#L12-L55) and [simulated failures](https://github.com/pingdotgg/t3code/blob/62836059ace37c2964a06044f679573209f8cdc2/apps/server/src/provider/antigravityUsageLimits.test.ts#L314-L371) | Explicit zero fraction, different window counts across groups, managed accounts with empty buckets, unsupported command and network failure. |
| Tori [1.5.24 sample and tests](https://github.com/Anurag-Raut/tori/blob/6611b1831f97224593898b195cbd765ad164fc9b/internal/provider/antigravity_agyusage_test.go#L17-L64) | Optional bucket names, an update notice before JSON, disabled five-hour limit alongside an exhausted weekly limit. |
| CodexBar [Swift test fixtures](https://github.com/steipete/CodexBar/blob/4fe80b9893462a85ea3a472f76afdcba2d913a27/Tests/CodexBarTests/AntigravityCLIUsageReportTests.swift#L127-L192) | A separate model-specific weekly group, absent reset date, disabled or missing fraction, wrong command and unsuccessful status. |
| Open Habitat [synthetic count](https://github.com/Open-Habitat/open-habitat/blob/675f45a90138bfeeb4236be4837835148fea554d/internal/daemon/testdata/subscription-usage/agy.json) and Lumio [synthetic zero](https://github.com/wicsp/Lumio/blob/85a70b340fdefa136c770f313feff33748466a5b/fixtures/ai-usage/antigravity.json) | `remaining_amount: 42` without a bucket ID and `remaining_amount: 0` with an ID. Neither is a fraction. |

Reduced T3 Code recording, omitting display strings and unrelated fields:

```json
{
  "status": "SUCCESS",
  "command": {
    "name": "usage",
    "data": {
      "groups": [
        {
          "name": "Gemini Models",
          "buckets": [
            {"id": "gemini-weekly", "window": "weekly", "remaining_fraction": 0.4327886402606964, "reset_time": "2026-12-08T06:54:52Z"},
            {"id": "gemini-5h", "window": "5h", "remaining_fraction": 0, "reset_time": "2026-12-02T20:37:12Z"}
          ]
        },
        {
          "name": "Claude and GPT models",
          "buckets": [
            {"id": "3p-5h", "window": "5h", "remaining_fraction": 1, "reset_time": "1970-01-01T00:00:00Z"}
          ]
        }
      ]
    }
  }
}
```

Expected: Gemini weekly is about 56.72% used. Gemini five-hour is 100% used and drives the headline. Claude and GPT five-hour is 0% used with no countdown. There is no third-party weekly row.

## Acceptance Criteria

### AC1: [x] Set up Antigravity independently

- **Given** Filbert lists its providers
- **When** the user selects Google Antigravity (`antigravity`)
- **Then** it uses `.apiKeyFree`, offers CLI setup help and requires neither a Filbert key nor a helper.
- **And** setup checks for an executable `agy` in `~/.local/bin`, standard Homebrew locations and absolute `PATH` directories without starting a process. If missing, it prompts the user to install Antigravity CLI.

### AC2: [x] Check quota without sending a prompt

- **Given** an enabled provider with the CLI installed
- **When** a manual or scheduled refresh runs
- **Then** Filbert runs only `agy usage --json` directly, with closed stdin and a neutral working directory. Overlapping checks share one process.
- **And** Filbert never sends a model prompt, reads credentials, changes CLI settings, probes IDE processes or calls Google APIs directly. It ignores base URL overrides.
- **And** the runner bounds output, drains both streams and terminates the process on cancellation or a 30-second timeout.
- **And** it accepts one successful `usage` report only on exit 0, tolerating a leading CLI update notice. Read `command.data.groups`, not the human-readable `response` or top-level token `usage`.

### AC3: [x] Display each shared limit once

- **Given** a successful usage response with multiple groups and limits
- **When** Filbert maps the buckets
- **Then** each distinct bucket gets one `UsageLine` labeled by group and window, not one per model. Five-hour and weekly limits in the same group share a `limitGroup`; independent groups do not.
- **And** a finite `remaining_fraction` in `0...1` maps to `(1 - remaining_fraction) × 100` percent used. A valid ISO-8601 `reset_time` supplies the reset date. Missing, null and Unix epoch timestamps leave the countdown absent without removing the row.
- **And** a nonnegative integer `remaining_amount` without a fraction is labeled as a remaining count, including zero. Never infer a percentage or total. Credits, spend and forecasts are out of scope.
- **And** skip `disabled: true` buckets even if they carry a fraction. Never invent a missing window, merge distinct model groups or copy one window's exhaustion into another.

### AC4: [x] Identify the tightest limit

- **Given** several comparable percentage limits
- **When** Filbert builds the headline
- **Then** it names the group and window with the least remaining quota, shows its used percentage and includes a reset countdown if available. It never averages independent limits.
- **And** ties, line order and activity metric IDs are stable across reordered responses. Use bucket IDs when present and group plus window when absent. If only counts exist, the headline reports a labeled count in stable order without ranking unlike units.
- `QuotaStatusResolver` uses the first percentage line for the menu bar. Put the tightest limit first so both surfaces agree.

### AC5: [x] Distinguish unavailable limits from broken output

- **Given** the CLI returns a successful usage response
- **When** the response explicitly reports no groups or only empty or disabled limits
- **Then** Filbert shows “No usage limits reported” without implying unlimited access or zero usage.
- **And** a bucket with neither remaining field is unknown, not exhausted. Omit unreadable buckets when others are valid. If active buckets exist but none are readable, show a localized error.
- **And** ignore unknown fields. Invalid JSON, missing `groups`, a command other than `usage` or a status other than `SUCCESS` fails the check.

### AC6: [x] Handle failures without leaking account data

- **Given** a failed check
- **When** the CLI reports an unsupported command, missing Google login, unsupported API-key login, throttling or a transient failure
- **Then** Filbert gives actionable localized guidance and preserves the last successful reading and timestamp on transient failures. An initial failure shows an error, not invented quota.
- **And** explicit rate limits trigger bounded exponential backoff through `ProviderRetryGate`. A valid exhausted bucket is not a failed check.
- **And** neither logs nor error messages include raw output, credentials or account identifiers (core 10).

## Plan

1. Build minimal local test fixtures from the cases above. Do not fetch GitHub files at test time or copy another project's parser.
2. Test discovery, execution, timeout, concurrent refreshes, mapping and failures with an injected runner. Replay success and signed-out cases through a fake `agy` executable without installing the CLI or signing in.
3. Register the Core-only provider, localize its resources in every supported language and update setup docs. Run the repository validation gate. Record live comparison with `agy usage` as unverified until a signed-in tester is available.

## Risks

- CLI versions differ. Do not fall back to a prompt or private endpoint if the usage command is missing.
- The CLI may use a different Google account from the IDE. Setup must identify the CLI session as the source.
- The count field is documented but the count examples are synthetic. No live API-key rejection or throttling transcript was found. Do not infer specific errors from an unrecognized exit code or echo stderr.
