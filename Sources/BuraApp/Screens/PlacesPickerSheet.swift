// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import BuraCore

public struct PlacesPickerSheet: View {
    @ObservedObject var vm: BuraAppViewModel
    @ObservedObject var locationCoordinator: LocationCoordinator
    let theme: BuraThemeContext
    let onClose: () -> Void

    @State private var editingQuery: String = ""
    @State private var pendingDeletePlace: Place? = nil

    public init(
        vm: BuraAppViewModel,
        locationCoordinator: LocationCoordinator,
        theme: BuraThemeContext,
        onClose: @escaping () -> Void
    ) {
        self.vm = vm
        self.locationCoordinator = locationCoordinator
        self.theme = theme
        self.onClose = onClose
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                theme.background.ignoresSafeArea()
                VStack(spacing: 0) {
                    searchBar

                    if let error = locationCoordinator.errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundColor(.orange)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                    }

                    if vm.placePickerState.loading {
                        Spacer()
                        ProgressView("Loading places...")
                            .foregroundColor(theme.secondaryText)
                        Spacer()
                    } else {
                        resultsList
                    }
                }
            }
            .navigationTitle("Places")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close", action: onClose)
                        .accessibilityIdentifier("btn_close_places")
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        locationCoordinator.requestCurrentLocation { loc in
                            guard let loc else { return }
                            Task {
                                await vm.selectCurrentGPSPlace(
                                    latitude: loc.coordinate.latitude,
                                    longitude: loc.coordinate.longitude,
                                    timeZoneId: TimeZone.current.identifier
                                )
                                onClose()
                            }
                        }
                    } label: {
                        if locationCoordinator.isLocating {
                            ProgressView()
                        } else {
                            Label("Use current location", systemImage: "location.fill")
                        }
                    }
                    .accessibilityIdentifier("btn_use_current_location")
                }
            }
            .alert(
                "Delete \(pendingDeletePlace?.name ?? "place")?",
                isPresented: Binding(
                    get: { pendingDeletePlace != nil },
                    set: { if !$0 { pendingDeletePlace = nil } }
                )
            ) {
                Button("Delete", role: .destructive) {
                    if let p = pendingDeletePlace {
                        pendingDeletePlace = nil
                        Task { await vm.deletePlace(p) }
                    }
                }
                Button("Cancel", role: .cancel) {
                    pendingDeletePlace = nil
                }
            } message: {
                Text("This will also delete its cached forecast data.")
            }
            .sheet(
                item: Binding(
                    get: { vm.placePickerState.searchedPlaceToEdit },
                    set: { if $0 == nil { vm.cancelSearchedPlaceEdit() } }
                )
            ) { searched in
                timeZoneOverrideSheet(searched)
            }
        }
        .onAppear {
            editingQuery = vm.placePickerState.query
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(theme.secondaryText)
            TextField("Search places...", text: $editingQuery)
                .textInputAutocapitalization(.words)
                .disableAutocorrection(true)
                .submitLabel(.search)
                .onSubmit {
                    vm.setPlacePickerQuery(editingQuery)
                    Task { await vm.searchPlaces() }
                }
                .onChange(of: editingQuery) { newValue in
                    vm.setPlacePickerQuery(newValue)
                }
                .accessibilityIdentifier("field_search_places")

            if !editingQuery.isEmpty {
                Button {
                    editingQuery = ""
                    vm.setPlacePickerQuery("")
                    Task { await vm.searchPlaces() }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(theme.secondaryText)
                }
                .accessibilityIdentifier("btn_clear_search")
            }

            Button("Search") {
                vm.setPlacePickerQuery(editingQuery)
                Task { await vm.searchPlaces() }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundColor(theme.accent)
            .accessibilityIdentifier("btn_submit_search")
        }
        .padding(10)
        .background(theme.cardSurface)
        .cornerRadius(12)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var resultsList: some View {
        if let results = vm.placePickerState.results {
            switch results {
            case .savedPlaces(let places):
                if places.isEmpty {
                    VStack(spacing: 10) {
                        Spacer()
                        Text("No saved places.")
                            .foregroundColor(theme.secondaryText)
                        Spacer()
                    }
                } else {
                    List {
                        Section("Saved places") {
                            ForEach(Array(places.enumerated()), id: \.offset) { _, saved in
                                Button {
                                    Task {
                                        await vm.selectPlace(saved.place)
                                        onClose()
                                    }
                                } label: {
                                    HStack(spacing: 12) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(saved.place.name)
                                                .font(.body.weight(saved.selected ? .bold : .medium))
                                                .foregroundColor(theme.primaryText)
                                            if !saved.place.subtitle.isEmpty {
                                                Text(saved.place.subtitle)
                                                    .font(.caption)
                                                    .foregroundColor(theme.secondaryText)
                                            }
                                        }
                                        Spacer()
                                        if let cond = saved.conditions {
                                            HStack(spacing: 6) {
                                                WeatherIconView(kind: cond.condition.iconKind, size: 26, isDarkTheme: theme.isDark)
                                                VStack(alignment: .trailing, spacing: 1) {
                                                    Text(WeatherFormatter.temperatureString(cond.temp))
                                                        .font(.subheadline.weight(.bold))
                                                        .foregroundColor(theme.primaryText)
                                                    Text("\(WeatherFormatter.temperatureValueString(cond.maxTemp))/\(WeatherFormatter.temperatureValueString(cond.minTemp))")
                                                        .font(.caption2)
                                                        .foregroundColor(theme.secondaryText)
                                                }
                                            }
                                        }
                                        Button {
                                            pendingDeletePlace = saved.place
                                        } label: {
                                            Image(systemName: "trash")
                                                .font(.caption)
                                                .foregroundColor(.red.opacity(0.85))
                                                .padding(6)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("btn_delete_\(saved.place.name)")
                                    }
                                }
                                .buttonStyle(.plain)
                                .listRowBackground(theme.cardSurface)
                                .accessibilityIdentifier("saved_place_row")
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .listStyle(.insetGrouped)
                }

            case .searchedPlaces(let query, let places):
                if let places, !places.isEmpty {
                    List {
                        Section("Search results") {
                            ForEach(Array(places.enumerated()), id: \.offset) { _, place in
                                Button {
                                    Task {
                                        await vm.selectSearchedPlace(place)
                                        if !vm.placePickerState.active {
                                            onClose()
                                        }
                                    }
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(place.name)
                                                .font(.body.weight(.semibold))
                                                .foregroundColor(theme.primaryText)
                                            let sub = [place.admin1, place.countryName].compactMap { $0 }.joined(separator: ", ")
                                            if !sub.isEmpty {
                                                Text(sub)
                                                    .font(.caption)
                                                    .foregroundColor(theme.secondaryText)
                                            }
                                        }
                                        Spacer()
                                        Text(place.timeZoneId)
                                            .font(.caption2)
                                            .foregroundColor(theme.secondaryText)
                                    }
                                }
                                .buttonStyle(.plain)
                                .listRowBackground(theme.cardSurface)
                                .accessibilityIdentifier("searched_place_row")
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .listStyle(.insetGrouped)
                } else if places == nil {
                    VStack(spacing: 10) {
                        Spacer()
                        Image(systemName: "wifi.exclamationmark")
                            .font(.largeTitle)
                            .foregroundColor(.orange)
                        Text("You seem to be offline. Connect to the Internet and try again.")
                            .multilineTextAlignment(.center)
                            .foregroundColor(theme.secondaryText)
                            .padding(.horizontal, 24)
                        Spacer()
                    }
                } else {
                    VStack(spacing: 10) {
                        Spacer()
                        Text("No results for \"\(query)\".")
                            .foregroundColor(theme.secondaryText)
                        Spacer()
                    }
                }
            }
        } else {
            Spacer()
        }
    }

    private func timeZoneOverrideSheet(_ searched: SearchedPlace) -> some View {
        let allZones = TimeZone.knownTimeZoneIdentifiers.sorted()
        let filtered = editingQuery.isEmpty
            ? Array(allZones.prefix(40))
            : allZones.filter { $0.lowercased().contains(editingQuery.lowercased()) }
        return NavigationStack {
            VStack(spacing: 12) {
                Text("\(searched.name)'s time zone is \"\(searched.timeZoneId)\" which is not recognized by your device. To use this location, set its time zone manually.")
                    .font(.subheadline)
                    .foregroundColor(theme.secondaryText)
                    .padding(.horizontal, 14)
                TextField("Search time zones...", text: $editingQuery)
                    .textFieldStyle(.roundedBorder)
                    .padding(.horizontal, 14)
                List(filtered.prefix(60), id: \.self) { tzId in
                    Button(tzId) {
                        let tz = TimeZone(identifier: tzId)
                        Task {
                            await vm.selectSearchedPlace(searched, timeZoneOverride: tz)
                            onClose()
                        }
                    }
                    .foregroundColor(theme.primaryText)
                }
            }
            .navigationTitle("Set time zone")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { vm.cancelSearchedPlaceEdit() }
                }
            }
        }
    }
}
