import CoreGraphics

/// One physical key. `slot` is the controller's index for its LED and remap entry.
/// Positions are in key units: a letter key is 1 x 1.
struct Key: Identifiable, Hashable {
    let id: String
    let legend: String
    let name: String
    let slot: Int
    let x: Double, y: Double, w: Double
    /// Printed above the legend on number and symbol keys.
    var shifted: String? { Self.shifted[id] }
    private static let shifted = Dictionary(uniqueKeysWithValues: zip("1234567890-=[]\\;',./".map(String.init), "!@#$%^&*()_+{}|:\"<>?".map(String.init)))
    var center: CGPoint { CGPoint(x: x + w / 2, y: y + 0.5) }
}

enum Layout {
    static let columns = 16.0
    static let rows = 5.0

    static let keys: [Key] = {
        var out: [Key] = []
        func row(_ y: Double, _ x0: Double, _ items: [(String, String, String, Int, Double)]) {
            var x = x0
            for (id, legend, name, slot, w) in items {
                out.append(Key(id: id, legend: legend, name: name, slot: slot, x: x, y: y, w: w))
                x += w
            }
        }
        func run(_ s: String, _ first: Int) -> [(String, String, String, Int, Double)] {
            s.enumerated().map { (String($1), String($1), String($1), first + $0, 1) }
        }
        row(0, 0, [("esc", "ESC", "Esc", 1, 1)] + run("1234567890-=", 20) + [("backspace", "BACKSPACE", "Backspace", 103, 2)])
        row(1, 0, [("tab", "TAB", "Tab", 37, 1.5)] + run("QWERTYUIOP[]", 38)
            + [("\\", "\\", "\\", 67, 1.5), ("del", "DEL", "Delete", 119, 1)])
        row(2, 0, [("caps", "CAPSLOCK", "Caps Lock", 55, 1.75)] + run("ASDFGHJKL;'", 56)
            + [("enter", "ENTER", "Enter", 85, 2.25), ("pgup", "PGUP", "Page Up", 118, 1)])
        row(3, 0, [("lshift", "SHIFT", "Left Shift", 73, 2.25)] + run("ZXCVBNM,./", 74)
            + [("rshift", "SHIFT", "Right Shift", 84, 1.75), ("up", "▲", "Up Arrow", 101, 1), ("pgdn", "PGDN", "Page Down", 121, 1)])
        row(4, 0, [("ctrl", "CTRL", "Control", 91, 1.25), ("lalt", "ALT", "Left Alt", 92, 1.25), ("win", "WIN", "Win", 93, 1.25),
                   ("space", "", "Space", 94, 6.25), ("ralt", "ALT", "Right Alt", 95, 1.25), ("fn", "FN", "Fn", 96, 1.25)])
        row(4, 13, [("left", "◀", "Left Arrow", 99, 1), ("down", "▼", "Down Arrow", 100, 1), ("right", "▶", "Right Arrow", 102, 1)])
        return out
    }()

    /// Handy sets for painting several keys at once.
    static let groups: [(name: String, keys: [Key])] = {
        func pick(_ ids: [String]) -> [Key] { keys.filter { ids.contains($0.id) } }
        let letters = keys.filter { $0.id.count == 1 && $0.id.first!.isLetter }
        return [("All", keys), ("Letters", letters), ("Numbers", keys.filter { $0.id.count == 1 && $0.id.first!.isNumber }),
                ("Modifiers", pick(["tab", "caps", "lshift", "rshift", "ctrl", "win", "lalt", "ralt", "fn"])),
                ("Arrows", pick(["up", "down", "left", "right"])),
                ("WASD", pick(["W", "A", "S", "D"])), ("Home row", pick("ASDFGHJKL;'".map(String.init))),
                ("Left half", keys.filter { $0.center.x < 7.6 }), ("Right half", keys.filter { $0.center.x >= 7.6 }),
                ("Outer keys", keys.filter { $0.id.count > 1 && $0.id != "space" })]
    }()

