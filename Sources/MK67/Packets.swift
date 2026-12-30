import Foundation

// Byte layouts for the HFD801 controller. Pure functions, no I/O.
// Every report is 64 bytes. Tables are 576 bytes, sent as nine reports.

struct RGB: Codable, Hashable {
    var r: UInt8, g: UInt8, b: UInt8
    static let black = RGB(r: 0, g: 0, b: 0)
    static let white = RGB(r: 255, g: 255, b: 255)

    /// LEDs respond linearly and blue is far stronger than on a display,
    /// so screen colors are linearized and blue is reduced before sending.
    private static let gamma = 2.2
    private static let blueGain = 0.35

    var forLED: RGB {
        let lin = [r, g, b].map { pow(Double($0) / 255, Self.gamma) }
        let bal = [lin[0], lin[1], lin[2] * Self.blueGain]
        guard let peak = bal.max(), peak > 0 else { return .black }
        let k = lin.max()! / peak * 255
        return RGB(r: UInt8((bal[0] * k).rounded()), g: UInt8((bal[1] * k).rounded()), b: UInt8((bal[2] * k).rounded()))
    }

    var fromLED: RGB {
        let bal = [r, g, b].map { Double($0) / 255 }
        let lin = [bal[0], bal[1], bal[2] / Self.blueGain]
        guard let peak = lin.max(), peak > 0 else { return .black }
        let k = bal.max()! / peak
        let out = lin.map { UInt8((min(1, pow($0 * k, 1 / Self.gamma)) * 255).rounded()) }
        return RGB(r: out[0], g: out[1], b: out[2])
    }
}

struct Light: Codable, Equatable {
    var effect = 1
    var color = RGB.white
    var rainbow = false
    var brightness = 12   // 1...16
    var speed = 9         // 1...16
    var direction = 0     // 0 right, 1 left, 2 up, 3 down
}

enum KeyOutput: Codable, Hashable {
    case key(UInt8)       // HID keyboard usage
    case media(UInt16)    // HID consumer usage

    var bytes: [UInt8] {
        switch self {
        case .key(let u) where (0xE0...0xE7).contains(u): [2, 1 << (u - 0xE0), 0, 0]  // modifiers are a bitmask
        case .key(let u): [2, 0, u, 0]
        case .media(let u): [3, UInt8(u & 0xFF), UInt8(u >> 8), 0]
        }
    }
}

enum Packets {
    static let reportSize = 64
    static let tableSize = 576
    static let paintedEffect = 0x80

    static func command(_ code: UInt8, pages: UInt8 = 0) -> [UInt8] {
        pad([0x04, code, 0, 0, 0, 0, 0, 0, pages])
    }

    static func effect(_ l: Light) -> [UInt8] {
        let c = l.color.forLED
        return effectPage(id: UInt8(l.effect), rgb: c, rainbow: l.rainbow, brightness: l.brightness,
                          speed: l.speed, direction: l.direction)
    }

    static func painted(brightness: Int) -> [UInt8] {
        effectPage(id: UInt8(paintedEffect), rgb: .black, rainbow: true, brightness: brightness, speed: 15, direction: 0)
    }

    static let off = effectPage(id: 0, rgb: .black, rainbow: false, brightness: 1, speed: 1, direction: 0)

    private static func effectPage(id: UInt8, rgb: RGB, rainbow: Bool, brightness: Int, speed: Int, direction: Int) -> [UInt8] {
        pad([id, rgb.r, rgb.g, rgb.b, 0, 0, 0, 0, rainbow ? 1 : 0,
             UInt8(min(16, max(1, brightness))), UInt8(min(16, max(1, speed))), UInt8(min(3, max(0, direction))),
             0, 0, 0xAA, 0x55])
    }

    static func decodeEffect(_ p: [UInt8]) -> Light? {
        guard p.count >= 16, p[14] == 0xAA, p[15] == 0x55 else { return nil }
        return Light(effect: Int(p[0]), color: RGB(r: p[1], g: p[2], b: p[3]).fromLED, rainbow: p[8] != 0,
                     brightness: min(16, max(1, Int(p[9]))), speed: min(16, max(1, Int(p[10]))),
                     direction: min(3, Int(p[11])))
    }

    static func paintTable(_ colors: [Int: RGB]) -> [UInt8] {
        table(colors.mapValues { let c = $0.forLED; return [0, c.r, c.g, c.b] }, stampIndex: true)
    }

    static func keyTable(_ map: [Int: KeyOutput]) -> [UInt8] {
        table(map.mapValues(\.bytes), stampIndex: false)
    }

    private static func table(_ entries: [Int: [UInt8]], stampIndex: Bool) -> [UInt8] {
        var t = [UInt8](repeating: 0, count: tableSize)
        for (slot, bytes) in entries where slot >= 0 && slot * 4 + 4 <= tableSize - 4 {
            t.replaceSubrange(slot * 4 ..< slot * 4 + 4, with: bytes)
            if stampIndex { t[slot * 4] = UInt8(slot) }
        }
        t[tableSize - 2] = 0xAA
        t[tableSize - 1] = 0x55
        return t
    }

    private static func pad(_ b: [UInt8]) -> [UInt8] {
        b + [UInt8](repeating: 0, count: reportSize - b.count)
    }
}
