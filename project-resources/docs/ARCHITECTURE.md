# GO Transit Dashboard - Technical Architecture

This document describes the technical architecture, project structure, and implementation details of the GO Transit Dashboard plugin.

## Template Variants

The canonical plugin lives in `src/` and follows TRMNL Framework 3.4.

### Station-to-Station Schedule (`src/`)

Displays arrival/departure times between two stations (like a commuter schedule):

- Shows **two directions** with arriving/next/later times
- Shows the **line badge, line name, and station position**
- Displays **service alerts** at the bottom (full, half vertical)
- Best for: **Regular commuters** tracking specific routes

**Data Source**: Cloudflare Worker `/api/V1/dashboard`, which combines Metrolinx `/Stop/NextService/{StopCode}`, `/ServiceUpdate/ServiceAlert/All`, and station metadata.

### Union Station Departure Board (`legacy/templates-union-departures/`)

An earlier v2 template set that renders a departure board like the GO Transit website:

- Lists upcoming departures (4-8 trains)
- Uses line badges, platform numbers, and Proceed/Wait indicators
- Data source: External Public API (`/external/departures/{station}`)

> **Note**: The Union departure board is archived under `legacy/` and is not part of the `trmnlp` project or CI. The station-to-station schedule in `src/` is the canonical plugin.

## Project Structure

```
trmnl-go-transit-plugin/
├── .github/
│   ├── instructions/
│   │   └── trmnl.instructions.md  # Copilot TRMNL skill instructions
│   └── workflows/
│       ├── ci.yml                 # Cloudflare Worker CI
│       ├── trmnl.yml              # trmnlp lint + headless tests
│       └── pages.yml              # GitHub Pages
├── .trmnlp.yml                    # Local preview config, mock fields & offline variables
├── AGENTS.md                      # AI-agent workflow and Framework 3.4 rules
├── assets/
│   ├── icon.svg / icon.png        # 512×512 marketplace icon
│   └── demo/                      # Sample JSON and rendered previews
├── bin/trmnlp                     # Official trmnlp CLI wrapper
├── cloudflare-worker/             # Cloudflare Worker proxy for Metrolinx API (LIVE)
│   ├── src/
│   │   └── index.js               # Hono app: dashboard, lines, stations, proxy
│   ├── wrangler.toml
│   ├── package.json
│   └── README.md
├── legacy/                        # Archived v2 templates, settings & data script
│   ├── templates-v2/
│   ├── templates-union-departures/
│   ├── update-go-transit.js
│   └── README.md
├── project-resources/
│   ├── assets/                    # Original demo/icon/logo assets
│   ├── docs/                      # PRD, API guides, architecture
│   ├── API-access/                # API registration docs & samples
│   └── GO-GTFS/                   # GO Transit GTFS data
├── scripts/
│   └── generate-layout-tests-md.js # Build tests/LAYOUT_TESTS.md from report
├── src/
│   ├── settings.yml               # Plugin settings, polling URL & custom fields
│   ├── shared.liquid              # Shared variables, icon, reusable partials
│   ├── full.liquid                # Full-screen layout
│   ├── half_horizontal.liquid     # Half horizontal layout
│   ├── half_vertical.liquid       # Half vertical layout
│   └── quadrant.liquid            # Quadrant layout
├── tests/
│   ├── plugin_spec.rb             # RSpec headless-browser tests
│   ├── LAYOUT_TESTS.md            # Generated visual gallery
│   └── images/                    # Generated scenario screenshots
├── index.html                     # Landing page
└── README.md
```

## Architecture

This plugin uses a **Cloudflare Worker** as a live proxy between TRMNL and the Metrolinx Open Data API:

```
TRMNL Device → Cloudflare Worker (Proxy) → Metrolinx API
```

No static data files. All transit information is fetched in real-time.

### How It Works

1. **TRMNL Device** polls on the playlist refresh interval (15 minutes or longer)
2. **Request** is sent to the Cloudflare Worker proxy at `https://gta-go-transit.gohk.xyz`
3. **Cache Check**: Worker checks if the response is already cached at the edge
4. **Origin Fetch**: If not cached, worker calls the appropriate Metrolinx API
5. **Response Caching**: Response is cached with intelligent TTLs:
   - **Browser Cache**: 60 seconds
   - **Edge Cache**: 300 seconds (5 minutes)
   - **Stale While Revalidate**: 30 seconds
6. **Template Rendering**: TRMNL Framework 3.4 renders the `src/` views from the dashboard response
7. **Display**: Result appears on the TRMNL device

### API Endpoints

#### Metrolinx Open Data API (Authenticated)
- `/ServiceataGlance/Trains/All` - Real-time departure times
- `/ServiceataGlance/Buses/All` - Real-time bus departures
- `/ServiceUpdate/ServiceAlert/All` - Service alerts and delays
- `/Stop/NextService/{StopCode}` - Station-specific predictions

#### External Public API (No Auth Required)
- `/external/departures/{StationCode}` - Full departure board (like gotransit.com)

### Benefits

- **Live Data**: Real-time departure/arrival times from Metrolinx
- **Caching**: Intelligent edge caching (60s browser, 300s edge, 30s stale-while-revalidate)
- **Reliability**: Handles timeouts, errors, and retries gracefully
- **Observability**: Metrics headers (X-Cache, X-Proxy-Version, X-Proxy-Time-Ms)
- **Security**: API key stored securely in Cloudflare, not exposed to clients
- **CORS**: Enables web-based testing and development
- **Monitoring**: Request logging and cache hit/miss tracking

### Publishing & Instance Sync

The canonical recipe is `226758`. Publish the plugin with:

```bash
./bin/trmnlp push -i 226758 -f
```

`trmnlp push` updates the recipe archive and markup, but an existing plugin instance may retain its previously saved polling URL, framework version, and custom-field values. After changing settings, verify the live instance at `/api/plugin_settings/226758/details` and update the fields in the TRMNL editor if they are stale. The live data can be checked at `/api/plugin_settings/226758/merge_variables`.

Dependent `xhrSelect` endpoints must use the no-space interpolation form, e.g. `{{line}}`; the spaced form `{{ line }}` is not substituted and produces a literal 404 request.

See [cloudflare-worker/README.md](../../cloudflare-worker/README.md) for deployment details.

## Data Sources

This plugin uses multiple Metrolinx APIs:

**Primary (Authenticated)**: [Metrolinx Open Data API](http://api.openmetrolinx.com/OpenDataAPI/Help/Index/en)
- Real-time trip updates via `/ServiceataGlance/Trains/All`
- Service alerts via `/ServiceUpdate/ServiceAlert/All`
- Station predictions via `/Stop/NextService/{StopCode}`
- Station information via GTFS data

**Alternative (No Auth Required)**: External Public API
- Real-time station departures via `/external/departures/{StationCode}`
- Full departure boards with itineraries (like gotransit.com)
- No API key required

All data is proxied through a Cloudflare Worker for improved reliability, intelligent caching, and enhanced performance.
