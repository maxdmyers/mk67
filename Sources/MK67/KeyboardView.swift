import SwiftUI

/// The board itself. Every tab uses it: it previews effects, takes paint,
/// picks keys to remap, and marks the keys of a shortcut.
struct KeyboardView: View {
    static let width = 448.0
    fileprivate static let inset = 13.0
    fileprivate static let unit = (width - inset * 2) / Layout.columns
    private static let height = unit * Layout.rows + inset * 2

    let model: Model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var animates: Bool {
        !reduceMotion && model.isVisible && model.tab == .effects && shownLight.map { $0.effect != 1 } == true
    }

    /// The effect on the board: the one under the pointer, else the one in use. Nil when off or painted.
    private var shownLight: Light? {
        if let e = model.previewedEffect {
            var l = model.saved.light
            l.effect = e.id
            l.direction = e.axis == .vertical ? 2 : 0
            return l
        }
        return model.saved.isOn && !model.saved.usesPaint ? model.saved.light : nil
    }

    /// Keys drawn in the opposite tone: changed keys, the keys of a shortcut, or a group about to be painted.
    private var marked: Set<String> {
        switch model.tab {
        case .shortcuts: Set(model.shownShortcut?.keys ?? [])
        case .remap: Set(Layout.keys.filter { model.layer[$0.slot] != nil }.map(\.id))
        case .paint: Set(model.previewedGroup?.map(\.id) ?? [])
        case .effects: []
        }
    }

