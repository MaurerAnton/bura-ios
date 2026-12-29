<!-- SPDX-License-Identifier: GPL-3.0-only -->
# Bura for iOS

A native iOS port of [Bura](https://github.com/davidtakac/bura) (`davidtakac/bura`, commit `5812bb2`) built with **Swift**, **SwiftUI**, **CoreLocation**, and **SwiftUI Canvas**, powered by Open-Meteo data.

## Features

- **Current Conditions & Summary Grid**: Real-time temperature, condition, high/low, feels-like comparison, 24-hour scrollable hourly forecast strip (with sunrise/sunset markers), multi-day daily forecast with gradient range bars, and 8 interactive metric tiles.
- **Rich Interactive Graphs**:
  - Essential hourly graphs (Temperature, Chance of Precipitation, Precipitation Totals) with day selector tabs and drag-to-scrub readouts.
  - Dedicated detail graphs for **Temperature**, **Feels Like vs Actual**, **Precipitation** (bar breakdown + daily totals), **UV Index** (WHO risk bands + protection thresholds), **Wind & Gusts** (speed, gusts, compass arrows, plus 16-sector Wind Rose), **Pressure Trend**, **Humidity & Dew Point** (with comfort scale), **Visibility** (Met Office scale), and **Sun Arc & Daylight** (solar noon, daylight delta, moon phase & illumination).
- **Places Management**: Search worldwide locations via Open-Meteo Geocoding API, save multiple cities with cached weather previews, delete places with cascade cache cleanup, and use current GPS location via CoreLocation.
- **Full Unit Customization**: Independently configure Temperature (°C/°F), Wind (m/s, km/h, mi/h, kn), Precipitation (mm, cm, in), Snow, Pressure (hPa, inHg, mmHg), Visibility (km, mi, m, ft), and Appearance/Light/Dark/System theme.
- **Offline Cache & Forecast Share/Export**: 1-hour disk/memory forecast caching with offline fallback, plus CSV, JSON, and text bulletin export.
- **Native Vector Weather Icons**: 18 distinctive WMO day/night weather icons rendered with SwiftUI Canvas.

## Architecture

- `Sources/BuraCore`: Pure Swift static library containing all forecast models, unit conversions, Open-Meteo API parser & client, forecast cache codec, summary/graph/advisory/statistics/astronomy/export engines, persistence repositories, and ViewModels.
- `Sources/BuraApp`: SwiftUI app target with Summary, Hourly/Graphs hub, Dedicated detail screens, Places picker, Settings, About/License, and Canvas visualizations.
- `Tests/BuraTests`: Comprehensive unit, integration, and ViewModel test suite linking `BuraCore`.
- `UITests/BuraUITests`: End-to-end simulator UI tests with deterministic `--uitesting-mock-weather` mode.

## License

Licensed under **GPL-3.0-only**. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
