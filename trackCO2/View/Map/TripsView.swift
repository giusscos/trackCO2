//
//  TripsView.swift
//  trackCO2
//
//  Created by Giuseppe Cosenza on 10/07/25.
//

import MapKit
import SwiftData
import SwiftUI
import TipKit

// MARK: - Route Option

struct RouteOption: Identifiable {
    var id: UUID { activity.id }
    let activity: Activity
    let distance: Double
    let time: TimeInterval
    let polyline: MKPolyline?

    var co2Impact: Double { distance * activity.co2Emission }

    /// Whether someone would really travel this way. A 100-hour walk is not useful advice.
    static func isRealistic(_ type: ActivityEmissionType, km: Double, hasRoad: Bool) -> Bool {
        switch type {
        case .walking: return km <= 10
        case .biking: return km <= 40
        case .airplane: return km >= 300
        case .boat: return !hasRoad
        default: return true
        }
    }
}

// MARK: - Map pick target

enum MapPickTarget: Hashable {
    case origin
    case destination
}

// MARK: - TripsView

struct TripsView: View {
    @Environment(\.modelContext) var modelContext
    @Environment(Store.self) private var store
    @Query var activities: [Activity]
    @State private var showPaywall = false

    var vehicleActivities: [Activity] {
        activities.filter { $0.quantityUnit == .km }
    }

    @State private var locationManager = LocationManager.shared
    @State private var searchResults: [SearchResult] = []
    @State private var selectedLocation: SearchResult?
    @State private var tappedCoordinate: CLLocationCoordinate2D?
    @State private var customOriginCoordinate: CLLocationCoordinate2D?
    @State private var customOriginName: String?
    @State private var pickTarget: MapPickTarget = .destination
    @State private var routeOptions: [RouteOption] = []
    @State private var selectedOption: RouteOption?
    @State private var isCalculating = false
    @State private var showSearchSheet = false
    @State private var pendingDestination: SearchResult?
    @State private var nearbyResults: [SearchResult] = []
    @State private var isLoadingNearby = false
    @State private var showLocationDeniedAlert = false
    @State private var routeRequestID = UUID()
    @Namespace private var searchZoom

    @State private var mapTips = TipGroup(.ordered) {
        MapPickDestinationTip()
        RouteOptionsTip()
        SaveTripTip()
    }

    var routePolyline: MKPolyline? { selectedOption?.polyline }
    var hasRoute: Bool { selectedOption != nil }

    private var destinationCoordinate: CLLocationCoordinate2D? {
        tappedCoordinate ?? selectedLocation?.location
    }

    private var hasCustomOrigin: Bool { customOriginCoordinate != nil }

    private var originDisplayName: String {
        if let customOriginName, !customOriginName.isEmpty { return customOriginName }
        if hasCustomOrigin { return String(localized: "Selected") }
        return String(localized: "Current Location")
    }

    private var destinationDisplayName: String {
        if let name = selectedLocation?.name, !name.isEmpty { return name }
        if destinationCoordinate != nil { return String(localized: "Selected") }
        return String(localized: "Choose destination")
    }

