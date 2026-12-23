import SwiftUI
import SolarClockKit

@main struct Sunfold: App {
    var body: some Scene {
        WindowGroup { PhoneClock().preferredColorScheme(.dark) }
    }
}

struct PhoneClock: View {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var phase
    @State private var places = false
    @State private var details = false
    @State private var speed = false
    @State private var pin: Double?
    @State private var selected: SolarCycle?

    func reset() { pin = nil; selected = nil }
    var body: some View {
        GeometryReader { g in
            TimelineView(.periodic(from: .now, by: phase == .active ? 2 : 60)) { tick in
                if let live = store.clock.live(store.place.site, at: store.now(tick.date)) {
                    let cycle = selected ?? live.cycle
                    let shown = pin.flatMap { hour in cycle.instant(at: hour).flatMap { Moment(cycle, at: $0) } } ?? live
                    ScrollView {
                        VStack(spacing: g.size.height < 700 ? 10 : 18) {
                            header
                            Text(shown.mode).font(.subheadline.weight(.semibold)).foregroundStyle(shown.tint)
                            Dial(m: shown, place: store.place) { hour in
                                selected = cycle
                                pin = hour
                            }.frame(width: min(g.size.width-32, max(260, g.size.height*(pin == nil ? 0.43 : 0.39)), 430))
                            Button { speed.toggle() } label: {
                                Text(speed ? String(format: "%.2f×", shown.reading.speed) : shown.duration)
                                    .font(.headline).foregroundStyle(.white)
                                    .padding(.horizontal, 16).padding(.vertical, 10)
                                    .background(.white.opacity(0.08), in: Capsule())
                            }.accessibilityHint("Switch between speed and duration")
                            HStack(spacing: 5) {
                                Text(event(shown.next.hour))
                                Text(store.place.civil(shown.next.date) + store.place.offset(shown.next.date, from: shown.date))
                                Text("· \(Int((shown.next.date.timeIntervalSince(shown.date)/60).rounded())) min left")
                            }.font(.subheadline).foregroundStyle(shown.tint)
                            if pin == nil {
                                if store.place.example || store.place.fix != nil {
                                    Button(store.place.example ? "Use my location" : "Refresh location") { store.request() }
                                }
                                if let status = store.status { Text(status).font(.footnote) }
                                if let fix = store.place.fix, tick.date.timeIntervalSince(fix) > 86400 {
                                    Text("Saved location may be stale. Refresh to update.").font(.footnote)
                                }
                            }
                            controls(shown)
                        }.padding(.horizontal, 16).padding(.vertical, 12)
                            .frame(maxWidth: .infinity, minHeight: g.size.height)
                    }.scrollBounceBehavior(.basedOnSize)
                        .sheet(isPresented: $details) { info(shown) }
                } else { ProblemView(store: store) }
            }
        }
        .background(LinearGradient(colors: [Color(red: 0.08, green: 0.105, blue: 0.15), .black], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .tint(Color(red: 1, green: 0.8, blue: 0.51))
        .sheet(isPresented: $places) { Places(store: store) }
        .onChange(of: store.place) { reset() }
        .onChange(of: phase) { if phase == .active { store.refresh() } }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in store.refresh() }
        .onOpenURL { _ in reset() }
    }

    var header: some View {
        HStack {
            Button { places = true } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        if store.place.example { Text("Example").foregroundStyle(.secondary) }
                        Text(LocalizedStringKey(store.place.name)).bold()
                    }.foregroundStyle(.white)
                    Text("Choose place").font(.footnote)
                }
            }
            Spacer()
            if pin != nil { Button("Now") { reset() }.buttonStyle(.bordered) }
            Button { details = true } label: {
                Image(systemName: "info.circle").font(.title2).frame(width: 44, height: 44)
            }.accessibilityLabel("Details")
        }
    }

    func controls(_ m: Moment) -> some View {
        let cal = store.place.calendar
        let year = cal.component(.year, from: m.cycle.noon)
        let days = cal.range(of: .day, in: .year, for: m.cycle.noon)?.count ?? 365
        let ordinal = cal.ordinality(of: .day, in: .year, for: m.cycle.noon) ?? 1
        func move(_ day: Int) {
            guard let date = cal.date(byAdding: .day, value: day-ordinal, to: m.cycle.noon),
                  let cycle = try? store.place.site.cycle(containing: date) else { return }
            selected = cycle
            if pin == nil { pin = Double(m.reading.hour) + Double(m.reading.minute)/60 }
        }
        func example(_ month: Int, _ day: Int) {
            if let date = cal.date(from: DateComponents(year: year, month: month, day: day)),
               let n = cal.ordinality(of: .day, in: .year, for: date) { move(n) }
        }
        return VStack(spacing: 8) {
            Button("One hour before sunset") { selected = m.cycle; pin = 17 }
                .buttonStyle(.borderedProminent).disabled(m.cycle.sunset == nil)
            if m.cycle.sunset == nil { Text("No reliable sunrise and sunset pair.").font(.caption) }
            if pin != nil {
                HStack {
                    Text("Preview").bold()
                    Spacer()
                    Text(m.cycle.noon.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, timeZone: cal.timeZone)))
                }
                Slider(value: Binding(get: { Double(ordinal) }, set: { move(Int($0.rounded())) }), in: 1...Double(days), step: 1)
                    .accessibilityLabel("Day of year")
                    .accessibilityValue(store.place.civil(m.cycle.noon, full: true))
                HStack {
                    Button("June 21") { example(6,21) }
                    Spacer()
                    Button("December 22") { example(12,22) }
                }
                if let sunset = m.cycle.sunset, m.next.hour != 18 {
                    Text("Sunset") + Text(" " + store.place.civil(sunset, full: true))
                    if sunset > m.date {
                        Text("· \(Int((sunset.timeIntervalSince(m.date)/60).rounded())) min left")
                    }
                }
            } else {
                Text("Drag the dial to hold an hour and change the season.").foregroundStyle(.secondary)
            }
        }.font(.subheadline).multilineTextAlignment(.center)
    }

    func info(_ m: Moment) -> some View {
        NavigationStack {
            List {
                Section {
                    Text(LocalizedStringKey(store.place.name)).bold()
                    Text(String(format: "%.4f°, %.4f°", store.place.latitude, store.place.longitude))
                    Text(store.place.zoneID)
                    Button("Choose place") { details = false; places = true }
                }
                Section {
                    ForEach(m.cycle.state == .regular ? [0,6,12,18] : [0,12], id: \.self) { hour in
                        VStack(alignment: .leading) {
                            Text(String(format: "%02d:00  ", hour)).monospacedDigit() + Text(event(hour))
                            Text(store.place.civil(m.cycle.instant(at: Double(hour))!, full: true)).foregroundStyle(.secondary)
                        }
                    }
                }
                Section {
                    Text("Each stretch between solar midnight, sunrise, noon and sunset contains six hours. Longer daylight makes each daylight hour longer. The dot shows time, not altitude.")
                    Text("We use the Sun’s center 50 arcminutes below a level sea horizon. Terrain and weather can shift what you see. Without a reliable pair of crossings, transit time divides each half into twelve hours.")
                    Text("Locations stay on your devices. Only the selected place is shared with your paired Watch. No tracking or servers.")
                }
            }.navigationTitle("Details").toolbar { Button("Done") { details = false } }
        }
    }
}
