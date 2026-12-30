import SwiftUI

/// Every setting is a row: its name on the left, its control on one shared edge.
struct Row<Content: View, Accessory: View>: View {
    let label: String
    var applies = true
    @ViewBuilder let content: Content
    @ViewBuilder let accessory: Accessory
    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(label).foregroundStyle(.secondary).accessibilityHidden(true)
                accessory
            }
            .frame(width: 88, alignment: .leading)
            content.frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 28)
        .disabled(!applies)
        .opacity(applies ? 1 : 0.3)
    }
}

extension Row where Accessory == EmptyView {
    init(label: String, applies: Bool = true, @ViewBuilder content: () -> Content) {
        self.init(label: label, applies: applies, content: content) { EmptyView() }
    }
}

/// Four labels in a well, with one cap that slides to the chosen one.
struct Tabs: View {
    @Binding var selection: Model.Tab
    @Namespace private var well
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Model.Tab.allCases, id: \.self) { tab in
                let on = tab == selection
                Button { withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { selection = tab } } label: {
                    Text(tab.rawValue).fontWeight(on ? .semibold : .regular)
                        .foregroundStyle(on ? .primary : .secondary)
                        .frame(maxWidth: .infinity).frame(height: 28)
                        .background { if on { CapShape(cap: .plain(scheme), down: false).matchedGeometryEffect(id: "cap", in: well) } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background {
            let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
            shape.fill(.black.opacity(scheme == .dark ? 0.28 : 0.08)
                .shadow(.inner(color: .black.opacity(scheme == .dark ? 0.5 : 0.16), radius: 1.5, y: 1)))
        }
    }
}

/// A low-profile keycap: a face sitting on a slightly darker skirt.
struct CapShape: View {
    struct Look {
        let face: Color, skirt: Color, legend: Color
        static func plain(_ s: ColorScheme) -> Look {
            s == .dark ? Look(face: Color(white: 0.31), skirt: Color(white: 0.17), legend: .white.opacity(0.88))
                       : Look(face: Color(white: 0.995), skirt: Color(white: 0.76), legend: .black.opacity(0.8))
        }
        /// The chosen cap borrows the colors of the real keys, whichever stands out.
        static func chosen(_ s: ColorScheme) -> Look {
            let t = s == .dark ? Finish.Tone.cream : .marked
            return Look(face: t.color, skirt: t.color.mix(with: .black, by: 0.3), legend: t.legend)
        }
    }
    let cap: Look
    let down: Bool

    var body: some View {
        let outer = RoundedRectangle(cornerRadius: 7, style: .continuous)
        outer.fill(cap.skirt)
            .overlay {
                RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                    .fill(LinearGradient(colors: [cap.face.mix(with: .black, by: 0.03), cap.face], startPoint: .top, endPoint: .bottom))
                    .padding(.horizontal, 0.75).padding(.top, 0.5).padding(.bottom, down ? 1 : 3)
            }
            .padding(.top, down ? 2 : 0)
    }
}

/// A regular slider, sized for a fingertip feel. `fill` shows what the setting does.
struct LevelSlider: View {
    let label: String
    let value: Int          // 1...16
    var fill: [Color] = [.secondary.opacity(0.55)]
    let set: (Int) -> Void
    @State private var drags = false
    private static let knob = 20.0, track = 8.0

    var body: some View {
        GeometryReader { geo in
            let travel = geo.size.width - Self.knob
            let x = travel * Double(value - 1) / 15
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.1)).frame(height: Self.track)
                Capsule().fill(LinearGradient(colors: fill, startPoint: .leading, endPoint: .trailing))
                    .frame(width: x + Self.knob / 2 + Self.track / 2, height: Self.track)
                Circle().fill(.white)
                    .strokeBorder(.black.opacity(0.08), lineWidth: 0.5)
                    .shadow(color: .black.opacity(0.28), radius: drags ? 3 : 1.5, y: 1)
                    .frame(width: Self.knob, height: Self.knob)
                    .scaleEffect(drags ? 1.08 : 1)
                    .offset(x: x)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged {
                    drags = true
                    let n = Int(((($0.location.x - Self.knob / 2) / travel) * 15).rounded()) + 1
                    let c = min(16, max(1, n))
                    if c != value { set(c) }
                }
                .onEnded { _ in drags = false })
            .animation(.snappy(duration: 0.15), value: value)
            .animation(.snappy(duration: 0.15), value: drags)
        }
        .accessibilityRepresentation {
            Slider(value: Binding(get: { Double(value) }, set: { set(Int($0.rounded())) }), in: 1...16, step: 1) { Text(label) }
        }
    }
}

