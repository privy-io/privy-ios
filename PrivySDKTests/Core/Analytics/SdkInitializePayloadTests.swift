import XCTest
@testable import PrivySDK

internal final class SdkInitializePayloadTests: XCTestCase {
    internal func testNativeOnlyPayloadIsUnchanged() {
        let payload = sdkInitializePayload(extraProperties: [:], operatingSystem: "ios:26.6.2", xcodeVersion: "1640")

        XCTAssertEqual(payload, ["operatingSystem": "ios:26.6.2", "xcodeVersion": "1640"])
    }

    internal func testXcodeVersionIsOmittedWhenUnavailable() {
        let payload = sdkInitializePayload(extraProperties: [:], operatingSystem: "ios:26.6.2", xcodeVersion: nil)

        XCTAssertEqual(payload, ["operatingSystem": "ios:26.6.2"])
    }

    internal func testWrapperPropertiesAreMergedIn() {
        let payload = sdkInitializePayload(
            extraProperties: ["flutterVersion": "3.44.0", "dartVersion": "3.12.0"],
            operatingSystem: "ios:26.6.2",
            xcodeVersion: "1640"
        )

        XCTAssertEqual(payload, [
            "operatingSystem": "ios:26.6.2",
            "xcodeVersion": "1640",
            "flutterVersion": "3.44.0",
            "dartVersion": "3.12.0",
        ])
    }

    internal func testNativeValuesWinOverWrapperProperties() {
        let payload = sdkInitializePayload(
            extraProperties: ["operatingSystem": "spoofed", "xcodeVersion": "spoofed"],
            operatingSystem: "ios:26.6.2",
            xcodeVersion: "1640"
        )

        XCTAssertEqual(payload, ["operatingSystem": "ios:26.6.2", "xcodeVersion": "1640"])
    }
}
