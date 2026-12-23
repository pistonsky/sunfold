import CoreLocation
import SolarClockKit
import SwiftUI
import WatchConnectivity
import WidgetKit

final class Store: NSObject, ObservableObject, CLLocationManagerDelegate, WCSessionDelegate {
    @Published private(set) var place: Place
    @Published var status: LocalizedStringKey?
    @Published var following: Bool
    @Published var revision = 0
    let clock = SeasonalClock()
    private let defaults: UserDefaults
    private lazy var manager: CLLocationManager = {
        let m = CLLocationManager()
        m.desiredAccuracy = kCLLocationAccuracyKilometer
        m.delegate = self
        return m
    }()
    private var waiting = false
    private var locating = false
    private var fixed: Date?
    private var demo = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        place = Place.decode(defaults.data(forKey: "place")) ?? .sample
        following = defaults.bool(forKey: "follow")
        super.init()
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        func value(_ key: String) -> String? {
            guard let i = args.firstIndex(of: key), i+1 < args.count else { return nil }
            return args[i+1]
        }
        if let name = value("-demo"), let preset = Place.presets.first(where: { $0.name == name }) {
            place = preset
            place.example = true
            demo = true
        }
        if let text = value("-utc") { fixed = ISO8601DateFormatter().date(from: text) }
        #endif
        if !demo && WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
        refresh()
    }

    func now(_ date: Date) -> Date { fixed ?? date }
    func refresh() {
        clock.invalidate()
        revision += 1
        guard !demo else { return }
        if !following, place.fix != nil, place.zoneID != TimeZone.current.identifier {
            select(Place(name: place.name, latitude: place.latitude, longitude: place.longitude,
                         zoneID: TimeZone.current.identifier, fix: place.fix))
        } else { publish() }
    }

    func select(_ p: Place, follow: Bool = false) {
        waiting = false
        locating = false
        status = nil
        clock.invalidate()
        following = follow
        place = p
        guard !demo else { return }
        defaults.set(follow, forKey: "follow")
        defaults.set(try? JSONEncoder().encode(p), forKey: "place")
        publish()
    }

    private func publish() {
        guard !demo, let data = try? JSONEncoder().encode(place) else { return }
        if let shared = Place.shared, Place.decode(shared.data(forKey: "place")) != place {
            shared.set(data, forKey: "place")
            WidgetCenter.shared.reloadAllTimelines()
        }
        #if os(iOS)
        if WCSession.isSupported(), WCSession.default.activationState == .activated,
           WCSession.default.isPaired, WCSession.default.isWatchAppInstalled {
            try? WCSession.default.updateApplicationContext(["place": data])
        }
        #endif
    }

    func request() {
        waiting = true
        status = "Finding location…"
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        else { locationManagerDidChangeAuthorization(manager) }
    }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard waiting else { return }
        switch manager.authorizationStatus {
        case .notDetermined: return
        case .authorizedAlways, .authorizedWhenInUse:
            waiting = false
            locating = true
            manager.requestLocation()
        default:
            waiting = false
            status = "Allow location in Settings or choose a place."
        }
    }
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard locating else { return }
        locating = false
        guard let l = locations.last, l.horizontalAccuracy >= 0, CLLocationCoordinate2DIsValid(l.coordinate),
              abs(l.timestamp.timeIntervalSinceNow) < 900 else {
            status = "No recent fix. Retry or choose a place."
            return
        }
        select(Place(name: "My location", latitude: l.coordinate.latitude, longitude: l.coordinate.longitude,
                     zoneID: TimeZone.current.identifier, fix: l.timestamp))
    }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard locating else { return }
        locating = false
        status = "Location unavailable. Retry or choose a place."
    }

    func followPhone() {
        if let p = Place.decode(defaults.data(forKey: "phone")) { select(p, follow: true) }
        else {
            following = true
            defaults.set(true, forKey: "follow")
            status = "Waiting for iPhone. Choose a place to use locally."
        }
    }
    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        #if os(iOS)
        DispatchQueue.main.async { self.publish() }
        #else
        self.session(session, didReceiveApplicationContext: session.receivedApplicationContext)
        #endif
    }
    func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
        guard let data = context["place"] as? Data, Place.decode(data) != nil else { return }
        DispatchQueue.main.async {
            self.defaults.set(data, forKey: "phone")
            if self.following { self.followPhone() }
        }
    }
    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    #endif
}

struct Places: View {
    @ObservedObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var lat = ""
    @State private var lon = ""
    @State private var zone = TimeZone.current.identifier
    func number(_ s: String) -> Double? { Double(s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")) }
    var manual: Place? {
        guard let x = number(lat), let y = number(lon), SolarSite(latitude: x, longitude: y) != nil else { return nil }
        return Place(name: "Custom place", latitude: x, longitude: y, zoneID: zone)
    }
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(LocalizedStringKey(store.place.name)).bold()
                    Text(store.place.zoneID).font(.caption)
                    if let fix = store.place.fix {
                        Text("Device time zone")
                        Text(fix, style: .relative)
                        if fix.timeIntervalSinceNow < -86400 { Text("Saved location may be stale. Refresh to update.") }
                    }
                    Button("Use my location") { store.request() }
                    if let status = store.status { Text(status).foregroundStyle(.orange) }
                    #if os(watchOS)
                    if Place.shared == nil { Text("Set up the App Group for complications.").foregroundStyle(.orange) }
                    Button(store.following ? "Following iPhone" : "Follow iPhone") { store.followPhone() }
                    #endif
                }
                Section("Offline places") {
                    ForEach(Place.presets, id: \.self) { p in
                        Button(LocalizedStringKey(p.name)) { store.select(p); dismiss() }
                    }
                }
                #if os(iOS)
                Section("Coordinates") {
                    TextField("Latitude (−90…90)", text: $lat)
                    TextField("Longitude (−180…180)", text: $lon)
                    Picker("Time zone", selection: $zone) {
                        ForEach(TimeZone.knownTimeZoneIdentifiers, id: \.self) { Text($0) }
                    }.pickerStyle(.navigationLink)
                    if let manual {
                        Button("Save place") { store.select(manual); dismiss() }
                    } else if !lat.isEmpty || !lon.isEmpty { Text("Enter valid decimal coordinates.") }
                }
                #endif
            }.navigationTitle("Choose place")
        }
    }
}

struct ProblemView: View {
    @ObservedObject var store: Store
    @State private var places = false
    var body: some View {
        VStack {
            Text(abs(store.place.latitude) == 90 ? "Meridian undefined at the pole." : "Date outside supported range.")
            Button("Choose place") { places = true }
        }.sheet(isPresented: $places) { Places(store: store) }
    }
}
