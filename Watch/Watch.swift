import SwiftUI
import WatchKit
import SolarClockKit

@main struct WatchApp: App {
    var body: some Scene { WindowGroup { Wrist() } }
}

struct Wrist: View {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var phase
    @Environment(\.isLuminanceReduced) private var dim
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var places = false
    @State private var showEvent = false
    @State private var crown = 0.0
    @State private var preview: Moment?
    @State private var changed: Date?
    @FocusState private var focus: Bool

    func reset() { preview = nil; changed = nil }
    var body: some View {
        TimelineView(.periodic(from: .now, by: dim || phase != .active ? 60 : 2)) { tick in
            if let live = store.clock.live(store.place.site, at: store.now(tick.date)) {
                face(preview ?? live, quiet: dim || reduced || tick.cadence > .seconds)
                    .focusable().focused($focus)
                    .digitalCrownRotation($crown, from: -100000, through: 100000, by: 1,
                                          sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: false)
                    .onChange(of: crown) { old, new in
                        guard phase == .active, !places else { return }
                        let m = preview ?? live
                        let h = (m.reading.fractionalHour + (new-old)/12 + 24).truncatingRemainder(dividingBy: 24)
                        if Int(h/6) != m.reading.hour/6 { WKInterfaceDevice.current().play(.click) }
                        preview = m.pinned(h)
                        changed = Date()
                    }
            } else { ProblemView(store: store) }
        }
        .task(id: changed) {
            guard changed != nil else { return }
            do { try await Task.sleep(for: .seconds(8)); reset() } catch {}
        }
        .onAppear { focus = true }
        .onChange(of: phase) { _, p in
            reset()
            if p == .active { store.refresh(); focus = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemClockDidChange)) { _ in store.refresh(); reset() }
        .onOpenURL { _ in places = false; reset(); store.refresh() }
        .sheet(isPresented: $places, onDismiss: { focus = true }) { Places(store: store) }
    }
    func face(_ m: Moment, quiet: Bool) -> some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let fraction = (quiet ? Double(m.reading.hour)+Double(m.reading.minute)/60 : m.reading.fractionalHour)/24
            VStack(spacing: 0) {
                Button { reset(); places = true } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "location")
                        if store.place.example { Text("Example") }
                        else { Text(LocalizedStringKey(store.place.name)) }
                    }
                }.frame(height: h*0.15)
                Canvas { c, s in
                    func point(_ f: Double, _ y: Double = 0) -> CGPoint {
                        CGPoint(x: s.width*(0.07+0.86*f), y: 5+(s.height-12)*pow(2*f-1,2)+y)
                    }
                    var line = Path()
                    for i in 0...96 {
                        let p = point(Double(i)/96)
                        if i == 0 { line.move(to: p) } else { line.addLine(to: p) }
                    }
                    c.stroke(line, with: .color(m.tint.opacity(0.7)), lineWidth: 1)
                    for i in 0...24 {
                        let p = point(Double(i)/24)
                        c.fill(Path(CGRect(x: p.x, y: p.y, width: 1, height: i%6 == 0 ? 6 : 2)), with: .color(m.tint))
                    }
                    let p = point(fraction)
                    c.fill(Path(ellipseIn: CGRect(x: p.x-4, y: p.y-4, width: 8, height: 8)), with: .color(m.tint))
                }.frame(height: h*0.17).accessibilityHidden(true)
                Button { if preview == nil { showEvent.toggle() } } label: {
                    VStack(spacing: 0) {
                        Text(m.digits).font(.system(size: w*0.34, weight: .medium, design: .rounded)).monospacedDigit()
                            .foregroundStyle(Color(red: 1, green: 0.96, blue: 0.87)).accessibilityLabel(Text(m.mode) + Text(" " + m.digits))
                        if preview != nil {
                            Text("Preview") + Text(" · " + store.place.civil(m.date))
                        } else if showEvent {
                            Text(event(m.next.hour)) + Text(" " + store.place.civil(m.next.date) + store.place.offset(m.next.date, from: m.date))
                        } else { Text(m.duration) }
                    }
                }.frame(height: h*0.51)
                if preview != nil { Button("Now") { reset() }.foregroundStyle(m.tint) }
                else { Text(m.mode).foregroundStyle(m.tint) }
            }.frame(width: w, height: h).buttonStyle(.plain).font(.caption2)
                .lineLimit(1).minimumScaleFactor(0.55).opacity(dim ? 0.55 : 1)
        }
    }
}