/// A named choice in a grid, built like a key. The chosen one stays down and lit.
struct KeyButton: View {
    let name: String
    var selected = false
    var glow: [Color] = []
    let hover: (Bool) -> Void
    let action: () -> Void

    static func columns(_ n: Int) -> [GridItem] { Array(repeating: GridItem(.flexible(), spacing: 6), count: n) }

    var body: some View {
        Button(name, action: action)
            .buttonStyle(KeyStyle(selected: selected, glow: glow))
            .onHover(perform: hover)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct KeyStyle: ButtonStyle {
    let selected: Bool
    let glow: [Color]
    @State private var hovers = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let down = selected || configuration.isPressed
        let look = selected ? CapShape.Look.chosen(scheme) : .plain(scheme)
        configuration.label
            .fontWeight(selected ? .semibold : .regular)
            .foregroundStyle(look.legend)
            .offset(y: down ? 0.5 : -1.5)
            .frame(maxWidth: .infinity).frame(height: 33)
            .background {
                CapShape(cap: look, down: down)
                    .brightness(hovers && !selected ? (scheme == .dark ? 0.05 : -0.03) : 0)
            }
            .background(alignment: .bottom) {
                // Light escapes at the front edge, as it does on the board.
                if selected, !glow.isEmpty {
                    Canvas { ctx, size in
                        let r = CGRect(x: 12, y: 8, width: size.width - 24, height: 9)
                        ctx.addFilter(.blur(radius: 4))
                        ctx.fill(Path(roundedRect: r, cornerRadius: 4.5), with: .linearGradient(
                            Gradient(colors: glow), startPoint: CGPoint(x: r.minX, y: 0), endPoint: CGPoint(x: r.maxX, y: 0)))
                    }
                    .frame(height: 26).padding(.horizontal, -6).offset(y: 11)
                    .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .onHover { hovers = $0 }
            .animation(reduceMotion ? nil : .snappy(duration: 0.12), value: down)
    }
}

/// A few good LED colors, and a spectrum behind the last button for the rest.
struct ColorPicker: View {
    enum Extra { case rainbow, erase }
    let color: RGB?
    let rainbow: Bool
    let extra: Extra
    let pick: (RGB?) -> Void
    @State private var showsSpectrum = false

    private static let swatches: [(String, RGB)] = [
        ("White", .white), ("Red", RGB(r: 240, g: 40, b: 50)), ("Yellow", RGB(r: 255, g: 210, b: 60)),
        ("Green", RGB(r: 50, g: 200, b: 100)), ("Ice", RGB(r: 130, g: 215, b: 255)), ("Blue", RGB(r: 30, g: 100, b: 255)),
        ("Violet", RGB(r: 130, g: 80, b: 255)), ("Rose", RGB(r: 255, g: 90, b: 150)),
    ]
    private static let hues = stride(from: 0.0, through: 1, by: 1 / 12).map { Color(hue: $0, saturation: 0.9, brightness: 1) }

    private var isCustom: Bool {
        guard let color, !rainbow else { return false }
        return !Self.swatches.contains { $0.1 == color }
    }

    var body: some View {
        HStack(spacing: 0) {
            if showsSpectrum {
                Spectrum(color: rainbow ? nil : color) { pick($0) }.padding(.trailing, 14)
            } else {
                Swatch(name: extra == .rainbow ? "Rainbow" : "Eraser", on: extra == .rainbow ? rainbow : color == nil, action: { pick(nil) }) {
                    switch extra {
                    case .rainbow: Circle().fill(AngularGradient(colors: Self.hues, center: .center))
                    case .erase: Circle().strokeBorder(.secondary, lineWidth: 1)
                        .overlay { Rectangle().fill(.secondary).frame(width: 1).rotationEffect(.degrees(45)) }.clipShape(Circle())
                    }
                }
                ForEach(Self.swatches, id: \.0) { name, c in
                    Spacer(minLength: 0)
                    Swatch(name: name, on: !rainbow && color == c, action: { pick(c) }) {
                        Circle().fill(Color(c)).strokeBorder(.primary.opacity(0.15), lineWidth: 0.5)
                    }
                }
                Spacer(minLength: 0)
            }
            Swatch(name: showsSpectrum ? "Show swatches" : "Custom color", on: isCustom && !showsSpectrum, action: { showsSpectrum.toggle() }) {
                Circle().fill(isCustom ? AnyShapeStyle(Color(color!)) : AnyShapeStyle(.quaternary))
                    .overlay {
                        Image(systemName: showsSpectrum ? "xmark" : "slider.horizontal.3").font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(isCustom ? .black : .primary)
                    }
            }
        }
    }
}

private struct Swatch<Content: View>: View {
    let name: String
    let on: Bool
    let action: () -> Void
    @ViewBuilder let content: Content
    var body: some View {
        Button(action: action) {
            content.frame(width: 18, height: 18)
                .overlay { if on { Circle().inset(by: -3).stroke(.primary, lineWidth: 1.5) } }
                .frame(width: 24, height: 24).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(name)
        .accessibilityLabel(name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

private struct Spectrum: View {
    let color: RGB?
    let pick: (RGB) -> Void
    private static let hues = stride(from: 0.0, through: 1, by: 1 / 12).map { Color(hue: $0, saturation: 1, brightness: 1) }
    var body: some View {
        GeometryReader { geo in
            let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
            shape.fill(LinearGradient(colors: Self.hues, startPoint: .leading, endPoint: .trailing))
                .overlay(shape.fill(LinearGradient(colors: [.white.opacity(0), .white], startPoint: .top, endPoint: .bottom)))
                .overlay {
                    if let color {
                        let (h, s) = color.hueSaturation
                        Circle().fill(Color(color)).stroke(.white, lineWidth: 2).shadow(color: .black.opacity(0.4), radius: 1)
                            .frame(width: 10, height: 10)
                            .position(x: min(geo.size.width - 7, max(7, h * geo.size.width)),
                                      y: min(geo.size.height - 7, max(7, (1 - s) * geo.size.height)))
                    }
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged {
                    pick(RGB(hue: min(0.999, max(0, $0.location.x / geo.size.width)),
                             saturation: 1 - min(1, max(0, $0.location.y / geo.size.height))))
                })
        }
        .frame(height: 24)
        .accessibilityHidden(true)
    }
}

/// One key from the board, for use in text.
struct Keycap: View {
    let legend: String
    var tone = Finish.Tone.cream
    var size = 20.0
    var body: some View {
        let r = size * 0.2, long = legend.count > 1
        Text(legend)
            .font(Finish.font(size * (!long ? 0.5 : size < 30 ? 0.42 : legend.count > 5 ? 0.2 : 0.26)))
            .foregroundStyle(tone.legend)
            .padding(.horizontal, size * 0.22).padding(.bottom, size * 0.12)
            .frame(minWidth: size, minHeight: size)
            .background {
                RoundedRectangle(cornerRadius: r, style: .continuous).fill(tone.color.mix(with: .black, by: 0.2))
                    .overlay {
                        RoundedRectangle(cornerRadius: r, style: .continuous).fill(tone.color)
                            .padding(.horizontal, size * 0.08).padding(.top, size * 0.03).padding(.bottom, size * 0.17)
                    }
            }
    }
}
