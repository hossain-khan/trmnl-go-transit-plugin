<a href="https://github.com/hossain-khan/trmnl-go-transit-plugin/actions/workflows/trmnl.yml"><img src="https://github.com/hossain-khan/trmnl-go-transit-plugin/actions/workflows/trmnl.yml/badge.svg" alt="TRMNL Plugin CI"></a>
<a href="https://github.com/hossain-khan/trmnl-go-transit-plugin/actions/workflows/ci.yml"><img src="https://github.com/hossain-khan/trmnl-go-transit-plugin/actions/workflows/ci.yml/badge.svg" alt="Worker CI"></a> [![Installs](https://badges.trmnl.us/badge/installs?recipe=226758)](https://trmnl.com/recipes/226758) [![Forks](https://badges.trmnl.us/badge/forks?recipe=226758)](https://trmnl.com/recipes/226758)

# GO Transit Schedule for TRMNL

<img src="project-resources/assets/icon/GO_Transit_logo-square.png" align="right" alt="GO Transit Icon" width="120"/>

Real-time GO Transit departure and arrival information on your TRMNL ePaper display.

> Your commute, at a glance. Never miss another train.

## Install

**[→ Install GO Transit Schedule](https://trmnl.com/recipes/226758)**

1. Click the link above to open the recipe on TRMNL
2. Click **Install**
3. Pick your line and station
4. Add the plugin to a [Playlist](https://trmnl.com/playlists)

## Demo

| Full Layout | Half Horizontal Layout |
|-------------|------------------------|
| ![Full Layout](assets/demo/preview-full.png) | ![Half Horizontal Layout](assets/demo/preview-half-horizontal.png) |
| **Half Vertical Layout** | **Quadrant Layout** |
| ![Half Vertical Layout](assets/demo/preview-half-vertical.png) | ![Quadrant Layout](assets/demo/preview-quadrant.png) |

## Features

- **Real-time updates**: departure and arrival times refresh on your playlist schedule (15 minutes or longer)
- **Both directions**: view trains toward Union Station and toward your station
- **Service alerts**: active delays, cancellations, and maintenance details
- **Line context**: branded line badge, line name, and station position
- **Color-aware**: line badges use color classes on BWRY/Frame and fall back to black on 1/2-bit screens
- **Four layouts**: full, half horizontal, half vertical, and quadrant
- **E-ink optimized**: TRMNL Framework 3.4, high contrast, no custom CSS, no emojis
- **52+ stations**: GO Rail stations across all lines
- **Resilient data**: Cloudflare Worker proxy with edge caching and graceful empty states

## Configuration

Configure the plugin through the TRMNL interface:

| Field | What it does |
|---|---|
| **GO Transit Line** | Select the line (for example Lakeshore East) |
| **GO Station** | Select the station on that line |
| **Time Format** | 12-hour (`9:34 PM`) or 24-hour (`21:34`) |
| **Show Service Alerts** | Toggle the alerts card on or off |
| **Departures to Show** | 2 (arriving + next) or 3 (arriving + next + later) |

The quadrant layout always shows two departures because of space constraints.

## Local Development & Testing

This repository follows the [`trmnl-plugin-template`](https://github.com/hossain-khan/trmnl-plugin-template) workflow: `trmnlp` for local preview, static linting, headless browser tests, and device-accurate screenshots.

```bash
# Preview all four layouts with live reload
./bin/trmnlp serve            # http://localhost:4567

# Static lint (settings, custom fields, Liquid, Framework 3.4 classes)
./bin/trmnlp lint

# Headless Firefox tests across OG, TRMNL X, Frame, portrait, dark mode,
# API failures, select/boolean options, and data-variation scenarios
./bin/trmnlp test --report report

# Regenerate the visual gallery in tests/LAYOUT_TESTS.md
npm run layout:report

# Render static HTML + PNG snapshots
./bin/trmnlp build --png
npm run build:color           # 4-color BWRY
npm run build:frame           # 2560x1440 color-6a
```

> **Prerequisite:** Docker (recommended) or Ruby 4.0 with `gem install trmnl_preview`. `./bin/trmnlp` uses whichever is available.

`tests/LAYOUT_TESTS.md` and `tests/images/` are generated artifacts committed for PR review. See [`AGENTS.md`](AGENTS.md) for the full autonomous-agent verification workflow and [`tests/plugin_spec.rb`](tests/plugin_spec.rb) for the test matrix.

### Publishing to TRMNL

```bash
./bin/trmnlp push -i 226758 -f
```

`push` uploads the recipe archive and markup. An existing installed instance can keep its previously saved polling URL and form values, so after changing `polling_url`, `framework_version`, or custom fields, verify the live instance (`GET /api/plugin_settings/226758/details`) and update it in the TRMNL UI if the values did not change.

> **Dependent dropdowns:** `xhrSelect` endpoints must use the no-space token form, e.g. `{{line}}`. The spaced form `{{ line }}` is not substituted by the form builder and is sent literally, which returns a 404.

## Architecture

```
TRMNL device → TRMNL Proxy Gateway (api.trmnl.us/go-transit/v1/*) → Metrolinx Open Data API
```

- [`src/settings.yml`](src/settings.yml) polls `https://api.trmnl.us/go-transit/v1/dashboard` (and `xhrSelect` endpoints `/go-transit/v1/lines` and `/go-transit/v1/stations-by-line/{{line}}`) served by the unified `trmnl-proxy-gateway` Cloudflare Worker.
- [`cloudflare-worker/`](cloudflare-worker) contains the original standalone Hono app on Cloudflare Workers (kept for reference). It holds the Metrolinx API key, combines `/Stop/NextService`, `/ServiceUpdate/ServiceAlert`, and station metadata into a single `/api/V1/dashboard` response, and caches at the edge.
- [`src/`](src) holds the four Liquid views, shared partials, and plugin settings that `trmnlp` lints, tests, and pushes.
- Newer worker builds include `has_data: true`. Templates also treat `station` + `direction_1` as valid data, so older worker deployments and cached responses keep rendering; an explicit `has_data: false` or an empty/error poll shows the setup card.

See [`project-resources/docs/ARCHITECTURE.md`](project-resources/docs/ARCHITECTURE.md) for API details, caching behavior, and data sources.

## Repository Layout

```text
src/                     TRMNL plugin source (canonical)
tests/                   RSpec tests, generated layout gallery & screenshots
assets/                  Marketplace icon and demo previews
cloudflare-worker/       Cloudflare Worker proxy (deployed separately)
project-resources/       API samples, PRDs, architecture notes, brand assets
legacy/                  Archived v2 templates and settings (reference only)
scripts/                 Layout-gallery generator
```

The old v2 templates (`templates/`, `templates-union-departures/`) and their settings are kept under [`legacy/`](legacy) for reference. They are **not** part of the `trmnlp` project and are not linted or tested by CI.

---

**License:** See [LICENSE](LICENSE)

**Learn More:** See [`project-resources/docs/`](project-resources/docs/) for technical documentation, API details, and developer guides.