    private var effectiveOrigin: CLLocation? {
        if let coord = customOriginCoordinate {
            return CLLocation(latitude: coord.latitude, longitude: coord.longitude)
        }
        return locationManager.lastLocation
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomTrailing) {
                TripMapView(
                    routePolyline: routePolyline,
                    originCoordinate: showSearchSheet ? nil : customOriginCoordinate,
                    destinationCoordinate: showSearchSheet ? nil : destinationCoordinate,
                    isCalculating: isCalculating,
                    onTap: handleMapTap
                )
                .clipShape(RoundedRectangle(cornerRadius: 28))

                if pickTarget == .origin {
                    Text("Tap the map to set your start")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.regularMaterial)
                        .clipShape(Capsule())
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .padding(.top, 12)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                Button {
                    openSearch()
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.title3)
                        .fontWeight(.semibold)
                        .frame(width: 48, height: 48)
                        .background(.regularMaterial)
                        .clipShape(Circle())
                        .shadow(color: .black.opacity(0.12), radius: 6, y: 3)
                }
                .matchedTransitionSource(id: "searchBtn", in: searchZoom)
                .popoverTip(mapTips.currentTip as? MapPickDestinationTip, arrowEdge: .bottom)
                .padding(16)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 12)
            .animation(.spring(duration: 0.3), value: pickTarget)

            if hasRoute {
                routeInfoCard
                    .padding(.horizontal, 12)
                    .padding(.top, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            routeOptionsSection
                .padding(.vertical, 10)
        }
        .background(Color(.systemGroupedBackground))
        .animation(.spring(duration: 0.35), value: hasRoute)
        .animation(.spring(duration: 0.3), value: isCalculating)
        .animation(.spring(duration: 0.3), value: routeOptions.count)
        .sheet(isPresented: $showSearchSheet, onDismiss: applyPendingDestination) {
            TripSearchSheet(
                nearbyResults: nearbyResults,
                isLoadingNearby: isLoadingNearby,
                userLocation: locationManager.lastLocation?.coordinate,
                originDisplayName: originDisplayName,
                hasCustomOrigin: hasCustomOrigin,
                onSelectCurrentLocation: useCurrentLocationAsOrigin,
                onSelectOrigin: { result in
                    setCustomOrigin(coordinate: result.location, name: result.name)
                },
                onSelectDestination: { result in
                    pendingDestination = result
                },
                onPickOriginOnMap: {
                    showSearchSheet = false
                    DispatchQueue.main.async {
                        pickTarget = .origin
                    }
                }
            )
            .presentationDetents([.fraction(0.5), .large])
            .presentationDragIndicator(.visible)
            .navigationTransition(.zoom(sourceID: "searchBtn", in: searchZoom))
        }
        .onChange(of: selectedLocation) { _, newValue in
            guard newValue != nil else {
                resetRouteState()
                return
            }
            tappedCoordinate = nil
            pickTarget = .destination
            recalculateIfPossible()
        }
        .onAppear {
            handleLocationAccess()
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView(
                highlighted: .trips,
                onPurchaseComplete: {
                    showPaywall = false
                    recalculateIfPossible()
                },
                onClose: { showPaywall = false }
            )
        }
        .alert("Location Access Needed", isPresented: $showLocationDeniedAlert) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("Not Now", role: .cancel) { }
        } message: {
            Text("Allow location access in Settings to see your position on the map and find nearby places.")
        }
        .onChange(of: locationManager.lastLocation) { _, newLocation in
            guard let coord = newLocation?.coordinate, nearbyResults.isEmpty, !isLoadingNearby else { return }
            isLoadingNearby = true
            Task {
                nearbyResults = (try? await LocationService.searchNearby(coordinate: coord)) ?? []
                isLoadingNearby = false
            }
        }
    }

    private func handleLocationAccess() {
        switch locationManager.authorizationStatus {
        case .notDetermined:
            locationManager.requestAuthorizationIfNeeded()
        case .authorizedWhenInUse, .authorizedAlways:
            locationManager.startUpdatingIfAuthorized()
            loadNearbyPlacesIfNeeded()
        case .denied, .restricted:
            showLocationDeniedAlert = true
        @unknown default:
            break
        }
    }

    private func loadNearbyPlacesIfNeeded() {
        guard let coord = locationManager.lastLocation?.coordinate, nearbyResults.isEmpty, !isLoadingNearby else { return }
        isLoadingNearby = true
        Task {
            nearbyResults = (try? await LocationService.searchNearby(coordinate: coord)) ?? []
            isLoadingNearby = false
        }
    }

    // MARK: - Subviews

    private var routeInfoCard: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(DistanceFormat.string(km: selectedOption?.distance ?? 0))
                    .font(.emi(.title2))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let time = selectedOption?.time, time > 0 {
                    Text(formatTime(time))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                let impact = selectedOption?.co2Impact ?? 0
                Text("\(abs(impact), specifier: "%.2f") kg")
                    .font(.emi(.title2))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(impact <= 0 ? .green : .orange)
                Text(impact <= 0 ? "CO₂ saved" : "CO₂ emitted")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Button(action: openInAppleMaps) {
                    Image(systemName: "map.fill")
                        .frame(width: 40, height: 40)
                        .background(.blue.opacity(0.15))
                        .foregroundStyle(.blue)
                        .clipShape(Circle())
                }
                .buttonStyle(.borderless)

                Button(action: resetTrip) {
                    Image(systemName: "xmark")
                        .frame(width: 40, height: 40)
                        .background(.secondary.opacity(0.15))
                        .clipShape(Circle())
                }
                .buttonStyle(.borderless)

                Button(action: saveTrip) {
                    Image(systemName: "checkmark")
                        .frame(width: 40, height: 40)
                        .background(Color.accentColor)
                        .foregroundStyle(.white)
                        .clipShape(Circle())
                }
                .buttonStyle(.borderless)
                .popoverTip(mapTips.currentTip as? SaveTripTip, arrowEdge: .top)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    @ViewBuilder
    private var routeOptionsSection: some View {
        if isCalculating {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Calculating routes…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(height: 44)
            .transition(.opacity)
        } else if !routeOptions.isEmpty {
            VStack(spacing: 0) {
                TipView(mapTips.currentTip as? RouteOptionsTip, arrowEdge: .bottom)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 6)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(Array(routeOptions.enumerated()), id: \.element.id) { index, option in
                            RouteOptionCard(
                                option: option,
                                isSelected: selectedOption?.id == option.id,
                                isGreenest: index == 0
                            ) {
                                selectOption(option)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0),
                            .init(color: .black, location: 0.05),
                            .init(color: .black, location: 0.95),
                            .init(color: .clear, location: 1)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    // MARK: - Helpers

    private func getTransportType(for type: ActivityEmissionType) -> MKDirectionsTransportType? {
        switch type {
        case .car, .motorcycle: return .automobile
        case .bus, .train: return .transit
        case .walking, .biking: return .walking
        default: return nil
        }
    }

    private func applyPendingDestination() {
        if let pending = pendingDestination {
            pendingDestination = nil
            // Apply after sheet teardown so MapKit isn't updated mid-transition
            DispatchQueue.main.async {
                self.tappedCoordinate = nil
                self.selectedLocation = pending
            }
        } else {
            // Origin may have changed while the sheet was open
            DispatchQueue.main.async {
                self.recalculateIfPossible()
            }
        }
    }

    private func handleMapTap(_ coordinate: CLLocationCoordinate2D) {
        switch pickTarget {
        case .origin:
            setCustomOrigin(coordinate: coordinate, name: nil)
            pickTarget = .destination
        case .destination:
            tappedCoordinate = coordinate
            selectedLocation = nil
            calculateAllRoutes(to: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude))
        }
    }

    private func openSearch() {
        pendingDestination = nil
        showSearchSheet = true
    }

    private func useCurrentLocationAsOrigin() {
        customOriginCoordinate = nil
        customOriginName = nil
        guard !showSearchSheet else { return }
        recalculateIfPossible()
    }

    private func setCustomOrigin(coordinate: CLLocationCoordinate2D, name: String?) {
        customOriginCoordinate = coordinate
        customOriginName = name
        guard !showSearchSheet else { return }
        recalculateIfPossible()
    }

    private func recalculateIfPossible() {
        guard let dest = destinationCoordinate else {
            resetRouteState()
            return
        }
        calculateAllRoutes(to: CLLocation(latitude: dest.latitude, longitude: dest.longitude))
    }

    private func mapItem(for location: CLLocation) -> MKMapItem {
        if #available(iOS 26.0, *) {
            return MKMapItem(location: location, address: nil)
        } else {
            return MKMapItem(placemark: MKPlacemark(coordinate: location.coordinate))
        }
    }

    private func calculateAllRoutes(to destination: CLLocation) {
        guard let origin = effectiveOrigin else { return }
        guard store.hasPaid || FreeComparisons.remaining > 0 else {
            resetRouteState()
            showPaywall = true
            return
        }
        guard CLLocationCoordinate2DIsValid(origin.coordinate),
              CLLocationCoordinate2DIsValid(destination.coordinate) else { return }

        let requestID = UUID()
        routeRequestID = requestID

        routeOptions = []
        selectedOption = nil
        isCalculating = true

        let activitiesToRoute = vehicleActivities
        guard !activitiesToRoute.isEmpty else { isCalculating = false; return }

        let straightLine = origin.distance(from: destination) / 1000.0
        let source = mapItem(for: origin)
        let dest = mapItem(for: destination)

        // Deduplicate MKDirections requests by transport type
        var transportToActivities: [UInt: [Activity]] = [:]
        var noTransportActivities: [Activity] = []

        for activity in activitiesToRoute {
            if let t = getTransportType(for: activity.type) {
                transportToActivities[t.rawValue, default: []].append(activity)
            } else {
                noTransportActivities.append(activity)
            }
        }

        var collected: [RouteOption] = noTransportActivities.map {
            RouteOption(activity: $0, distance: straightLine, time: 0, polyline: nil)
        }

        let transportEntries = Array(transportToActivities)
        var remaining = transportEntries.count

        if remaining == 0 {
            finalize(collected, requestID: requestID)
            return
        }

        for (rawType, typeActivities) in transportEntries {
            let request = MKDirections.Request()
            request.source = source
            request.destination = dest
            request.transportType = MKDirectionsTransportType(rawValue: rawType)

            MKDirections(request: request).calculate { response, _ in
                DispatchQueue.main.async {
                    guard requestID == self.routeRequestID else { return }
                    if let route = response?.routes.first {
                        let d = route.distance / 1000.0
                        let t = route.expectedTravelTime
                        let poly = route.polyline
                        typeActivities.forEach {
                            // Bikes reuse the walking route, at about 15 km/h.
                            let time = $0.type == .biking ? d / 15 * 3600 : t
                            collected.append(RouteOption(activity: $0, distance: d, time: time, polyline: poly))
                        }
                    } else {
                        typeActivities.forEach { collected.append(RouteOption(activity: $0, distance: straightLine, time: 0, polyline: nil)) }
                    }
                    remaining -= 1
                    if remaining == 0 { finalize(collected, requestID: requestID) }
                }
            }
        }
    }

    private func finalize(_ options: [RouteOption], requestID: UUID) {
        guard requestID == routeRequestID else { return }
        let hasRoad = options.contains { $0.polyline != nil }
        let realistic = options.filter { RouteOption.isRealistic($0.activity.type, km: $0.distance, hasRoad: hasRoad) }
        let sorted = (realistic.isEmpty ? options : realistic).sorted { $0.co2Impact < $1.co2Impact }
        Task { @MainActor in
            guard requestID == self.routeRequestID else { return }
            MapPickDestinationTip().invalidate(reason: .actionPerformed)
            if !store.hasPaid { FreeComparisons.use() }
            routeOptions = sorted
            isCalculating = false
            selectOption(sorted.first)
        }
    }

    private func selectOption(_ option: RouteOption?) {
        selectedOption = option
    }

    private func resetRouteState() {
        routeOptions = []
        selectedOption = nil
        isCalculating = false
    }

    private func resetTrip() {
        withAnimation(.spring(duration: 0.45, bounce: 0.15)) {
            selectedLocation = nil
            tappedCoordinate = nil
            searchResults = []
            routeOptions = []
            selectedOption = nil
            isCalculating = false
            pickTarget = .destination
        }
        // Keep custom origin so users can plan multiple trips from the same start
        // TripMapView detects routePolyline → nil and flies back to user location
    }

    private func saveTrip() {
        guard let option = selectedOption, option.distance > 0 else { return }
        modelContext.insert(ActivityEvent(quantity: option.distance, activity: option.activity))
        recordFavoritePlace()
        withAnimation(.spring(duration: 0.45, bounce: 0.15)) {
            selectedLocation = nil
            tappedCoordinate = nil
            searchResults = []
            routeOptions = []
            selectedOption = nil
            isCalculating = false
            pickTarget = .destination
        }
        // TripMapView detects routePolyline → nil and flies back to user location
    }

    private func openInAppleMaps() {
        guard let option = selectedOption else { return }
        guard let destinationCoord = destinationCoordinate else { return }
        let destination = mapItem(for: CLLocation(latitude: destinationCoord.latitude, longitude: destinationCoord.longitude))
        destination.name = destinationDisplayName

        let source: MKMapItem
        if let originCoord = customOriginCoordinate {
            source = mapItem(for: CLLocation(latitude: originCoord.latitude, longitude: originCoord.longitude))
            source.name = originDisplayName
        } else {
            source = MKMapItem.forCurrentLocation()
        }

        MKMapItem.openMaps(
            with: [source, destination],
            launchOptions: [MKLaunchOptionsDirectionsModeKey: directionsModeKey(for: option.activity.type)]
        )
    }

    private func recordFavoritePlace() {
        let coord = tappedCoordinate ?? selectedLocation?.location
        guard let coord, let name = selectedLocation?.name else { return }
        let all = (try? modelContext.fetch(FetchDescriptor<FavoritePlace>())) ?? []
        if let existing = all.first(where: { $0.isNear(coord) }) {
            existing.visitCount += 1
            existing.lastVisited = Date()
        } else {
            modelContext.insert(FavoritePlace(
                name: name,
                subtitle: selectedLocation?.subtitle ?? "",
                latitude: coord.latitude,
                longitude: coord.longitude,
                categoryRawValue: selectedLocation?.category?.rawValue
            ))
        }
    }

    private func directionsModeKey(for type: ActivityEmissionType) -> String {
        switch type {
        case .car, .motorcycle: return MKLaunchOptionsDirectionsModeDriving
        case .bus, .train: return MKLaunchOptionsDirectionsModeTransit
        case .walking, .biking: return MKLaunchOptionsDirectionsModeWalking
        default: return MKLaunchOptionsDirectionsModeDriving
        }
    }

    private func formatTime(_ t: TimeInterval) -> String {
        let h = Int(t) / 3600, m = Int(t) % 3600 / 60
        return h > 0 ? "\(h)h \(m)m" : "\(m)m"
    }
}

// MARK: - Route Option Card

struct RouteOptionCard: View {
    private static let cardWidth: CGFloat = 128

    let option: RouteOption
    let isSelected: Bool
    let isGreenest: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Text(option.activity.type.emoji)
                        .font(.title3)
                    if isGreenest {
                        Image(systemName: "leaf.fill")
                            .font(.caption2)
                            .foregroundStyle(isSelected ? Color(.systemBackground).opacity(0.85) : .green)
                    }
                }

                Text(option.activity.displayName)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .lineLimit(1)

                Text(verbatim: DistanceFormat.string(km: option.distance))
                    .font(.subheadline)
                    .fontWeight(.bold)

                Text(option.time > 0 ? formatTime(option.time) : " ")
                    .font(.caption2)
                    .foregroundStyle(isSelected ? Color(.systemBackground).opacity(0.7) : .secondary)
                    .opacity(option.time > 0 ? 1 : 0)

                co2Badge
            }
            .padding(12)
            .frame(width: Self.cardWidth, alignment: .leading)
            .background(isSelected ? Color.accentColor : Color(.secondarySystemGroupedBackground))
            .foregroundStyle(isSelected ? Color(.systemBackground) : .primary)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.borderless)
    }

    private var co2Badge: some View {
        let impact = option.co2Impact
        let isNeutral = impact <= 0
        return HStack(spacing: 2) {
            Image(systemName: isNeutral ? "arrow.down" : "arrow.up")
                .font(.caption2)
                .fontWeight(.bold)
            Text("\(abs(impact), specifier: "%.2f") kg")
                .font(.caption2)
                .fontWeight(.semibold)
        }
        .foregroundStyle(isSelected ? Color(.systemBackground).opacity(0.9) : (isNeutral ? .green : .red))
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(
            (isSelected ? Color(.systemBackground) : (isNeutral ? Color.green : Color.red)).opacity(0.15)
        )
        .clipShape(Capsule())
    }

    private func formatTime(_ t: TimeInterval) -> String {
        let h = Int(t) / 3600, m = Int(t) % 3600 / 60
        return h > 0 ? "\(h)h \(m)m" : "\(m)m"
    }
}