    var body: some View {
        let marked = marked
        let legends = Layout.keys.map { k in (model.tab == .remap ? model.layer[k.slot].map(OutputGroup.legend) : nil) ?? k.legend }
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !animates)) { tl in
            let time = animates ? tl.date.timeIntervalSinceReferenceDate : shownLight.flatMap { Preview.poster[$0.effect] } ?? 0
            Canvas { ctx, _ in draw(ctx, marked, time) }
        }
        .overlay { Legends(text: legends, marked: marked).equatable() }
        // Fixed: the menubar window would collapse a flexible height.
        .frame(width: Self.width, height: Self.height)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { touch($0.location, began: $0.translation == .zero) })
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Keyboard")
        .accessibilityChildren {
            ForEach(Layout.keys) { k in Button(k.name) { press(k) } }
        }
    }

    // MARK: Input

    private func touch(_ p: CGPoint, began: Bool) {
        let x = (p.x - Self.inset) / Self.unit, y = (p.y - Self.inset) / Self.unit
        guard let k = Layout.keys.first(where: { x >= $0.x && x < $0.x + $0.w && y >= $0.y && y < $0.y + 1 }) else { return }
        if model.tab == .paint {
            if began || model.saved.paint[k.slot] != model.brush { model.paint([k]) }
        } else if began { press(k) }
    }

    private func press(_ k: Key) {
        switch model.tab {
        case .paint: model.paint([k])
        case .remap where k.id != "fn": model.selectedKey = k.id
        default: break
        }
    }

    // MARK: Drawing

    private func draw(_ ctx: GraphicsContext, _ marked: Set<String>, _ time: Double) {
        let u = Self.unit, inset = Self.inset
        func rect(_ k: Key, _ top: Double, _ side: Double, _ bottom: Double) -> CGRect {
            CGRect(x: inset + k.x * u + side, y: inset + k.y * u + top, width: k.w * u - side * 2, height: u - top - bottom)
        }
        func rounded(_ r: CGRect, _ radius: Double) -> Path { Path(roundedRect: r, cornerRadius: radius, style: .continuous) }
        func vertical(_ a: Color, _ b: Color, _ r: CGRect) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors: [a, b]), startPoint: CGPoint(x: 0, y: r.minY), endPoint: CGPoint(x: 0, y: r.maxY))
        }

        // White case, with the well cut into it.
        let body = CGRect(x: 0, y: 0, width: Self.width, height: Self.height)
        let well = rounded(body.insetBy(dx: inset - 2, dy: inset - 2), 5)
        ctx.fill(rounded(body, 11), with: vertical(Finish.shell, Finish.shell.mix(with: .black, by: 0.07), body))
        ctx.stroke(rounded(body.insetBy(dx: 0.5, dy: 0.5), 10.5), with: .color(.black.opacity(0.16)), lineWidth: 1)
        ctx.fill(well, with: .color(Finish.plate))

        // Each LED sits under the front edge of its key and spills onto the plate.
        let lit = Layout.keys.map { ($0, glow($0, time)) }
        ctx.drawLayer { layer in
            layer.clip(to: well)
            layer.addFilter(.blur(radius: 2))
            for (k, g) in lit where g.1 > 0.02 { layer.fill(Path(rect(k, 0, 0, -1)), with: .color(g.0.opacity(g.1 * 0.85))) }
            for (k, g) in lit where g.1 > 0.02 {
                let spot = CGRect(x: inset + k.center.x * u - 5, y: inset + (k.y + 1) * u - 3, width: 10, height: 5)
                layer.fill(Path(ellipseIn: spot), with: .color(g.0.mix(with: .white, by: 0.6).opacity(g.1)))
            }
        }

        for (k, g) in lit {
            let tone = marked.contains(k.id) ? Finish.Tone.marked : Finish.tone(k)
            let skirt = rect(k, 1, 1.25, 2.25), face = rect(k, 1.75, 3.5, 6)
            ctx.fill(rounded(skirt, 4), with: vertical(tone.color.mix(with: .black, by: 0.1), tone.color.mix(with: .black, by: 0.26), skirt))
            if g.1 > 0.02 {
                ctx.fill(rounded(skirt, 4), with: .linearGradient(
                    Gradient(colors: [g.0.opacity(0), g.0.opacity(g.1 * 0.5)]),
                    startPoint: CGPoint(x: 0, y: skirt.midY), endPoint: CGPoint(x: 0, y: skirt.maxY)))
            }
            ctx.fill(rounded(face, 4.5), with: vertical(tone.color.mix(with: .black, by: 0.03), tone.color.mix(with: .white, by: 0.08), face))
            if model.tab == .remap, model.selectedKey == k.id {
                ctx.stroke(rounded(skirt, 4), with: .color(.accentColor), lineWidth: 2)
            }
        }

        // Indicator lights between Fn and the arrows.
        let panel = CGRect(x: inset + 12.5 * u + 3, y: inset + 4 * u + 2, width: 0.5 * u - 6, height: u - 5)
        ctx.fill(rounded(panel, 1.5), with: .color(Finish.shell.mix(with: .black, by: 0.25)))
        for dy in [0.28, 0.72] {
            ctx.fill(Path(ellipseIn: CGRect(x: panel.midX - 1, y: panel.minY + panel.height * dy - 1, width: 2, height: 2)),
                     with: .color(.black.opacity(0.45)))
        }

        // Knurled knob, standing proud of the case.
        let r = u * 0.44, c = CGPoint(x: inset + 15.5 * u, y: inset + 0.5 * u)
        func disc(_ r: Double) -> CGRect { CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2) }
        // The case wraps around it: the well stops short of this corner.
        let corner = CGRect(x: inset + 15 * u, y: inset - 3, width: u + 3, height: u + 2.5)
        ctx.fill(Path(roundedRect: corner, cornerRadii: .init(bottomLeading: 5)), with: vertical(Finish.shell, Finish.shell.mix(with: .black, by: 0.07), body))
        ctx.drawLayer { layer in
            layer.addFilter(.shadow(color: .black.opacity(0.4), radius: 2, y: 1.5))
            layer.fill(Path(ellipseIn: disc(r)), with: .color(Finish.knob.mix(with: .black, by: 0.25)))
        }
        var knurl = Path()
        for i in 0..<36 {
            let a = Double(i) / 36 * 2 * .pi
            knurl.move(to: CGPoint(x: c.x + cos(a) * r * 0.84, y: c.y + sin(a) * r * 0.84))
            knurl.addLine(to: CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r))
        }
        ctx.stroke(knurl, with: .color(.white.opacity(0.22)), lineWidth: 0.6)
        ctx.fill(Path(ellipseIn: disc(r * 0.82)), with: vertical(Finish.knob.mix(with: .white, by: 0.14), Finish.knob, disc(r)))
    }

    private func glow(_ k: Key, _ t: Double) -> (Color, Double) {
        switch model.tab {
        case .shortcuts, .remap: return (.clear, 0)
        case .paint: return Preview.painted(k, model.saved.paint)
        case .effects:
            let level = 0.35 + 0.65 * Double(model.saved.light.brightness) / 16
            let (c, i): (Color, Double) = if let l = shownLight { Preview.color(k, l, t) }
                else if model.saved.isOn { Preview.painted(k, model.saved.paint) } else { (.clear, 0) }
            return (c, i * level)
        }
    }
}

