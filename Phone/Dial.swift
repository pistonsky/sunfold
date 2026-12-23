import SwiftUI
import SolarClockKit

struct Dial: View {
    let m: Moment
    let place: Place
    let set: (Double) -> Void

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let center = w/2
            let radius = w*0.455
            ZStack {
                Canvas { c, _ in
                    func point(_ h: Double, _ r: Double) -> CGPoint {
                        let a = h * .pi/12
                        return CGPoint(x: center - sin(a)*r, y: center + cos(a)*r)
                    }
                    for i in 0..<96 {
                        let hour = Double(i)/4
                        let color: Color = m.cycle.state != .regular ? m.tint : (6..<18).contains(hour) ? .orange : .blue
                        var arc = Path()
                        arc.addArc(center: CGPoint(x: center, y: center), radius: radius,
                                   startAngle: .degrees(hour*15+90), endAngle: .degrees(hour*15+93.76), clockwise: false)
                        c.stroke(arc, with: .color(color.opacity(0.7)), lineWidth: 2)
                        var tick = Path()
                        tick.move(to: point(hour,radius-5))
                        tick.addLine(to: point(hour,radius-(i%4 == 0 ? 17 : 9)))
                        c.stroke(tick, with: .color(.white.opacity(i%4 == 0 ? 0.65 : 0.22)), lineWidth: 1)
                    }
                    for h in [0,6,12,18] {
                        c.draw(Text(String(format: "%02d",h)).font(.system(size: w*0.047, weight: .medium)).foregroundColor(.secondary),
                               at: point(Double(h), radius-32))
                    }
                    let p = point(m.reading.fractionalHour, radius)
                    c.drawLayer { layer in
                        layer.addFilter(.shadow(color: m.tint, radius: 9))
                        layer.fill(Path(ellipseIn: CGRect(x: p.x-9,y: p.y-9,width: 18,height: 18)), with: .color(m.tint))
                    }
                }
                VStack(spacing: 3) {
                    Text(m.digits).font(.system(size: w*0.178, weight: .medium, design: .rounded)).monospacedDigit()
                        .foregroundStyle(Color(red: 1, green: 0.96, blue: 0.88))
                    Text(place.civil(m.date) + place.offset(m.date, from: m.cycle.noon)).font(.headline).foregroundStyle(.secondary)
                }
            }.contentShape(Circle())
                .gesture(DragGesture(minimumDistance: 4).onChanged { value in
                    let x = value.location.x-center, y = value.location.y-center
                    guard hypot(x,y) > radius*0.45 else { return }
                    let minute = Int((atan2(-x,y)*720 / .pi + 1440).rounded()) % 1440
                    set(Double(minute)/60)
                })
        }.aspectRatio(1, contentMode: .fit)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(m.mode))
            .accessibilityValue(m.digits + " · " + place.civil(m.date, full: true))
            .accessibilityAdjustableAction { direction in
                let minute = m.reading.hour*60+m.reading.minute
                set(Double((minute + (direction == .increment ? 1 : 1439))%1440)/60)
            }
    }
}
