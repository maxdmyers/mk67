import Foundation
import IOKit.hid

enum BoardError: LocalizedError {
    case notPermitted, notFound, io(String)
    var errorDescription: String? {
        switch self {
        case .notPermitted: "macOS is blocking access to the keyboard."
        case .notFound: "The keyboard isn’t connected by cable."
        case .io(let s): "The keyboard didn’t accept the change (\(s))."
        }
    }
}

enum Link { case none, cable, dongle }

/// Talks to the keyboard. Each transaction runs start to finish on one serial
/// queue and opens its own handle, so unplugging never leaves a stale one.
final class Board: @unchecked Sendable {
    private let queue = DispatchQueue(label: "mk67.board")
    private let watcher = IOHIDManagerCreate(kCFAllocatorDefault, 0)
    private var onChange: (() -> Void)?

    static var hasAccess: Bool { IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted }
    @discardableResult static func requestAccess() -> Bool { IOHIDRequestAccess(kIOHIDRequestTypeListenEvent) }

    // MARK: Presence

    /// 05AC:024F also belongs to a real Apple keyboard, so check more than the ID.
    private static let match = [kIOHIDVendorIDKey: 0x05AC, kIOHIDProductIDKey: 0x024F,
                                kIOHIDPrimaryUsagePageKey: 1, kIOHIDPrimaryUsageKey: 6] as CFDictionary

    private static func string(_ d: IOHIDDevice, _ key: String) -> String {
        IOHIDDeviceGetProperty(d, key as CFString) as? String ?? ""
    }

    private static func isDongle(_ d: IOHIDDevice) -> Bool {
        string(d, kIOHIDProductKey).localizedCaseInsensitiveContains("dongle")
    }

    private static func devices() -> [IOHIDDevice] {
        let m = IOHIDManagerCreate(kCFAllocatorDefault, 0)
        IOHIDManagerSetDeviceMatching(m, match)
        let all = IOHIDManagerCopyDevices(m) as? Set<IOHIDDevice> ?? []
        return all.filter { string($0, kIOHIDManufacturerKey).lowercased().contains("hfd") || isDongle($0) }
    }

    static func link() -> Link {
        let all = devices()
        if all.contains(where: { !isDongle($0) }) { return .cable }
        return all.isEmpty ? .none : .dongle
    }

    func watch(_ handler: @escaping () -> Void) {
        onChange = handler
        let me = Unmanaged.passUnretained(self).toOpaque()
        let cb: IOHIDDeviceCallback = { ctx, _, _, _ in
            let board = Unmanaged<Board>.fromOpaque(ctx!).takeUnretainedValue()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { board.onChange?() }
        }
        IOHIDManagerSetDeviceMatching(watcher, Self.match)
        IOHIDManagerRegisterDeviceMatchingCallback(watcher, cb, me)
        IOHIDManagerRegisterDeviceRemovalCallback(watcher, cb, me)
        IOHIDManagerScheduleWithRunLoop(watcher, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
    }

    // MARK: Operations

    func readEffectPage() async throws -> [UInt8] {
        try await session { s in
            try s.write(Packets.command(0x12, pages: 1))
            var page = try s.read()
            // Sometimes the acknowledgement arrives before the page.
            if page.prefix(4) == [0x04, 0x12, 0x00, 0x01] { page = try s.read() }
            try s.command(0x02)
            return page
        }
    }

    /// Raw replies to the read request, for diagnosing. Changes nothing.
    func dumpReads() async throws -> [[UInt8]] {
        try await session { s in
            var out: [[UInt8]] = []
            for begin in [false, true] {
                if begin { try s.write(Packets.command(0x18)); out.append(try s.read()) }
                try s.write(Packets.command(0x12, pages: 1))
                for _ in 0..<3 { out.append(try s.read()) }
                try s.write(Packets.command(0x02)); out.append(try s.read())
                if begin { try s.write(Packets.command(0xF0)); out.append(try s.read()) }
            }
            return out
        }
    }

    func writeEffectPage(_ page: [UInt8]) async throws {
        try await session { try $0.store(0x13, page) }
    }

    func paint(_ colors: [Int: RGB], brightness: Int) async throws {
        try await session {
            try $0.store(0x23, Packets.paintTable(colors))
            try $0.store(0x13, Packets.painted(brightness: brightness))
        }
    }

    func remap(base: [Int: KeyOutput], fn: [Int: KeyOutput]) async throws {
        try await session {
            try $0.store(0x11, Packets.keyTable(base))
            try $0.store(0x27, Packets.keyTable(fn))
        }
    }

    private func session<T>(_ body: @escaping (Session) throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { done in
            queue.async {
                done.resume(with: Result {
                    guard let d = Self.devices().first(where: { !Self.isDongle($0) }) else { throw BoardError.notFound }
                    let r = IOHIDDeviceOpen(d, 0)
                    if r == kIOReturnNotPermitted { throw BoardError.notPermitted }
                    guard r == kIOReturnSuccess else { throw BoardError.io(hex(r)) }
                    defer { IOHIDDeviceClose(d, 0) }
                    return try body(Session(device: d))
                })
            }
        }
    }
}

private func hex(_ r: IOReturn) -> String { String(UInt32(bitPattern: r), radix: 16) }

private struct Session {
    let device: IOHIDDevice

    func write(_ report: [UInt8]) throws {
        usleep(15_000)  // the controller drops reports sent back to back
        let r = IOHIDDeviceSetReport(device, kIOHIDReportTypeFeature, 0, report, report.count)
        guard r == kIOReturnSuccess else { throw BoardError.io("write \(hex(r))") }
    }

    func read() throws -> [UInt8] {
        usleep(15_000)
        var buf = [UInt8](repeating: 0, count: Packets.reportSize)
        var n = buf.count
        let r = IOHIDDeviceGetReport(device, kIOHIDReportTypeFeature, 0, &buf, &n)
        guard r == kIOReturnSuccess else { throw BoardError.io("read \(hex(r))") }
        return buf
    }

    func command(_ code: UInt8, pages: UInt8 = 0) throws {
        try write(Packets.command(code, pages: pages))
        let reply = try read()
        guard reply[0] == 0x04, reply[1] == code else {
            throw BoardError.io(String(format: "command %02x, reply %02x %02x", code, reply[0], reply[1]))
        }
    }

    /// Begin, announce the pages, send them, commit, apply.
    func store(_ code: UInt8, _ data: [UInt8]) throws {
        try command(0x18)
        do {
            try command(code, pages: UInt8(data.count / Packets.reportSize))
            for i in stride(from: 0, to: data.count, by: Packets.reportSize) {
                try write(Array(data[i ..< i + Packets.reportSize]))
                _ = try read()
            }
            try command(0x02)
        } catch {
            try? command(0xF0)  // never leave a transaction open
            throw error
        }
        try command(0xF0)
    }
}
