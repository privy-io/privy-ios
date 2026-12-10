import XCTest
@testable import FactoryKit
@testable import PrivySDK

internal final class NetworkServiceVersionTests: PrivyTestCase {
    internal func testRequestsReportSDKVersionAndRespectWrapperOverride() async throws {
        let previousSettings = PrivyInternal.settings
        defer { PrivyInternal.settings = previousSettings }
        PrivyInternal.settings = nil

        let service = PrivyContainer.shared.networkService()
        let native = try await service.makeRequest(path: "/test", token: nil)
        XCTAssertEqual(native.value(forHTTPHeaderField: "privy-client"), "swift:\(SDKVersion.httpHeader)")

        PrivyInternal.settings = .init(platform: "flutter", sdkVersion: "1.0.0")
        let wrapped = try await service.makeRequest(path: "/test", token: nil)
        XCTAssertEqual(wrapped.value(forHTTPHeaderField: "privy-client"), "flutter-swift:1.0.0")
    }
}
