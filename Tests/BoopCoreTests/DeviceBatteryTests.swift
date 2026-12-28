import XCTest
@testable import BoopCore

final class DeviceBatteryTests: XCTestCase {
    func testReadsConnectedDevices() {
        let data = Data(#"""
        {"SPBluetoothDataType":[{"device_connected":[{"AirPods Pro":{"device_batteryLevelLeft":"80%","device_batteryLevelRight":"72%","device_batteryLevelCase":"5%"}},
        {"Magic Mouse":{"device_batteryLevelMain":"14%"}},{"Speaker":{"device_minorType":"Speaker"}}],"device_not_connected":[{"Old":{"device_batteryLevelMain":"1%"}}]}]}
        """#.utf8)
        let devices = DeviceBattery.parse(data)
        XCTAssertEqual(devices, [.init(name: "AirPods Pro", percent: 72), .init(name: "Magic Mouse", percent: 14)])
        XCTAssertEqual(devices.map(\.symbol), ["headphones", "computermouse"])
        XCTAssertTrue(DeviceBattery.parse(Data("x".utf8)).isEmpty)
    }

    func testLowIsNewsOnlyOnce() {
        let low = [DeviceBattery(name: "Mouse", percent: 14)]
        XCTAssertEqual(DeviceBattery.newlyLow(low, before: []), low)
        XCTAssertEqual(DeviceBattery.newlyLow(low, before: [.init(name: "Mouse", percent: 15)]), [])
    }
}
