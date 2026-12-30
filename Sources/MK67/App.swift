import SwiftUI

@main
enum Main {
    @MainActor static func main() {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--snapshot"), args.count > i + 1 { Diagnostics.snapshot(to: args[i + 1]); return }
        if let i = args.firstIndex(of: "--selftest"), args.count > i + 1 { Diagnostics.selfTest(log: args[i + 1]); return }
        MK67App.main()
    }
}

struct MK67App: App {
    @State private var model = Model()
    var body: some Scene {
        MenuBarExtra("MK67", systemImage: "keyboard") { RootView(model: model) }
            .menuBarExtraStyle(.window)
    }
}

@MainActor
enum Diagnostics {
    /// Draws every tab to PNG without touching the keyboard.
    static func snapshot(to dir: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        var saved = Model.Saved()
        saved.light.effect = 11
        saved.light.rainbow = true
        for (group, hue) in [("Letters", 0.56), ("Numbers", 0.62), ("Modifiers", 0.74), ("WASD", 0.13), ("Arrows", 0.13)] {
            for k in Layout.groups.first(where: { $0.name == group })?.keys ?? [] { saved.paint[k.slot] = RGB(hue: hue, saturation: 0.8) }
        }
        saved.base = [55: .key(0xE0), 118: .media(0xCD), 121: .key(0x4D)]
        let scenes: [(inout Model.Saved) -> Void] = [
            { _ in },
            { _ in },
            { $0.light = Light(effect: 7, color: RGB(r: 30, g: 100, b: 255)) },
            { $0.isOn = false },
        ]
        for (n, setup) in scenes.enumerated() {
            for tab in Model.Tab.allCases where n < 2 || tab == .effects {
                var saved = saved
                setup(&saved)
                let m = Model(live: false, saved: saved)
                m.tab = tab
                m.selectedKey = "caps"
                if !saved.isOn { m.previewedEffect = Effect.named(18) }  // hovering while the lights are off
                let host = NSHostingView(rootView: RootView(model: m).fixedSize().background(Color(nsColor: .windowBackgroundColor)))
                let w = NSWindow(contentRect: NSRect(origin: .init(x: -5000, y: 0), size: host.fittingSize), styleMask: .borderless, backing: .buffered, defer: false)
                w.appearance = NSAppearance(named: n == 1 ? .aqua : .darkAqua)
                w.contentView = host
                w.orderFront(nil)
                RunLoop.main.run(until: .now + 0.6)
                let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
                host.cacheDisplay(in: host.bounds, to: rep)
                try! rep.representation(using: .png, properties: [:])!
                    .write(to: URL(fileURLWithPath: dir).appending(path: "\(tab.rawValue)-\(n).png"))
                w.orderOut(nil)
            }
        }
    }

    /// Reads the current effect, shows solid green for two seconds, confirms the
    /// keyboard reports it, then puts the original effect back.
    static func selfTest(log path: String) {
        var out = "access \(Board.hasAccess)\nlink \(Board.link())\n"
        func hex(_ p: [UInt8]) -> String { p.prefix(16).map { String(format: "%02x", $0) }.joined(separator: " ") }
        Task {
            do {
                let board = Board()
                if CommandLine.arguments.contains("--read-only") {
                    for r in try await board.dumpReads() { out += hex(r) + "\n" }
                    try? out.write(toFile: path, atomically: true, encoding: .utf8)
                    exit(0)
                }
                let before = try await board.readEffectPage()
                out += "before  \(hex(before))\n"
                // All zeros means no software has saved an effect yet, so finish on what the app shows.
                let blank = before.allSatisfy { $0 == 0 }
                guard blank || Packets.decodeEffect(before) != nil else { throw BoardError.io("unexpected effect page; nothing written") }
                let final = blank ? Packets.effect(Model(live: false).saved.light) : before
                let green = Packets.effect(Light(effect: 1, color: RGB(r: 0, g: 255, b: 0), brightness: 16))
                do {
                    try await board.writeEffectPage(green)
                    let after = try await board.readEffectPage()
                    out += "green   \(hex(after))\nwrite \(after.prefix(16) == green.prefix(16) ? "PASS" : "FAIL")\n"
                    try await Task.sleep(for: .seconds(2))
                } catch { out += "error \(error.localizedDescription)\n" }
                try await board.writeEffectPage(final)
                let restored = try await board.readEffectPage()
                out += "after   \(hex(restored))\nrestore \(restored.prefix(16) == final.prefix(16) ? "PASS" : "FAIL")\n"
            } catch { out += "error \(error.localizedDescription)\n" }
            try? out.write(toFile: path, atomically: true, encoding: .utf8)
            exit(0)
        }
        RunLoop.main.run()
    }
}
