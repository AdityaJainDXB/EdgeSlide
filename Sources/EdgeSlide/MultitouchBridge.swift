import Foundation

struct TouchPoint {
    var id: Int32
    var state: Int32
    var x: Float      // 0...1, left to right
    var y: Float      // 0...1, bottom to top
    var size: Float
}

private typealias MTCallback = @convention(c) (UnsafeRawPointer?, UnsafeRawPointer?, Int32, Double, Int32) -> Void
private typealias MTCreateList = @convention(c) () -> Unmanaged<CFArray>?
private typealias MTRegister = @convention(c) (UnsafeRawPointer, MTCallback) -> Void
private typealias MTStart = @convention(c) (UnsafeRawPointer, Int32) -> Void
private typealias MTDims = @convention(c) (UnsafeRawPointer, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>) -> Void
private typealias MTStop = @convention(c) (UnsafeRawPointer) -> Void

// Byte offsets inside one MultitouchSupport contact record (96 bytes per touch).
private let touchStride = 96
private enum Offset {
    static let identifier = 16
    static let state = 20
    static let x = 32
    static let y = 36
    static let size = 48
}

private let frameCallback: MTCallback = { _, data, count, timestamp, _ in
    var points: [TouchPoint] = []
    if let data, count > 0 {
        points.reserveCapacity(Int(count))
        for i in 0..<Int(count) {
            let p = data + i * touchStride
            points.append(TouchPoint(
                id: p.load(fromByteOffset: Offset.identifier, as: Int32.self),
                state: p.load(fromByteOffset: Offset.state, as: Int32.self),
                x: p.load(fromByteOffset: Offset.x, as: Float.self),
                y: p.load(fromByteOffset: Offset.y, as: Float.self),
                size: p.load(fromByteOffset: Offset.size, as: Float.self)))
        }
    }
    MultitouchBridge.shared.deliver(points, timestamp)
}

// Magic Mouse frames come through their own callback so the trackpad path stays as it was.
private let mouseFrameCallback: MTCallback = { _, data, count, timestamp, _ in
    var points: [TouchPoint] = []
    if let data, count > 0, count < 32 {
        for i in 0..<Int(count) {
            let p = data + i * touchStride
            points.append(TouchPoint(
                id: p.load(fromByteOffset: Offset.identifier, as: Int32.self),
                state: p.load(fromByteOffset: Offset.state, as: Int32.self),
                x: p.load(fromByteOffset: Offset.x, as: Float.self),
                y: p.load(fromByteOffset: Offset.y, as: Float.self),
                size: p.load(fromByteOffset: Offset.size, as: Float.self)))
        }
    }
    MultitouchBridge.shared.deliverMouse(points, timestamp)
}

/// Reads raw trackpad touches from the private MultitouchSupport framework.
final class MultitouchBridge {
    static let shared = MultitouchBridge()
    var onFrame: (([TouchPoint], Double) -> Void)?
    var onMouseFrame: (([TouchPoint], Double) -> Void)?

    private var handle: UnsafeMutableRawPointer?
    private var deviceList: CFArray?
    private var devices: [UnsafeRawPointer] = []
    private var mice: [UnsafeRawPointer] = []

    fileprivate func deliver(_ points: [TouchPoint], _ timestamp: Double) {
        DispatchQueue.main.async { [weak self] in self?.onFrame?(points, timestamp) }
    }

    fileprivate func deliverMouse(_ points: [TouchPoint], _ timestamp: Double) {
        DispatchQueue.main.async { [weak self] in self?.onMouseFrame?(points, timestamp) }
    }

    /// Returns the number of multitouch devices that were started.
    @discardableResult
    func start() -> Int {
        stop()
        if handle == nil {
            handle = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)
        }
        guard let handle,
              let createSym = dlsym(handle, "MTDeviceCreateList"),
              let registerSym = dlsym(handle, "MTRegisterContactFrameCallback"),
              let startSym = dlsym(handle, "MTDeviceStart") else { return 0 }

        let create = unsafeBitCast(createSym, to: MTCreateList.self)
        let register = unsafeBitCast(registerSym, to: MTRegister.self)
        let startDevice = unsafeBitCast(startSym, to: MTStart.self)

        guard let list = create()?.takeRetainedValue() else { return 0 }
        deviceList = list
        let dimensions = dlsym(handle, "MTDeviceGetSensorSurfaceDimensions")
            .map { unsafeBitCast($0, to: MTDims.self) }
        for i in 0..<CFArrayGetCount(list) {
            guard let device = CFArrayGetValueAtIndex(list, i) else { continue }
            // Trackpad surfaces are landscape; a Magic Mouse surface is portrait, so skip it.
            if let dimensions {
                var w: Int32 = 0, h: Int32 = 0
                dimensions(device, &w, &h)
                if h >= w {
                    if Settings.shared.useMagicMouse, Entitlements.shared.isPro, MagicMouse.isMouse(device, handle: handle, width: w, height: h) {
                        register(device, mouseFrameCallback)
                        startDevice(device, 0)
                        mice.append(device)
                    }
                    continue
                }
            }
            register(device, frameCallback)
            startDevice(device, 0)
            devices.append(device)
        }
        return devices.count
    }

    func stop() {
        guard let handle else { return }
        if let unregSym = dlsym(handle, "MTUnregisterContactFrameCallback"),
           let stopSym = dlsym(handle, "MTDeviceStop") {
            let unregister = unsafeBitCast(unregSym, to: MTRegister.self)
            let stopDevice = unsafeBitCast(stopSym, to: MTStop.self)
            for device in devices {
                unregister(device, frameCallback)
                stopDevice(device)
            }
            for device in mice {
                unregister(device, mouseFrameCallback)
                stopDevice(device)
            }
        }
        devices.removeAll()
        mice.removeAll()
        deviceList = nil
    }
}