// MARK: - Search Sheet

struct TripSearchSheet: View {
    var nearbyResults: [SearchResult]
    var isLoadingNearby: Bool
    var userLocation: CLLocationCoordinate2D?
    var originDisplayName: String
    var hasCustomOrigin: Bool
    var onSelectCurrentLocation: () -> Void
    var onSelectOrigin: (SearchResult) -> Void
    var onSelectDestination: (SearchResult) -> Void
    var onPickOriginOnMap: () -> Void

    @Environment(\.modelContext) var modelContext
    @Query private var favoritePlaces: [FavoritePlace]
    @State private var locationService = LocationService(completer: .init())
    @State private var originSearch: String = ""
    @State private var destinationSearch: String = ""
    @FocusState private var focusedField: MapPickTarget?
    @Environment(\.dismiss) var dismiss

    private var isOriginSearch: Bool { focusedField == .origin }
    private var activeSearch: String { isOriginSearch ? originSearch : destinationSearch }

    var pinnedPlaces: [FavoritePlace] { favoritePlaces.filter { $0.isPinned } }
    var frequentPlaces: [FavoritePlace] {
        favoritePlaces
            .filter { !$0.isPinned }
            .sorted { $0.visitCount > $1.visitCount }
            .prefix(5)
            .map { $0 }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                fromToFields
                    .padding(.horizontal)
                    .padding(.top, 8)
                    .padding(.bottom, 4)

                if activeSearch.isEmpty {
                    browsingList
                } else {
                    searchCompletionsList
                }
            }
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .onChange(of: originSearch) {
            guard focusedField == .origin else { return }
            updateCompleter(with: originSearch)
        }
        .onChange(of: destinationSearch) {
            guard focusedField == .destination else { return }
            updateCompleter(with: destinationSearch)
        }
        .onChange(of: focusedField) { _, newValue in
            guard let newValue else { return }
            let query = newValue == .origin ? originSearch : destinationSearch
            updateCompleter(with: query)
        }
    }

    private func updateCompleter(with query: String) {
        // Avoid kicking the completer with an empty query on sheet presentation / focus changes
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            locationService.completions = []
            return
        }
        locationService.update(queryFragment: query)
    }

    // MARK: - From / To fields

    private var fromToFields: some View {
        VStack(spacing: 8) {
            searchFieldRow(
                tint: .green,
                placeholder: hasCustomOrigin ? originDisplayName : String(localized: "Current Location"),
                text: $originSearch,
                field: .origin
            )

            searchFieldRow(
                tint: .red,
                placeholder: String(localized: "Search destination"),
                text: $destinationSearch,
                field: .destination
            )
        }
    }

    private func searchFieldRow(
        tint: Color,
        placeholder: String,
        text: Binding<String>,
        field: MapPickTarget
    ) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(tint)
                .frame(width: 8, height: 8)

            TextField(placeholder, text: text)
                .focused($focusedField, equals: field)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .onSubmit {
                    Task {
                        let query = field == .origin ? originSearch : destinationSearch
                        let results = (try? await locationService.search(with: query)) ?? []
                        applySearchResults(results)
                    }
                }

            if !text.wrappedValue.isEmpty {
                Button {
                    text.wrappedValue = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.secondary.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(focusedField == field ? tint.opacity(0.5) : Color.clear, lineWidth: 1.5)
        )
    }

    // MARK: - Browsing (empty search)

    private var browsingList: some View {
        List {
            if isOriginSearch {
                Section {
                    PlaceRow(
                        iconName: "location.fill",
                        iconColor: .blue,
                        title: String(localized: "Current Location"),
                        subtitle: nil,
                        badge: nil
                    ) {
                        originSearch = ""
                        onSelectCurrentLocation()
                        focusedField = .destination
                    }

                    PlaceRow(
                        iconName: "mappin.and.ellipse",
                        iconColor: .green,
                        title: String(localized: "Pick on Map"),
                        subtitle: nil,
                        badge: nil
                    ) {
                        onPickOriginOnMap()
                    }
                }
            }

            if !pinnedPlaces.isEmpty {
                Section("Pinned") {
                    ForEach(pinnedPlaces) { place in
                        PlaceRow(
                            iconName: tripSearchIconName(for: place.category),
                            iconColor: tripSearchIconColor(for: place.category),
                            title: place.name,
                            subtitle: place.subtitle,
                            badge: nil
                        ) { selectPlace(place) }
                        .swipeActions(edge: .leading) {
                            Button { place.isPinned = false } label: {
                                Label("Unpin", systemImage: "pin.slash")
                            }
                            .tint(.orange)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { modelContext.delete(place) } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }

            if !frequentPlaces.isEmpty {
                Section("Frequent") {
                    ForEach(frequentPlaces) { place in
                        PlaceRow(
                            iconName: tripSearchIconName(for: place.category),
                            iconColor: tripSearchIconColor(for: place.category),
                            title: place.name,
                            subtitle: place.subtitle,
                            badge: "\(place.visitCount) visit\(place.visitCount == 1 ? "" : "s")"
                        ) { selectPlace(place) }
                        .swipeActions(edge: .leading) {
                            Button { place.isPinned = true } label: {
                                Label("Pin", systemImage: "pin.fill")
                            }
                            .tint(.blue)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { modelContext.delete(place) } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }

            Section("Nearby") {
                if isLoadingNearby {
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                } else if nearbyResults.isEmpty {
                    Text("No nearby places found")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(nearbyResults) { result in
                        PlaceRow(
                            iconName: tripSearchIconName(for: result.category),
                            iconColor: tripSearchIconColor(for: result.category),
                            title: result.name ?? "Place",
                            subtitle: result.subtitle,
                            badge: distanceString(to: result.location)
                        ) { selectNearbyResult(result) }
                        .swipeActions(edge: .leading) {
                            Button { pinNearbyResult(result) } label: {
                                Label("Pin", systemImage: "pin.fill")
                            }
                            .tint(.blue)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    // MARK: - Search completions

    private var searchCompletionsList: some View {
        List(locationService.completions) { completion in
            PlaceRow(
                iconName: tripSearchIconName(for: completion.category),
                iconColor: tripSearchIconColor(for: completion.category),
                title: completion.title,
                subtitle: completion.subTitle.isEmpty ? nil : completion.subTitle,
                badge: completion.coordinate.flatMap { distanceString(to: $0) }
            ) {
                Task {
                    if let result = try? await locationService.search(with: "\(completion.title) \(completion.subTitle)").first {
                        applySearchResults([result])
                    }
                }
            }
            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                Button {
                    Task {
                        if let result = try? await locationService.search(with: "\(completion.title) \(completion.subTitle)").first {
                            pinSearchResult(result, name: completion.title, subtitle: completion.subTitle)
                        }
                    }
                } label: {
                    Label("Pin", systemImage: "pin.fill")
                }
                .tint(.blue)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    // MARK: - Helpers

    private func distanceString(to coordinate: CLLocationCoordinate2D) -> String? {
        guard let userCoord = userLocation else { return nil }
        let userCL = CLLocation(latitude: userCoord.latitude, longitude: userCoord.longitude)
        let destCL = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        return DistanceFormat.string(km: userCL.distance(from: destCL) / 1000)
    }

    // MARK: - Actions

    private func applySearchResults(_ results: [SearchResult]) {
        guard let first = results.first else { return }
        if isOriginSearch {
            originSearch = ""
            onSelectOrigin(first)
            focusedField = .destination
        } else {
            onSelectDestination(first)
            dismiss()
        }
    }

    private func selectPlace(_ place: FavoritePlace) {
        let result = SearchResult(
            location: place.coordinate,
            name: place.name,
            subtitle: place.subtitle,
            category: place.category
        )
        if isOriginSearch {
            originSearch = ""
            onSelectOrigin(result)
            focusedField = .destination
        } else {
            onSelectDestination(result)
            dismiss()
        }
    }

    private func selectNearbyResult(_ result: SearchResult) {
        if isOriginSearch {
            originSearch = ""
            onSelectOrigin(result)
            focusedField = .destination
        } else {
            onSelectDestination(result)
            dismiss()
        }
    }

    private func pinNearbyResult(_ result: SearchResult) {
        let all = (try? modelContext.fetch(FetchDescriptor<FavoritePlace>())) ?? []
        if let existing = all.first(where: { $0.isNear(result.location) }) {
            existing.isPinned = true
        } else {
            let place = FavoritePlace(
                name: result.name ?? "Place",
                subtitle: result.subtitle ?? "",
                latitude: result.location.latitude,
                longitude: result.location.longitude,
                categoryRawValue: result.category?.rawValue
            )
            place.isPinned = true
            modelContext.insert(place)
        }
    }

    private func pinSearchResult(_ result: SearchResult, name: String, subtitle: String) {
        let all = (try? modelContext.fetch(FetchDescriptor<FavoritePlace>())) ?? []
        if let existing = all.first(where: { $0.isNear(result.location) }) {
            existing.isPinned = true
        } else {
            let place = FavoritePlace(
                name: result.name ?? name,
                subtitle: result.subtitle ?? subtitle,
                latitude: result.location.latitude,
                longitude: result.location.longitude,
                categoryRawValue: result.category?.rawValue
            )
            place.isPinned = true
            modelContext.insert(place)
        }
    }
}

// MARK: - Shared place row

struct PlaceRow: View {
    let iconName: String
    let iconColor: Color
    let title: String
    let subtitle: String?
    let badge: String?
    var onTap: (() -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: iconName)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(iconColor)
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            if let badge {
                Text(badge)
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(.secondary.opacity(0.12))
                    .clipShape(Capsule())
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { onTap?() }
    }
}

// MARK: - Search icon helpers

private func tripSearchIconName(for category: MKPointOfInterestCategory?) -> String {
    guard let category else { return "mappin" }
    switch category {
    case .restaurant: return "fork.knife"
    case .cafe: return "cup.and.saucer"
    case .bakery: return "birthday.cake"
    case .store: return "bag"
    case .pharmacy: return "cross.case"
    case .school: return "graduationcap"
    case .university: return "building.columns"
    case .hotel: return "bed.double"
    case .atm, .bank: return "building"
    case .hospital: return "cross"
    case .park: return "leaf"
    case .museum: return "paintpalette"
    case .movieTheater: return "film"
    case .gasStation: return "fuelpump"
    case .library: return "books.vertical"
    case .postOffice: return "envelope"
    case .police: return "shield.lefthalf.filled"
    case .fireStation: return "flame"
    case .publicTransport: return "bus"
    case .airport: return "airplane"
    case .parking: return "parkingsign.circle"
    default: return "mappin"
    }
}

private func tripSearchIconColor(for category: MKPointOfInterestCategory?) -> Color {
    guard let category else { return .gray }
    switch category {
    case .restaurant, .cafe, .bakery: return .orange
    case .park: return .green
    case .hospital, .pharmacy: return .red
    case .airport, .publicTransport: return .blue
    case .gasStation: return .yellow
    case .hotel: return .purple
    case .museum, .movieTheater, .library: return .indigo
    case .school, .university: return .teal
    default: return Color.accentColor
    }
}

#Preview {
    TripsView()
}
