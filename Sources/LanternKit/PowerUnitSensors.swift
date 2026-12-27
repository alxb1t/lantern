import Foundation

/// The sensors that macOS keeps among its input devices. On the Macs seen so far they sit on the power unit.
///
/// Apple does not document these functions, so they are looked up at run time: on a macOS without them there
/// are no sensors, and the app starts all the same.
public struct PowerUnitSensors: SensorSource {
    public init() {}

    public func sensors() -> [Sensor] {
        usleep(500_000)
        guard let functions = EventSystemFunctions(),
            let system = functions.create(kCFAllocatorDefault)?.takeRetainedValue()
        else { return [] }
        // The page of Apple's own devices, and on it the temperature sensors.
        let kind = ["PrimaryUsagePage": 0xFF00, "PrimaryUsage": 5] as CFDictionary
        _ = functions.setMatching(system, kind)
        guard let found = functions.copyServices(system)?.takeRetainedValue() else { return [] }

        let temperature: Int64 = 15
        return (found as [AnyObject]).compactMap { service in
            guard
                let name = functions.copyProperty(service, "Product" as CFString)?
                    .takeRetainedValue() as? String,
                let event = functions.copyEvent(service, temperature, 0, 0)?.takeRetainedValue()
            else { return nil }
            // The first field of an event of a kind has the number of the kind in its upper half.
            return Sensor(key: name, degrees: functions.value(event, Int32(temperature) << 16))
        }
    }
}

/// The functions of `IOHIDEventSystemClient` in IOKit, all of them or none.
private struct EventSystemFunctions {
    typealias Create = @convention(c) (CFAllocator?) -> Unmanaged<AnyObject>?
    typealias SetMatching = @convention(c) (AnyObject, CFDictionary) -> Int32
    typealias CopyServices = @convention(c) (AnyObject) -> Unmanaged<CFArray>?
    typealias CopyProperty = @convention(c) (AnyObject, CFString) -> Unmanaged<AnyObject>?
    typealias CopyEvent = @convention(c) (AnyObject, Int64, Int32, Int64) -> Unmanaged<AnyObject>?
    typealias Value = @convention(c) (AnyObject, Int32) -> Double

    let create: Create
    let setMatching: SetMatching
    let copyServices: CopyServices
    let copyProperty: CopyProperty
    let copyEvent: CopyEvent
    let value: Value

    init?() {
        let path = "/System/Library/Frameworks/IOKit.framework/IOKit"
        guard let library = dlopen(path, RTLD_LAZY),
            let create = dlsym(library, "IOHIDEventSystemClientCreate"),
            let setMatching = dlsym(library, "IOHIDEventSystemClientSetMatching"),
            let copyServices = dlsym(library, "IOHIDEventSystemClientCopyServices"),
            let copyProperty = dlsym(library, "IOHIDServiceClientCopyProperty"),
            let copyEvent = dlsym(library, "IOHIDServiceClientCopyEvent"),
            let value = dlsym(library, "IOHIDEventGetFloatValue")
        else { return nil }
        self.create = unsafeBitCast(create, to: Create.self)
        self.setMatching = unsafeBitCast(setMatching, to: SetMatching.self)
        self.copyServices = unsafeBitCast(copyServices, to: CopyServices.self)
        self.copyProperty = unsafeBitCast(copyProperty, to: CopyProperty.self)
        self.copyEvent = unsafeBitCast(copyEvent, to: CopyEvent.self)
        self.value = unsafeBitCast(value, to: Value.self)
    }
}
