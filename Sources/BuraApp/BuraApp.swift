// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import BuraCore

@main
@MainActor
struct BuraAppMain: App {
    @StateObject private var appViewModel: BuraAppViewModel
    @StateObject private var locationCoordinator = LocationCoordinator()
    @Environment(\.colorScheme) private var systemColorScheme

    init() {
        let args = ProcessInfo.processInfo.arguments
        let isUITestMock = args.contains("--uitesting-mock-weather")
        let suiteName = isUITestMock ? "com.maureranton.bura.uitest" : nil
        let prefs = suiteName.flatMap(UserDefaults.init(suiteName:)) ?? .standard
        if isUITestMock {
            prefs.removePersistentDomain(forName: suiteName!)
            if let resets = args.firstIndex(of: "--uitesting-reset-prefs"), args.contains("--uitesting-reset-prefs") {
                _ = resets
            }
        }

        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let baseDir = docs.appendingPathComponent(isUITestMock ? "uitest_bura" : "bura")
        let savedPlacesRoot = baseDir.appendingPathComponent("places")
        let cacheRoot = baseDir.appendingPathComponent("cache")
        if isUITestMock {
            try? FileManager.default.removeItem(at: savedPlacesRoot)
            try? FileManager.default.removeItem(at: cacheRoot)
        }

        let savedPlacesRepo = SavedPlacesRepository(root: savedPlacesRoot)
        let selectedPlaceRepo = SelectedPlaceRepository(userDefaults: prefs)
        let unitsRepo = SelectedUnitsRepository(prefs: prefs)
        let themeRepo = ThemeRepository(prefs: prefs)
        let cacher = ForecastCacher(root: cacheRoot)
        let downloader = ForecastDownloader()
        let forecastRepo = ForecastRepository(cacher: cacher, downloader: downloader)
        let searchService = SearchPlacesService()

        _appViewModel = StateObject(
            wrappedValue: BuraAppViewModel(
                savedPlacesRepo: savedPlacesRepo,
                selectedPlaceRepo: selectedPlaceRepo,
                unitsRepo: unitsRepo,
                themeRepo: themeRepo,
                forecastRepo: forecastRepo,
                searchService: searchService,
                useMockMode: isUITestMock
            )
        )
    }

    private var is24Hour: Bool {
        let format = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: Locale.current) ?? "H"
        return format.contains("H")
    }

    public var body: some Scene {
        WindowGroup {
            BuraRootView(
                vm: appViewModel,
                locationCoordinator: locationCoordinator,
                is24Hour: is24Hour
            )
            .preferredColorScheme(preferredScheme)
            .task {
                await appViewModel.bootstrapIfNeeded()
            }
        }
    }

    private var preferredScheme: ColorScheme? {
        switch appViewModel.theme {
        case .dark: return .dark
        case .light: return .light
        case .followSystem: return nil
        }
    }
}

@MainActor
public struct BuraRootView: View {
    @ObservedObject var vm: BuraAppViewModel
    @ObservedObject var locationCoordinator: LocationCoordinator
    let is24Hour: Bool
    @Environment(\.colorScheme) private var colorScheme

    @State private var showPlacesSheet = false
    @State private var showSettings = false
    @State private var showAbout = false
    @State private var navigationPath = NavigationPath()

    public init(vm: BuraAppViewModel, locationCoordinator: LocationCoordinator, is24Hour: Bool) {
        self.vm = vm
        self.locationCoordinator = locationCoordinator
        self.is24Hour = is24Hour
    }

    private var theme: BuraThemeContext {
        BuraThemeContext.from(mode: vm.theme, colorScheme: colorScheme)
    }

    public var body: some View {
        NavigationStack(path: $navigationPath) {
            SummaryScreen(
                vm: vm,
                theme: theme,
                is24Hour: is24Hour,
                onOpenPlacePicker: {
                    Task {
                        await vm.setPlacePickerActive(true)
                        showPlacesSheet = true
                    }
                },
                onOpenSettings: { showSettings = true },
                onNavigate: { dest in
                    navigationPath.append(dest)
                }
            )
            .navigationDestination(for: DetailDestination.self) { destination in
                switch destination {
                case .hourly:
                    DetailGraphsHubView(vm: vm, theme: theme, is24Hour: is24Hour)
                default:
                    DedicatedDetailScreen(vm: vm, theme: theme, is24Hour: is24Hour, destination: destination)
                }
            }
            .navigationDestination(for: String.self) { route in
                if route == "settings" {
                    SettingsScreen(vm: vm, theme: theme, onOpenAbout: { showAbout = true })
                } else if route == "about" {
                    AboutLicenseScreen(theme: theme)
                }
            }
        }
        .sheet(isPresented: $showPlacesSheet) {
            PlacesPickerSheet(
                vm: vm,
                locationCoordinator: locationCoordinator,
                theme: theme,
                onClose: { showPlacesSheet = false }
            )
        }
        .sheet(isPresented: $showSettings) {
            NavigationStack {
                SettingsScreen(
                    vm: vm,
                    theme: theme,
                    onOpenAbout: {
                        showSettings = false
                        navigationPath.append("about")
                    }
                )
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Done") { showSettings = false }
                            .accessibilityIdentifier("btn_close_settings")
                    }
                }
            }
        }
    }
}