    static let byID = Dictionary(uniqueKeysWithValues: keys.map { ($0.id, $0) })
}

struct Effect: Identifiable {
    enum Axis { case none, horizontal, vertical }
    let id: Int
    let name: String
    var color = true
    var speed = true
    var axis = Axis.none

    static let all: [Effect] = [
        Effect(id: 1, name: "Solid", speed: false),
        Effect(id: 7, name: "Breathe"),
        Effect(id: 8, name: "Cycle", color: false),
        Effect(id: 11, name: "Wave", axis: .horizontal),
        Effect(id: 10, name: "Scroll", axis: .vertical),
        Effect(id: 16, name: "Flow", axis: .horizontal),
        Effect(id: 18, name: "Tilt"),
        Effect(id: 12, name: "Spin"),
        Effect(id: 9, name: "Outward"),
        Effect(id: 17, name: "Pulse"),
        Effect(id: 19, name: "Shuttle", axis: .horizontal),
        Effect(id: 4, name: "Twinkle"),
        Effect(id: 5, name: "Rain"),
        Effect(id: 6, name: "Confetti", color: false),
        Effect(id: 2, name: "Press on"),
        Effect(id: 3, name: "Press off"),
        Effect(id: 15, name: "Ripple"),
        Effect(id: 13, name: "Explode"),
        Effect(id: 14, name: "Launch"),
    ]
    static func named(_ id: Int) -> Effect? { all.first { $0.id == id } }
}

struct OutputGroup: Identifiable {
    let id: String
    let items: [(name: String, output: KeyOutput)]

    static let all: [OutputGroup] = [
        OutputGroup(id: "Modifiers", items: [
            ("Control", .key(0xE0)), ("Shift", .key(0xE1)), ("Option (Alt)", .key(0xE2)), ("Command (Win)", .key(0xE3)),
            ("Right Control", .key(0xE4)), ("Right Shift", .key(0xE5)), ("Right Option", .key(0xE6)), ("Right Command", .key(0xE7)),
            ("Caps Lock", .key(0x39))]),
        OutputGroup(id: "Navigation", items: [
            ("Escape", .key(0x29)), ("Tab", .key(0x2B)), ("Return", .key(0x28)), ("Space", .key(0x2C)),
            ("Backspace", .key(0x2A)), ("Forward Delete", .key(0x4C)), ("Home", .key(0x4A)), ("End", .key(0x4D)),
            ("Page Up", .key(0x4B)), ("Page Down", .key(0x4E)), ("Up", .key(0x52)), ("Down", .key(0x51)),
            ("Left", .key(0x50)), ("Right", .key(0x4F))]),
        OutputGroup(id: "Media", items: [
            ("Play or pause", .media(0xCD)), ("Next track", .media(0xB5)), ("Previous track", .media(0xB6)),
            ("Volume up", .media(0xE9)), ("Volume down", .media(0xEA)), ("Mute", .media(0xE2))]),
        OutputGroup(id: "Function keys", items: (0..<12).map { ("F\($0 + 1)", .key(UInt8(0x3A + $0))) }
            + (0..<8).map { ("F\($0 + 13)", .key(UInt8(0x68 + $0))) }),
        OutputGroup(id: "Letters", items: "ABCDEFGHIJKLMNOPQRSTUVWXYZ".enumerated().map { (String($1), .key(UInt8(4 + $0))) }),
        OutputGroup(id: "Numbers and symbols", items: "1234567890".enumerated().map { (String($1), .key(UInt8(0x1E + $0))) }
            + [("-", 0x2D), ("=", 0x2E), ("[", 0x2F), ("]", 0x30), ("\\", 0x31), (";", 0x33), ("'", 0x34),
               ("` and ~", 0x35), (",", 0x36), (".", 0x37), ("/", 0x38)].map { ($0.0, .key(UInt8($0.1))) }),
    ]
    static func name(_ o: KeyOutput) -> String {
        all.lazy.flatMap(\.items).first { $0.output == o }?.name ?? "Unknown"
    }

