import UIKit

struct Battery: Equatable {
    /// 0...1
    var level: Double
    var charging: Bool

    /// nil where the level is unknown, as in the simulator.
    @MainActor static var now: Battery? {
        let d = UIDevice.current
        d.isBatteryMonitoringEnabled = true
        guard d.batteryLevel >= 0 else { return nil }
        return Battery(level: Double(d.batteryLevel), charging: d.batteryState == .charging || d.batteryState == .full)
    }
}
