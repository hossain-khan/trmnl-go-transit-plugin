# Legacy v2 Templates & Settings

This folder preserves the plugin's original TRMNL Framework v2 implementation for reference. **Nothing here is linted, tested, or deployed by the current `trmnlp` workflow.**

| Path | What it is |
|---|---|
| `templates-v2/` | Original station-to-station schedule (full, half horizontal, half vertical, quadrant, static previews) |
| `templates-union-departures/` | Union Station departure-board variant that used `/api/V1/external/departures/{station}` |
| `settings-v2.yml` | Original `merge_tag` plugin settings |
| `plugin-config-v2.yml` | Original TRMNL Form Builder fields |
| `settings-union-departures-v2.yml` | Original settings for the Union departure-board variant |
| `update-go-transit.js` | Old script that wrote static `data.json` / `api/data.json` files (superseded by the Cloudflare Worker) |

The canonical, Framework 3.4 plugin lives in [`src/`](../src) and is configured through [`src/settings.yml`](../src/settings.yml). See the root [`README.md`](../README.md) and [`AGENTS.md`](../AGENTS.md) for the current workflow.

## Why keep them?

- The v2 templates are useful examples of the original layout intent (route line, station dots, departure-board rows).
- The Union departure-board variant is not wired into the current plugin settings, but the data source and markup remain useful if it is revived as a separate recipe.
