# Provider glyphs

This directory contains the vector inputs for the provider glyphs. The
generated PNGs are committed to each provider's `Resources`
directory so the app only needs to load them at runtime.

Run the generator from the repository root:

```sh
swift scripts/generate-provider-glyphs.swift
```

The generator writes a 24-pixel image and a 48-pixel `@2x` image for every
current provider. It uses only files in this repository and overwrites only the
declared outputs.

## Sources

- `antigravity.svg` is an original arch and floating dot glyph.
- `claude-code.svg` is the Claude glyph from Simple Icons 16.21.0. Simple Icons
  is distributed under CC0 1.0, but its trademark disclaimer still applies.
  Source: <https://github.com/simple-icons/simple-icons>
- `deepseek.svg` is the DeepSeek glyph from Simple Icons 16.21.0. Simple Icons
  is distributed under CC0 1.0, but its trademark disclaimer still applies.
  Source: <https://github.com/simple-icons/simple-icons>
- `kimi.svg` is the Kimi glyph from Simple Icons at revision
  `c53db5666567f6469e4cc14750bb6a43a8f50964`. Simple Icons is distributed
  under CC0 1.0, but its trademark disclaimer still applies. Source:
  <https://github.com/simple-icons/simple-icons/blob/c53db5666567f6469e4cc14750bb6a43a8f50964/icons/kimi.svg>
- `opencode.svg` is the OpenCode glyph from Simple Icons at revision
  `34c22501f9ac9f22b12f825677ccbab1fb22e14b`. Simple Icons is distributed
  under CC0 1.0, but its trademark disclaimer still applies. Source:
  <https://github.com/simple-icons/simple-icons/blob/34c22501f9ac9f22b12f825677ccbab1fb22e14b/icons/opencode.svg>
- `openai-codex.svg` is an original code-bracket glyph. It does not reproduce
  the OpenAI Blossom or wordmark.
- `zai.svg` is an original geometric `Z` glyph. It does not reproduce z.ai's
  official logo or wordmark.

The Simple Icons license and trademark disclaimer are available at:

- <https://github.com/simple-icons/simple-icons/blob/16.21.0/LICENSE.md>
- <https://github.com/simple-icons/simple-icons/blob/16.21.0/DISCLAIMER.md>
