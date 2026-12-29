<!-- SPDX-License-Identifier: GPL-3.0-only -->
# Bura for iOS — Feature Parity Matrix

Upstream project: [`davidtakac/bura`](https://github.com/davidtakac/bura) (commit `5812bb2`, `GPL-3.0-or-later` -> iOS port licensed `GPL-3.0-only`).

## 1. Forecast Domain Model & Units (`Sources/BuraCore/Forecast/`)

| Upstream Kotlin | Swift Counterpart | Parity Status |
|---|---|---|
| `forecast/Moment.kt` | `Forecast/Moment.swift` (`Moment`) | Full |
| `forecast/HourPeriod.kt` | `Forecast/HourPeriod.swift` (`HourPeriod`, `LocalDayKey`, `requireMatching`) | Full (empty/ascending/completeness validation, `momentsUntil`, `momentsFrom`, `dayMomentsFrom`, non-whole UTC offset support) |
| `forecast/Forecast.kt` | `Forecast/Forecast.swift` (`Forecast`, `Units`) | Full (matching period validation, `convert(to:)`) |
| `temperature/Temperature.kt`, `TemperaturePeriod.kt` | `Forecast/Parameters/Temperature.swift` | Full (°C/°F, add, compare, period min/max/slicing/conversion) |
| `wind/WindSpeed.kt`, `WindDirection.kt`, `Wind.kt`, `WindPeriod.kt`, `GustPeriod.kt` | `Forecast/Parameters/Wind.swift` | Full (m/s, km/h, mi/h, kn, 13-level Beaufort scale, 16-point compass, reciprocal `to` direction) |
| `precipitation/Precipitation.kt`, `PrecipitationPeriod.kt` | `Forecast/Parameters/Precipitation.swift` | Full (`Rain`, `Showers`, `Snow` with 7:1 liquid equivalence, `MixedPrecipitation`, `reduce()`, sum, total, max) |
| `pressure/Pressure.kt`, `PressurePeriod.kt` | `Forecast/Parameters/Pressure.swift` | Full (hPa, inHg, mmHg, average, period slicing) |
| `visibility/Visibility.kt`, `VisibilityPeriod.kt` | `Forecast/Parameters/Visibility.swift` | Full (m, ft, km, mi, automatic km->m & mi->ft below 0.1, Met Office 6-level description) |
| `uvindex/UvIndex.kt`, `UvIndexPeriod.kt` | `Forecast/Parameters/UvIndex.swift` | Full (rounded value, 5 WHO risk levels, `SunProtectionWindow` detection for UV >= 3) |
| `humidity/Humidity.kt`, `HumidityPeriod.kt`, `pop/Pop.kt`, `PopPeriod.kt` | `Forecast/Parameters/HumidityAndPop.swift` | Full (humidity average, PoP rounded to nearest 5%) |
| `condition/Condition.kt`, `ConditionPeriod.kt` | `Forecast/Parameters/Condition.swift` | Full (27 WMO codes, day/night icon mapping, severe/mode representative day/night logic) |
| `sun/SunEvent.kt`, `SunMoment.kt`, `SunPeriod.kt` | `Forecast/Parameters/Sun.swift` | Full (validation, ascending ordering, 24h future window) |

## 2. Open-Meteo Networking, Caching & Offline Fallback (`Sources/BuraCore/Forecast/Download/`, `Cache/`)

| Upstream Kotlin | Swift Counterpart | Parity Status |
|---|---|---|
| `download/ConvertDownloadJsonToForecast.kt` | `OpenMeteoForecastParser.swift` | Full URL builder + JSON parser + polar night/day `createSunPeriod` |
| `download/ForecastDownloader.kt`, `InternetChecker.kt` | `ForecastDownloader.swift` (`HTTPDataFetching`, `URLSessionHTTPFetcher`, `InternetChecking`) | Full (`URLSession`, 10s timeout, User-Agent, mockable protocol) |
| `cache/CacheJsonSerialNames.kt`, `ConvertForecastToCacheJson.kt`, `ConvertCacheJsonToForecast.kt` | `ForecastCacheCodec.swift` | Full round-trip JSON persistence matching upstream schema keys |
| `cache/ForecastCacher.kt` | `ForecastCacher.swift` | Full memory + disk cache with `Hit` / `Miss` / `UnsupportedFormat` |
| `forecast/ForecastRepository.kt` | `ForecastDownloader.swift` (`ForecastRepository`, `UpdateFrequency`) | Full 1-hour regular expiry, `.never` mode, offline cached fallback, unit conversion |

## 3. Summary Analytics (`Sources/BuraCore/Summary/`)

| Upstream Kotlin | Swift Counterpart | Parity Status |
|---|---|---|
| `summary/now/GetNowSummary.kt` | `SummaryEngines.swift` (`getNowSummary`) | Full |
| `summary/hourly/GetHourlySummary.kt` | `SummaryEngines.swift` (`getHourlySummary`) | Full (24h weather + sun events merged chronologically) |
| `summary/daily/GetDailySummary.kt` | `SummaryEngines.swift` (`getDailySummary`) | Full (daily min/max ranges, per-day PoP and WMO condition) |
| `summary/feelslike/GetFeelsLikeSummary.kt` | `SummaryEngines.swift` (`getFeelsLikeSummary`, `FeelsVsActual`) | Full (thresholds 1°C / 10°C / 25°C for colder/cooler/similar/warmer/hotter) |
| `summary/precipitation/GetPrecipitationSummary.kt` | `SummaryEngines.swift` (`getPrecipitationSummary`) | Full (24h past, 24h future, later day lookup) |
| `summary/uvindex/GetUvIndexSummary.kt` | `SummaryEngines.swift` (`getUvIndexSummary`, `UseProtection`) | Full (FromUntil, Until, UntilEndOfDay, FromUntilEndOfDay, None) |
| `summary/wind/GetWindSummary.kt` | `SummaryEngines.swift` (`getWindSummary`) | Full |
| `summary/pressure/GetPressureSummary.kt` | `SummaryEngines.swift` (`getPressureSummary`, `getPressureTrend`) | Full (±1 hPa rising/falling/steady trend, daily average) |
| `summary/humidity/GetHumiditySummary.kt` | `SummaryEngines.swift` (`getHumiditySummary`) | Full |
| `summary/visibility/GetVisibilitySummary.kt` | `SummaryEngines.swift` (`getVisibilitySummary`) | Full |
| `summary/sun/GetSunSummary.kt` | `SummaryEngines.swift` (`getSunSummary`, `Sunrise`, `Sunset`) | Full (25h later threshold, out-of-sight daylight duration fallback) |
| Additional domain advisories & statistics | `WeatherAdvisoryEngine.swift`, `ForecastStatistics.swift` | Dew-point comfort scale, pressure outlook, UV guidance, wind hazards, clothing guidance, precipitation windows, daylight delta |

## 4. Graph Data Engines & Visualizations (`Sources/BuraCore/Graphs/`, `Sources/BuraApp/Components/`)

| Upstream Kotlin / Feature | Swift Counterpart | Parity Status |
|---|---|---|
| `graphs/common/GraphTime.kt` | `Graphs/GraphEngines.swift` (`GraphTime`) | Full (Past / Present / Future) |
| `graphs/common/NiceScale.kt` | `Graphs/GraphEngines.swift` (`NiceScale`) | Full (Graphics Gems nice tick algorithm) |
| `graphs/temperature/GetTemperatureGraphs.kt`, `GetTemperatureGraphSummaries.kt` | `Graphs/GraphEngines.swift` | Full |
| `graphs/pop/GetPopGraphs.kt` | `Graphs/GraphEngines.swift` | Full |
| `graphs/precipitation/GetPrecipitationGraphs.kt`, `GetPrecipitationTotals.kt` | `Graphs/GraphEngines.swift` | Full |
| `graphs/common/LineGraph.kt`, `DrawTimeAxis.kt`, `DrawVerticalAxis.kt`, `DrawPastOverlay.kt` | `Components/GraphCanvasViews.swift` (`LineGraphCanvas`, `PrecipitationBarCanvas`) | Full SwiftUI Canvas with drag-to-scrub, past shading, nice Y-ticks, time axis, day selector |
| Dedicated graphs (Feels Like, UV, Wind + Gusts + Direction + Wind Rose, Pressure, Humidity & Dew Point, Visibility, Sun Arc + Sun/Moon) | `GraphEngines.swift`, `TimelineAndWindRoseEngine.swift`, `GraphCanvasViews.swift`, `WindCompassRoseView.swift` | Full |
| `theme/AppColors.kt` | `Theme/AppColors.swift` | Full 96-stop temperature color ramp + 12-stop UV color ramp + rain/showers/snow/pop colors |
| WMO vector weather icons | `Components/WeatherIconView.swift` | Full 18-icon vector Canvas catalog (day/night variants) |

## 5. Places, Geocoding, Persistence, Settings & ViewModels (`Sources/BuraCore/Places/`, `Persistence/`, `ViewModels/`, `Sources/BuraApp/`)

| Upstream Kotlin | Swift Counterpart | Parity Status |
|---|---|---|
| `places/Place.kt`, `Location.kt`, `saved/SavedPlacesRepository.kt`, `selected/SelectedPlaceRepository.kt`, `SelectPlace.kt`, `DeletePlace.kt`, `GetSavedPlaces.kt` | `Places/Places.swift` | Full file-backed JSON place store, selection persistence, cascade cache deletion, saved-place weather badges |
| `places/search/SearchPlaces.kt`, `SearchedPlace.kt` | `Places/Places.swift` (`SearchPlacesService`, `SearchedPlace`) | Full Open-Meteo Geocoding API client + timezone override fallback |
| `places/picker/PlacePickerViewModel.kt`, `PlacesScaffold.kt` | `Screens/PlacesPickerSheet.swift` | Full places modal with search, delete confirmation, current GPS location (`CLLocationManager`), timezone picker |
| `settings/SelectedUnitsViewModel.kt`, `SelectedUnitsRepository.kt`, `SettingsScreen.kt` | `Persistence/PreferencesRepositories.swift`, `Screens/SettingsScreen.swift` | Full independent unit pickers (temperature, wind, precipitation, snow, pressure, visibility) + theme picker + About/GPLv3 screen |
| `summary/SummaryViewModel.kt`, `EssentialGraphsViewModel.kt` | `ViewModels/BuraAppViewModel.swift` | Full state machine for summary, detail data, place picker, unit/theme updates, mock UITest mode |

## 6. Additional Native iOS Capabilities

- **CoreLocation**: `LocationCoordinator` requests current GPS coordinates for weather lookup.
- **Share Sheet & Export**: `ForecastExporter` exports CSV, JSON cache payload, and concise text weather bulletins via `ShareLink`.
- **Astronomy**: NOAA solar elevation/azimuth algorithm + synodic moon phase/illumination calculator.
- **DST & Timezone support**: `TimeZoneCatalog`, `detectDstTransition`, `localDayLengthHours`, `localHourExists`.
- **Mock Weather Mode**: `--uitesting-mock-weather` generates deterministic multi-day forecast data for offline previews and simulator UI tests.

## 7. Test Parity (`Tests/BuraTests/`, `UITests/BuraUITests/`)

All 37 upstream unit test suites from `app/src/test/` are ported to Swift XCTest in `Tests/BuraTests/`, plus dedicated astronomy, advisory, statistics, export, wind rose, timezone/DST, cache, network repository, persistence, and ViewModel tests, and 4 end-to-end XCUITest user journeys in `UITests/BuraUITests/`.
