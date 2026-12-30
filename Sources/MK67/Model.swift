import SwiftUI
import ServiceManagement

@MainActor @Observable
final class Model {
    enum Tab: String, CaseIterable { case effects = "Effects", paint = "Paint", remap = "Remap", shortcuts = "Shortcuts" }

    struct Saved: Codable, Equatable {
        var light = Light()
        var isOn = true
        var usesPaint = false
        var paint: [Int: RGB] = [:]
        var base: [Int: KeyOutput] = [:]
        var fn: [Int: KeyOutput] = [:]
    }

    private(set) var saved: Saved
    private(set) var link = Link.none
    private(set) var hasAccess = true
    private(set) var problem: String?

    var tab = Tab.effects
    var isVisible = true
    var previewedEffect: Effect?    // under the pointer; never sent to the keyboard
    var previewedGroup: [Key]?
    var brush: RGB? = .white   // nil erases
    var selectedKey: String?
    var editsFnLayer = false
    var shownShortcut: Shortcut?

    @ObservationIgnored private let board = Board()
    @ObservationIgnored private var pending: Task<Void, Never>?
    @ObservationIgnored private var paintDirty = false
    @ObservationIgnored private let live: Bool

    init(live: Bool = true, saved preset: Saved? = nil) {
        self.live = live
        saved = preset ?? UserDefaults.standard.data(forKey: "saved").flatMap { try? JSONDecoder().decode(Saved.self, from: $0) } ?? Saved()
        guard live else { link = .cable; return }
        board.watch { [weak self] in Task { await self?.refresh() } }
        Task { await refresh() }
    }

    var ready: Bool { link == .cable && hasAccess }
    var effect: Effect? { saved.usesPaint ? nil : Effect.named(saved.light.effect) }
    /// The light under the chosen effect's key.
    var glow: [Color] {
        if saved.usesPaint || saved.light.rainbow || effect?.color == false {
            return stride(from: 0.0, through: 0.9, by: 0.15).map { Color(hue: $0, saturation: 0.75, brightness: 1) }
        }
        return [Color(saved.light.color)]
    }

    /// Dim to full, in the color the keys are showing.
    var brightnessFill: [Color] {
        let c: Color? = saved.usesPaint || tab == .paint || saved.light.rainbow || saved.light.color == .white || effect?.color == false ? nil : Color(saved.light.color)
        return c.map { [$0.opacity(0.35), $0] } ?? [.secondary.opacity(0.3), .secondary.opacity(0.8)]
    }

    // MARK: Connection

    func refresh() async {
        guard live else { return }
        link = Board.link()
        hasAccess = Board.hasAccess
        guard ready, pending == nil else { return }
        do {
            let page = try await board.readEffectPage()
            problem = nil
            guard pending == nil, page != currentPage, let l = Packets.decodeEffect(page) else { return }
            // Changed by something else since we last wrote it: show what the keyboard says.
            switch l.effect {
            case 0: saved.isOn = false
            case Packets.paintedEffect: saved.isOn = true; saved.usesPaint = true; saved.light.brightness = l.brightness
            default: saved.isOn = true; saved.usesPaint = false; saved.light = l
            }
            persist()
        } catch { report(error) }
    }