    /// What would be printed on the cap.
    static func legend(_ o: KeyOutput) -> String {
        let n = name(o)
        return (legends[n] ?? n).uppercased()
    }
    private static let legends = [
        "Control": "ctrl", "Shift": "shift", "Option (Alt)": "opt", "Command (Win)": "cmd", "Right Control": "ctrl", "Right Shift": "shift",
        "Right Option": "opt", "Right Command": "cmd", "Caps Lock": "caps", "Escape": "esc", "Tab": "tab", "Return": "enter",
        "Space": "space", "Backspace": "⌫", "Forward Delete": "del", "Home": "home", "End": "end", "Page Up": "pgup",
        "Page Down": "pgdn", "Up": "▲", "Down": "▼", "Left": "◀", "Right": "▶", "Play or pause": "play", "Next track": "next",
        "Previous track": "prev", "Volume up": "vol+", "Volume down": "vol−", "Mute": "mute", "` and ~": "`",
    ]
}

struct Shortcut: Identifiable {
    let name: String
    let keys: [String]     // Layout ids
    var hold = false
    var note: String? = nil
    var id: String { name }

    struct Group: Identifiable { let id: String; let items: [Shortcut] }

    static let all: [Group] = [
        Group(id: "Wireless", items: [
            Shortcut(name: "Switch to Bluetooth 1, 2 or 3", keys: ["fn", "Q", "W", "E"], note: "Tap Fn with Q, W or E"),
            Shortcut(name: "Pair Bluetooth 1, 2 or 3", keys: ["fn", "Q", "W", "E"], hold: true,
                     note: "Hold Fn with Q, W or E for 3 to 5 seconds, then pick “BT Keyboard” on your Mac"),
            Shortcut(name: "Pair the USB dongle", keys: ["fn", "R"], hold: true, note: "Hold 3 to 5 seconds. Some units use Fn 4"),
        ].map { $0 }),
        Group(id: "Mac controls", items: [
            Shortcut(name: "Screen brightness down, up", keys: ["fn", "1", "2"]),
            Shortcut(name: "Mission Control", keys: ["fn", "3"]),
            Shortcut(name: "Launchpad", keys: ["fn", "4"]),
            Shortcut(name: "Previous, play, next", keys: ["fn", "7", "8", "9"]),
            Shortcut(name: "Mute, volume down, up", keys: ["fn", "0", "-", "="]),
        ]),
        Group(id: "Hidden keys", items: [
            Shortcut(name: "Backtick `", keys: ["fn", "esc"]),
            Shortcut(name: "Tilde ~", keys: ["lshift", "esc"]),
            Shortcut(name: "Home", keys: ["fn", "pgup"]),
            Shortcut(name: "End", keys: ["fn", "pgdn"]),
            Shortcut(name: "F13, F14, F15", keys: ["fn", "I", "O", "P"]),
        ]),
        Group(id: "Lights without the cable", items: [
            Shortcut(name: "Next effect", keys: ["fn", "\\"]),
            Shortcut(name: "Brightness down, up", keys: ["fn", "down", "up"]),
            Shortcut(name: "Speed down, up", keys: ["fn", "[", "]"]),
            Shortcut(name: "Change color", keys: ["fn", "right"]),
            Shortcut(name: "Change direction", keys: ["fn", "left"]),
            Shortcut(name: "Light only WASD and arrows", keys: ["fn", "Z"]),
            Shortcut(name: "Light only letters", keys: ["fn", "C"]),
        ]),
        Group(id: "Start over", items: [
            Shortcut(name: "Factory reset", keys: ["fn", "backspace"], hold: true, note: "Hold 3 seconds. Clears everything"),
        ]),
    ]
}