/// The colors of the real keyboard. The same in light and dark mode, because it is an object, not a control.
enum Finish {
    enum Tone {
        case cream, warm, cool, marked
        var color: Color {
            switch self {
            case .cream: Color(red: 0.925, green: 0.910, blue: 0.870)
            case .warm: Color(red: 0.715, green: 0.700, blue: 0.675)
            case .cool: Color(red: 0.555, green: 0.565, blue: 0.590)
            case .marked: Finish.navy
            }
        }
        var legend: Color {
            switch self {
            case .cream: Finish.navy
            case .warm, .cool: Color(red: 0.13, green: 0.15, blue: 0.25)
            case .marked: Color(red: 0.96, green: 0.95, blue: 0.92)
            }
        }
    }

    static let shell = Color(red: 0.965, green: 0.960, blue: 0.950)
    static let plate = Color(white: 0.36)
    static let knob = Color(red: 0.29, green: 0.30, blue: 0.32)
    static let navy = Color(red: 0.14, green: 0.17, blue: 0.42)

    static func tone(_ k: Key) -> Tone {
        if k.id.count == 1 { return .cream }
        return ["esc", "enter", "space"].contains(k.id) ? .warm : .cool
    }

    static func font(_ size: Double) -> Font { .custom("Lucida Grande", fixedSize: size) }
}

/// Text is slow to draw, so legends are their own layer and redraw only when they change.
private struct Legends: View, Equatable {
    let text: [String]
    let marked: Set<String>
    var body: some View {
        let unit = KeyboardView.unit, inset = KeyboardView.inset
        Canvas { ctx, _ in
            for (k, legend) in zip(Layout.keys, text) {
                let color = (marked.contains(k.id) ? Finish.Tone.marked : Finish.tone(k)).legend
                let x = inset + k.center.x * unit, y = inset + k.center.y * unit - 2
                func put(_ s: String, _ size: Double, _ dy: Double = 0) {
                    ctx.draw(Text(s).font(Finish.font(size)).foregroundStyle(color), at: CGPoint(x: x, y: y + dy))
                }
                if let shifted = k.shifted, legend == k.legend {
                    put(shifted, 6.5, -4)
                    put(legend, 6.5, 3.5)
                } else {
                    put(legend, "▲▼◀▶".contains(legend) ? 7 : legend.count == 1 ? 10.5 : legend.count > 3 && k.w == 1 ? 5.4 : 6)
                }
            }
        }
    }
}

/// Reports whether the window can be seen, so nothing animates behind a closed menu.
struct VisibilityReader: NSViewRepresentable {
    let changed: (Bool) -> Void
    final class Probe: NSView {
        var changed: ((Bool) -> Void)?
        private var token: NSObjectProtocol?
        override func viewDidMoveToWindow() {
            token.map(NotificationCenter.default.removeObserver)
            guard let window else { token = nil; changed?(false); return }
            token = NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: window, queue: .main) {
                [weak self] n in self?.changed?((n.object as? NSWindow)?.occlusionState.contains(.visible) == true)
            }
        }
    }
    func makeNSView(context: Context) -> Probe { let v = Probe(); v.changed = changed; return v }
    func updateNSView(_ v: Probe, context: Context) { v.changed = changed }
}

/// Approximations of the firmware's effects, good enough to tell them apart.
enum Preview {
    /// The moment each effect is about half lit, which makes the clearest still.
    static let poster: [Int: Double] = Dictionary(uniqueKeysWithValues: Effect.all.map { e in
        let l = Light(effect: e.id)
        let best = stride(from: 0.0, to: 12, by: 0.15).min { a, b in
            func miss(_ t: Double) -> Double {
                abs(0.5 - Layout.keys.reduce(0) { $0 + sample($1, l, t).intensity } / Double(Layout.keys.count))
            }
            return miss(a) < miss(b)
        }
        return (e.id, best ?? 0)
    })

