import Testing
@testable import MK67

@Test func effectPageLayout() {
    let p = Packets.effect(Light(effect: 11, color: RGB(r: 255, g: 0, b: 0), rainbow: true, brightness: 16, speed: 4, direction: 1))
    #expect(p.count == 64)
    #expect(Array(p[0..<16]) == [11, 255, 0, 0, 0, 0, 0, 0, 1, 16, 4, 1, 0, 0, 0xAA, 0x55])
}

@Test func effectPageRoundTrips() {
    let l = Light(effect: 7, color: RGB(r: 255, g: 120, b: 40), brightness: 3, speed: 16)
    let d = Packets.decodeEffect(Packets.effect(l))!
    #expect(d.effect == 7 && d.brightness == 3 && d.speed == 16)
    #expect(abs(Int(d.color.r) - 255) <= 3 && abs(Int(d.color.g) - 120) <= 3 && abs(Int(d.color.b) - 40) <= 8)
    #expect(Packets.decodeEffect([UInt8](repeating: 0, count: 64)) == nil)
}

@Test func ledCorrectionKeepsPrimaries() {
    #expect(RGB(r: 0, g: 0, b: 255).forLED == RGB(r: 0, g: 0, b: 255))
    #expect(RGB.black.forLED == .black)
}

@Test func tables() {
    let paint = Packets.paintTable([121: RGB(r: 255, g: 0, b: 0)])
    #expect(paint.count == 576 && Array(paint[484..<488]) == [121, 255, 0, 0] && paint.suffix(2) == [0xAA, 0x55])
    let keys = Packets.keyTable([55: .key(0xE3), 1: .key(0x35), 20: .media(0x192)])
    #expect(Array(keys[220..<224]) == [2, 8, 0, 0])
    #expect(Array(keys[4..<8]) == [2, 0, 0x35, 0])
    #expect(Array(keys[80..<84]) == [3, 0x92, 0x01, 0])
}

@Test func layoutIsSane() {
    #expect(Layout.keys.count == 66)
    #expect(Set(Layout.keys.map(\.slot)).count == 66)
    #expect(Set(Effect.all.map(\.id)) == Set(1...19))
    for s in Shortcut.all.flatMap(\.items) { for k in s.keys { #expect(Layout.byID[k] != nil, "\(k)") } }
}

/// Matches the caps on the real board: Ctrl, Alt, Win.
@MainActor @Test func macKeysMatchTheCaps() {
    let m = Model(live: false, saved: Model.Saved())
    m.setMacOrder(true)
    #expect(m.saved.base == [92: .key(0xE2), 93: .key(0xE3)] && m.usesMacOrder)
    m.setMacOrder(false)
    #expect(m.saved.base.isEmpty)
}
