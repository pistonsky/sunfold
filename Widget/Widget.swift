import SwiftUI
import WidgetKit
import SolarClockKit
struct Entry: TimelineEntry {
    let slot: Slot
    let place: Place
    var date: Date { slot.date }
}
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(slot: Slot.schedule(Place.sample.site, from: .now)[0], place: .sample)
    }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        if context.isPreview { completion(placeholder(in: context)); return }
        let place = Place.decode(Place.shared?.data(forKey: "place"))
        completion(Entry(slot: Slot.schedule(place?.site, from: .now)[0], place: place ?? .sample))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let place = Place.decode(Place.shared?.data(forKey: "place"))
        let entries = Slot.schedule(place?.site, from: .now).map { Entry(slot: $0, place: place ?? .sample) }
        completion(Timeline(entries: entries, policy: .after(Date().addingTimeInterval(entries.count > 1 ? 86400 : 900))))
    }
}
struct Face: View {
    let entry: Entry
    @Environment(\.widgetFamily) var family
    var body: some View {
        let slot = entry.slot
        Group {
            if let m = slot.moment {
                let symbol = m.cycle.state != .regular ? "arrow.up.and.down" : m.daylight ? "sun.max.fill" : "sun.horizon"
                switch family {
                case .accessoryInline:
                    Label {
                        Text("\(m.reading.hour) → \(slot.endHour)") + Text(" · ") + Text(entry.place.civil(slot.end))
                    } icon: { Image(systemName: symbol) }
                #if os(watchOS)
                case .accessoryCorner:
                    Text("\(m.reading.hour)")
                        .bold().foregroundStyle(m.tint).widgetAccentable()
                        .widgetCurvesContent()
                        .widgetLabel {
                            Text(m.cycle.state == .regular ? event(slot.endHour) : "Until") + Text(" ") + Text(entry.place.civil(slot.end))
                        }
                #else
                case .systemSmall, .systemMedium, .systemLarge:
                    home(m, symbol: symbol)
                #endif
                case .accessoryCircular:
                    VStack(spacing: 0) {
                        Image(systemName: symbol)
                            .foregroundStyle(m.tint).widgetAccentable()
                        Text("\(m.reading.hour)").bold()
                            .accessibilityLabel(Text(m.mode) + Text(" \(m.reading.hour)"))
                    }
                default:
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 4) {
                            Text("\(m.reading.hour) → \(slot.endHour)").bold().widgetAccentable()
                            if m.cycle.state != .regular { Text("Transit time").font(.caption2) }
                            else if entry.place.example { Text("Example").font(.caption2) }
                        }.lineLimit(1).minimumScaleFactor(0.6)
                        HStack(spacing: 3) {
                            Text(m.cycle.state == .regular ? event(slot.endHour) : "Until")
                            Text(entry.place.civil(slot.end))
                        }.font(.caption2).lineLimit(1).minimumScaleFactor(0.55)
                        if !slot.grouped {
                            ProgressView(timerInterval: m.reading.interval, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                                .progressViewStyle(.linear).tint(m.tint)
                        }
                    }
                }
            } else {
                Label("Open Sunfold", systemImage: "sun.max").font(.caption2)
            }
        }.privacySensitive().containerBackground(.black, for: .widget)
            .widgetURL(URL(string: "sunfold://now"))
    }
}
#if os(iOS)
extension Face {
    private func home(_ m: Moment, symbol: String) -> some View {
        let slot = entry.slot
        let small = family == .systemSmall
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: symbol).foregroundStyle(m.tint).widgetAccentable()
                if entry.place.example { Text("Example") }
                else { Text(entry.place.name) }
            }.font(.subheadline.bold())
            Spacer(minLength: 0)
            HStack {
                Text("\(m.reading.hour) → \(slot.endHour)")
                    .font(.system(size: small ? 32 : 42, weight: .semibold, design: .rounded))
                    .foregroundStyle(m.tint)
                if !small {
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text(m.mode)
                        Text(m.duration)
                    }.font(.caption)
                }
            }
            if !slot.grouped {
                ProgressView(timerInterval: m.reading.interval, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                    .tint(m.tint)
            }
            HStack {
                Text(m.cycle.state == .regular ? event(slot.endHour) : "Until")
                Spacer(minLength: 2)
                Text(entry.place.civil(slot.end)).bold()
            }.font(.caption)
            if family == .systemLarge {
                Spacer()
                ForEach([6, 12, 18, 24], id: \.self) { hour in
                    if let date = m.cycle.instant(at: Double(hour)) {
                        Divider()
                        HStack {
                            if m.cycle.state == .regular { Text(event(hour)) }
                            else { Text(String(format: "%02d:00", hour)) }
                            Spacer()
                            Text(entry.place.civil(date) + entry.place.offset(date, from: entry.date))
                                .monospacedDigit()
                        }
                    }
                }
            }
        }
        .lineLimit(1).minimumScaleFactor(0.65)
        .foregroundStyle(.white)
    }
}
#endif
@main struct SunWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Sunfold", provider: Provider()) { Face(entry: $0) }
            .configurationDisplayName("Seasonal hour")
            .description("Follow the current hour of the Sun’s day.")
            #if os(watchOS)
            .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline, .accessoryCorner])
            #else
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryCircular, .accessoryInline])
            #endif
    }
}