    static func color(_ k: Key, _ l: Light, _ t: Double) -> (Color, Double) {
        let (hue, i) = sample(k, l, t)
        return (hue.map { Color(hue: $0 - floor($0), saturation: 0.85, brightness: 1) } ?? Color(l.color), i)
    }

    static func painted(_ k: Key, _ paint: [Int: RGB]) -> (Color, Double) {
        paint[k.slot].map { (Color($0), 1) } ?? (.white, 0)
    }

    static func noise(_ n: Int) -> Double {
        let s = sin(Double(n) * 127.1 + 311.7) * 43758.5453
        return s - floor(s)
    }

    static func sample(_ k: Key, _ l: Light, _ time: Double) -> (hue: Double?, intensity: Double) {
        let t = time.truncatingRemainder(dividingBy: 10_000) * (0.3 + Double(l.speed) / 9)
        let x = k.center.x, y = k.center.y
        let dx = x - 8, dy = (y - 2.5) * 1.6
        let sign: Double = l.direction == 1 || l.direction == 3 ? 1 : -1
        func band(_ phase: Double) -> Double { 0.5 + 0.5 * cos(phase) }
        /// Pretend keys are being pressed, one per beat.
        func presses(_ shape: (_ from: Key, _ age: Double) -> Double) -> Double {
            let beat = t * 1.2, now = Int(floor(beat))
            return (0..<4).map { n in
                shape(Layout.keys[Int(noise(now - n) * Double(Layout.keys.count))], beat - Double(now - n))
            }.max() ?? 0
        }
        func far(_ a: Key) -> Double { hypot(a.center.x - x, a.center.y - y) }

        var hue = x / 16
        var i = 1.0
        switch l.effect {
        case 2: i = presses { $0.id == k.id ? max(0, 1 - $1 / 3) : 0 }
        case 3: i = 1 - presses { $0.id == k.id ? max(0, 1 - $1 / 3) : 0 }
        case 4: i = pow(band(t * 2 + noise(k.slot) * 6.28), 4); hue = noise(k.slot)
        case 5:
            let drop = (t * 0.7 + noise(Int(x))).truncatingRemainder(dividingBy: 1) * 8
            i = drop >= y ? max(0, 1 - (drop - y) / 3) : 0
        case 6: return (noise(k.slot + Int(t * 1.5 + noise(k.slot)) * 131), 1)
        case 7: i = band(t * 1.6)
        case 8: return (t * 0.12, 1)
        case 9: i = band(hypot(dx, dy) * 0.8 - t * 3); hue = hypot(dx, dy) / 9 - t * 0.2
        case 10: i = band(y * 1.3 + sign * t * -3); hue = y / 5
        case 11: i = l.rainbow ? 1 : band(x * 0.5 + sign * t * 2.5); hue = x / 16 + sign * t * 0.3
        case 12: i = pow(band((atan2(dy, dx) - t * 1.8) / 1), 2); hue = atan2(dy, dx) / 6.283
        case 13: i = presses { max(0, 1 - far($0) / 5) * max(0, 1 - $1) }
        case 14: i = presses { abs($0.center.y - y) < 0.5 ? max(0, 1 - abs(abs($0.center.x - x) - $1 * 7) / 1.5) : 0 }
        case 15: i = presses { max(0, 1 - abs(far($0) - $1 * 5) / 1.3) * max(0, 1 - $1 / 3) }
        case 16:
            let along = Int(y) % 2 == 0 ? x : 16 - x
            i = band((along + floor(y) * 16) * 0.2 + sign * t * 3)
        case 17: i = pow(band(hypot(dx, dy) * 0.45 - t * 4), 3)
        case 18: i = band((x + y) * 0.6 - t * 2.5); hue = (x + y) / 20
        case 19:
            let phase = (t * 0.35).truncatingRemainder(dividingBy: 2)
            i = max(0, 1 - abs(x - (phase < 1 ? phase : 2 - phase) * 16) / 3)
        default: break
        }
        return (l.rainbow ? hue : nil, i)
    }
}
