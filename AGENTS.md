# TRMNL Agent Skills & Autonomous Local Workflow

This repository uses **[`usetrmnl/trmnl-agent-skills`](https://github.com/usetrmnl/trmnl-agent-skills)** and **[`usetrmnl/trmnlp`](https://github.com/usetrmnl/trmnlp)** (`v0.35+`) so AI coding agents (Claude Code, GitHub Copilot, OpenAI Codex, Gemini CLI, Cursor, OpenCode, Antigravity) can build, lint, render, screenshot, and test the GO Transit plugin autonomously.

## 1. Read First — Official TRMNL Production References

The bundled references in `.claude/skills/trmnl/references/` are **verbatim copies** of the prompts TRMNL's own production AI assistant and MCP server use:

| # | Reference | What it covers |
|---|---|---|
| 1 | [`.claude/skills/trmnl/SKILL.md`](.claude/skills/trmnl/SKILL.md) | Complete TRMNL skill overview, MCP server setup (`https://trmnl.com/mcp`), and tool name mapping |
| 2 | [`.claude/skills/trmnl/references/agent_prompt.md`](.claude/skills/trmnl/references/agent_prompt.md) | Core rules: data-first hard gate, mandatory workflows, view dimensions (`800×480`, `800×240`, `400×480`, `400×240`), layout system, image dithering, no-custom-styles, no-emojis, common mistakes |
| 3 | [`.claude/skills/trmnl/references/template_guide.md`](.claude/skills/trmnl/references/template_guide.md) | Complete TRMNL Framework 3.4 design system reference — every framework class, layout pattern, chart code, item component, and custom-fields YAML schema |
| 4 | [`.claude/skills/trmnl/references/framework_v3_guide.md`](.claude/skills/trmnl/references/framework_v3_guide.md) | Framework v3 supplement: chromatic palette, CSS variables, label variants, `TRMNLCharts`, `TRMNLMaps`, `image--adaptive`, and v3 migration patterns |

## 2. Project Layout

```text
trmnl-go-transit-plugin/
├── .trmnlp.yml                   # Local dev config, mock custom_fields & offline sample variables
├── bin/trmnlp                    # Official CLI wrapper (local `trmnl_preview` gem or `trmnl/trmnlp` Docker image)
├── src/
│   ├── settings.yml              # Plugin settings, polling URL, framework_version & custom_fields
│   ├── shared.liquid             # Shared variables, inline GO train icon, and reusable partials
│   ├── full.liquid               # Full screen schedule (800×480 OG / 1040×780 X)
│   ├── half_horizontal.liquid    # Half horizontal schedule (800×240)
│   ├── half_vertical.liquid      # Half vertical schedule (400×480)
│   └── quadrant.liquid           # Quadrant schedule (400×240)
├── tests/
│   ├── plugin_spec.rb            # RSpec headless browser tests + data-variation matrix
│   ├── LAYOUT_TESTS.md           # Generated visual gallery for PR review
│   └── images/                   # Generated scenario screenshots
├── assets/
│   ├── icon.svg / icon.png       # 512×512 marketplace icon
│   └── demo/                     # Sample JSON payload and rendered preview screenshots
├── cloudflare-worker/            # Hono proxy for the Metrolinx Open Data API (deployed separately)
├── legacy/                       # Archived v2 templates and settings, retained for reference
└── project-resources/            # API samples, PRDs, architecture notes, original brand assets
```

## 3. Autonomous Agent Verification Workflow (`./bin/trmnlp`)

Whenever you create or modify files in `src/` or `.trmnlp.yml`, **always** run the local verification loop before finishing:

### Step 1: Static Linter (`trmnlp lint`)
```bash
./bin/trmnlp lint --format json
```
Runs all official TRMNL lint checks against `src/settings.yml`, custom field definitions, Liquid filters/syntax, Framework 3.4 classes/prefixes, and upload size limits (`<= 100 KB`). Fix all reported issues before proceeding.

### Step 2: Headless Browser & Publishable Recipe Tests (`trmnlp test`)
```bash
./bin/trmnlp test --report report
```
Renders all 4 layouts in headless Firefox via Selenium WebDriver, runs `tests/plugin_spec.rb` (`it_behaves_like 'a publishable recipe'`, `have_no_overflow`, `have_no_problems`, `have_no_cut_text`, `have_ink`, dark mode, portrait, TRMNL OG & X, Frame, API failures, and boolean/select option screens), and writes `report/index.html`, `report/report.json`, and `report/og-vs-x*.png`.

### Step 3: Build Screenshots & Visually Inspect (`trmnlp build --png`)
```bash
./bin/trmnlp build --png
```
Generates `_build/full.png`, `_build/half_horizontal.png`, `_build/half_vertical.png`, and `_build/quadrant.png` (plus `.html` files). You can also pass `--width`, `--height`, and `--palette <id>` (e.g. `color-4bwry`, `color-6a`, `gray-4`) to test specific devices and color panels. Inspect the generated PNGs, report images, and **portrait renders** before submitting a PR.

### Step 4: Regenerate the Layout Gallery
```bash
npm run layout:report
```
Parses `report/report.json`, copies scenario and line-color screenshots into `tests/images/`, and regenerates `tests/LAYOUT_TESTS.md` for PR visual diffs.

### Step 5: Pre-submission Checklist
- **Horizontal blowout prevention**: keep `w--full w--max-full w--min-0` on flex/grid containers and `data-fit-value="true"` on values.
- **`data-fit-value` height vs. width**: `data-fit-value` constrains height, not single-word width. Step down initial `value--*` sizes in Liquid when long strings appear.
- **Portrait breakpoint cascade**: use `portrait:grid--cols-1`, `md:portrait:*`, `lg:portrait:*`, and `data-clamp` on secondary cards.
- **Data-variation matrix**: keep empty, minimal, long-text/unbreakable-word, dense, and toggled-field scenarios across `og_png`, `og_bwry` (`color-4bwry`), `v2`, and `frame` (`2560×1440`, `color-6a`) in landscape and portrait.
- **Marketplace assets**: keep 512×512 `assets/icon.svg` and `assets/icon.png`, and use only approved `author_bio.category` values from `https://trmnl.com/api/categories`.
- **Line colors**: `line_badge` in `src/shared.liquid` maps GO line codes to Framework chromatic classes. Keep the `1bit:bg--black` / `1bit:text--white` fallback and the color assertions in `tests/plugin_spec.rb`; BWRY tests must pass `palette: 'color-4bwry'` explicitly.
- **Dependent form fields**: `xhrSelect` endpoints must use the no-space token form (`{{line}}`, not `{{ line }}`). The spaced form is sent literally and returns 404.

## 4. Publishing & Live Instance Sync

Publish the canonical recipe with:

```bash
./bin/trmnlp push -i 226758 -f
```

`push` updates the recipe archive and markup, but an existing plugin instance can retain its previously saved `polling_url`, `framework_version`, and custom-field values. After a settings change:

1. Check the live instance: `GET https://trmnl.com/api/plugin_settings/226758/details`.
2. If `settings.polling_url`, `framework.version`, or `settings.custom_fields_values` are stale, update them in the TRMNL editor.
3. API equivalent: `PATCH /api/plugin_settings/226758/settings` with `{"fields": {...}}`. Send `custom_fields` as the YAML list string; individual field values can be sent by keyname.
4. Force a data refresh and preview with `POST /api/plugin_settings/226758/refreshes` and `POST /api/plugin_settings/226758/screenshots`, then read the job result.

Verify the live data with `GET /api/plugin_settings/226758/merge_variables` and confirm the template variables (`station`, `direction_1`, `direction_2`).

## 5. Non-Negotiable TRMNL Framework 3.4 Rules

1. **NO custom CSS or inline styles**: no `<style>` blocks or `style="..."` attributes (only exception: `style="width: X%"` on `.fill` inside `.progress-bar`).
2. **NO emojis**: they render as blank tofu boxes on e-ink. Use text labels, semantic badges, or monochromatic SVGs with `image--adaptive`.
3. **NO `<div class="view">` wrapper**: the platform provides `.screen` and `.view`. Each view starts directly with `<div class="layout ...">`, followed by `<div class="title_bar">` as a sibling — never nested inside `.layout`.
4. **Valid framework classes and prefixes**: verify element sizes at [Element Sizes](https://trmnl.com/framework/docs/3.4/element_sizes). Add `1bit:text--black` to small gray text, use `lg:title--base` not `lg:title`, and never use negative spacing.
5. **Form builder and recipe hygiene**: use plural `trmnl.plugin_settings.custom_fields_values`, write select label/value pairs as unquoted YAML mappings, use `boolean` instead of Yes/No selects, and include a non-Discord author contact in `author_bio`.
6. **Data-first and graceful empty states**: guard against missing/empty data and show a clean setup/error card when unconfigured or when the proxy fails.

## 6. Backend Note

The Liquid templates consume the `/api/V1/dashboard` response from `cloudflare-worker/`. If you change the worker's response shape, update:

- `assets/demo/sample-data.json`
- `.trmnlp.yml` offline `variables`
- `tests/plugin_spec.rb` scenario payloads

Newer worker builds set `has_data: true`, but the templates also treat `station` + `direction_1` as valid data so older deployments and cached responses keep working. Keep the explicit `has_data: false` handling for the setup/error state.