    func requestAccess() {
        if !Board.requestAccess(),
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    func relaunch() {
        let c = NSWorkspace.OpenConfiguration()
        c.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: c) { _, _ in
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
    }

    // MARK: Lights

    func setOn(_ on: Bool) { saved.isOn = on; queueLights() }

    func choose(_ e: Effect) {
        saved.light.effect = e.id
        saved.isOn = true
        saved.usesPaint = false
        switch e.axis {
        case .none: saved.light.direction = 0
        case .horizontal: saved.light.direction = min(saved.light.direction, 1)
        case .vertical: saved.light.direction = max(saved.light.direction, 2)
        }
        queueLights()
    }

    func edit(_ change: (inout Light) -> Void) {
        change(&saved.light)
        queueLights()
    }

    func paint(_ keys: [Key]) {
        saved.usesPaint = true
        saved.isOn = true
        for k in keys { saved.paint[k.slot] = brush }
        paintDirty = true
        queueLights(after: 400)
    }

    func showPainting() {
        saved.usesPaint = true
        saved.isOn = true
        paintDirty = true
        queueLights()
    }

    private var currentPage: [UInt8] {
        if !saved.isOn { return Packets.off }
        return saved.usesPaint ? Packets.painted(brightness: saved.light.brightness) : Packets.effect(saved.light)
    }

    /// Dragging a slider sends one write when it settles, not one per pixel.
    private func queueLights(after ms: Int = 150) {
        persist()
        guard live else { return }
        pending?.cancel()
        pending = Task {
            try? await Task.sleep(for: .milliseconds(ms))
            guard !Task.isCancelled else { return }
            pending = nil
            guard ready else { return }
            do {
                if saved.isOn, saved.usesPaint, paintDirty {
                    paintDirty = false
                    try await board.paint(saved.paint, brightness: saved.light.brightness)
                } else {
                    try await board.writeEffectPage(currentPage)
                }
                problem = nil
            } catch { paintDirty = true; report(error) }
        }
    }

    // MARK: Remapping

    var layer: [Int: KeyOutput] { editsFnLayer ? saved.fn : saved.base }

    func remap(_ keyID: String, to output: KeyOutput?) {
        guard let k = Layout.byID[keyID], k.id != "fn" else { return }
        if editsFnLayer { saved.fn[k.slot] = output } else { saved.base[k.slot] = output }
        sendRemaps()
    }

    static let macOrder: [String: UInt8] = ["lalt": 0xE2, "win": 0xE3]
    var usesMacOrder: Bool {
        Self.macOrder.allSatisfy { saved.base[Layout.byID[$0.key]!.slot] == .key($0.value) }
    }
    func setMacOrder(_ on: Bool) {
        for (id, usage) in Self.macOrder { saved.base[Layout.byID[id]!.slot] = on ? .key(usage) : nil }
        sendRemaps()
    }

    func clearRemaps() { saved.base = [:]; saved.fn = [:]; sendRemaps() }

    private func sendRemaps() {
        persist()
        guard live, ready else { return }
        let (base, fn) = (saved.base, saved.fn)
        Task {
            do { try await board.remap(base: base, fn: fn); problem = nil } catch { report(error) }
        }
    }

    func restoreDefaults() {
        saved = Saved(light: Light(effect: 1, color: .white, brightness: 16, speed: 11))
        selectedKey = nil
        sendRemaps()
        queueLights()
    }

    // MARK: Housekeeping

    var opensAtLogin: Bool {
        get { access(keyPath: \.opensAtLogin); return SMAppService.mainApp.status == .enabled }
        set {
            withMutation(keyPath: \.opensAtLogin) {
                do { newValue ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister() } catch { problem = error.localizedDescription }
            }
        }
    }

    private func report(_ error: Error) {
        if case BoardError.notPermitted = error { hasAccess = false } else { problem = error.localizedDescription }
    }

    private func persist() {
        guard live else { return }
        UserDefaults.standard.set(try? JSONEncoder().encode(saved), forKey: "saved")
    }
}

extension Color {
    init(_ c: RGB) { self.init(.sRGB, red: Double(c.r) / 255, green: Double(c.g) / 255, blue: Double(c.b) / 255) }
}

extension RGB {
    init(hue: Double, saturation: Double) {
        let c = NSColor(colorSpace: .sRGB, hue: hue, saturation: saturation, brightness: 1, alpha: 1)
        self.init(r: UInt8(c.redComponent * 255), g: UInt8(c.greenComponent * 255), b: UInt8(c.blueComponent * 255))
    }
    var hueSaturation: (Double, Double) {
        let c = NSColor(srgbRed: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, alpha: 1)
        return (c.hueComponent, c.saturationComponent)
    }
}
