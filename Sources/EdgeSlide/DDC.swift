import AppKit
import IOKit

/// External-monitor brightness over DDC/CI on Apple silicon, through the private
/// IOAVService calls. Untested without an external display attached.
final class DDC {
    static let shared = DDC()

    private typealias Create = @convention(c) (CFAllocator?, io_service_t) -> Unmanaged<CFTypeRef>?
    private typealias Transfer = @convention(c) (CFTypeRef, UInt32, UInt32, UnsafeMutableRawPointer, UInt32) -> Int32

    private var create: Create?
    private var write: Transfer?
    private var read: Transfer?
    private let queue = DispatchQueue(label: "edgeslide.ddc")
    private var maxValue: [CGDirectDisplayID: Int] = [:]
    private var lastLevel: [CGDirectDisplayID: Float] = [:]

    private let chip: UInt32 = 0x37
    private let dataAddress: UInt32 = 0x51
    private let brightnessCode: UInt8 = 0x10

    init() {
        guard let h = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW) else { return }
        if let c = dlsym(h, "IOAVServiceCreateWithService") { create = unsafeBitCast(c, to: Create.self) }
        if let w = dlsym(h, "IOAVServiceWriteI2C") { write = unsafeBitCast(w, to: Transfer.self) }
        if let r = dlsym(h, "IOAVServiceReadI2C") { read = unsafeBitCast(r, to: Transfer.self) }
    }

    // MARK: Display -> service

    private func externalServices() -> [CFTypeRef] {
        guard let create else { return [] }
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("DCPAVServiceProxy"), &iterator) == KERN_SUCCESS
        else { return [] }
        defer { IOObjectRelease(iterator) }
        var found: [CFTypeRef] = []
        var entry = IOIteratorNext(iterator)
        while entry != 0 {
            let location = IORegistryEntryCreateCFProperty(entry, "Location" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? String
            if location == "External", let svc = create(kCFAllocatorDefault, entry)?.takeRetainedValue() {
                found.append(svc)
            }
            IOObjectRelease(entry)
            entry = IOIteratorNext(iterator)
        }
        return found
    }

    /// Pairs the n-th external display with the n-th external AV service. This ordering is a
    /// heuristic: with two identical monitors it can pick the wrong one.
    private func service(for display: CGDirectDisplayID) -> CFTypeRef? {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var n: UInt32 = 0
        CGGetActiveDisplayList(16, &ids, &n)
        let externals = ids.prefix(Int(n)).filter { CGDisplayIsBuiltin($0) == 0 }
        let services = externalServices()
        guard !services.isEmpty else { return nil }
        let index = externals.firstIndex(of: display) ?? 0
        return services[min(index, services.count - 1)]
    }

    // MARK: DDC/CI

    private func checksum(_ bytes: [UInt8]) -> UInt8 {
        bytes.reduce(UInt8(0x6E) ^ UInt8(dataAddress)) { $0 ^ $1 }
    }

    private func readVCP(_ svc: CFTypeRef) -> (current: Int, max: Int)? {
        guard let write, let read else { return nil }
        var request: [UInt8] = [0x82, 0x01, brightnessCode]
        request.append(checksum(request))
        guard write(svc, chip, dataAddress, &request, UInt32(request.count)) == 0 else { return nil }
        usleep(50_000)
        var reply = [UInt8](repeating: 0, count: 12)
        guard read(svc, chip, 0, &reply, UInt32(reply.count)) == 0 else { return nil }
        // Reply payload: 0x88 0x02 result vcp type max(2) current(2)
        guard let i = (0..<reply.count - 8).first(where: { reply[$0] == 0x88 && reply[$0 + 1] == 0x02 }),
              reply[i + 2] == 0 else { return nil }
        return (Int(reply[i + 7]) << 8 | Int(reply[i + 8]), Int(reply[i + 5]) << 8 | Int(reply[i + 6]))
    }

    func brightness(of display: CGDirectDisplayID) -> Float? {
        guard let svc = service(for: display) else { return nil }
        if let (cur, mx) = queue.sync(execute: { readVCP(svc) }), mx > 0 {
            maxValue[display] = mx
            lastLevel[display] = Float(cur) / Float(mx)
        }
        return lastLevel[display] ?? 0.5   // monitors that refuse reads start from the middle
    }

    func setBrightness(_ level: Float, of display: CGDirectDisplayID) {
        guard let svc = service(for: display), let write else { return }
        lastLevel[display] = level
        let value = Int(level * Float(maxValue[display] ?? 100))
        queue.async { [self] in
            var msg: [UInt8] = [0x84, 0x03, brightnessCode, UInt8(value >> 8 & 0xFF), UInt8(value & 0xFF)]
            msg.append(checksum(msg))
            for _ in 0..<2 {          // DDC is flaky; the standard trick is to send twice
                _ = write(svc, chip, dataAddress, &msg, UInt32(msg.count))
                usleep(10_000)
            }
        }
    }
}
