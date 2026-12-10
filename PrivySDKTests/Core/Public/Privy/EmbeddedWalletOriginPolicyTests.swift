import XCTest
@testable import PrivySDK

internal final class EmbeddedWalletOriginPolicyTests: XCTestCase {
    internal func testAllowsConfiguredProductionOrigin() throws {
        let url = try XCTUnwrap(URL(string: "https://auth.privy.io/apps/app-id/embedded-wallets"))

        XCTAssertTrue(EmbeddedWalletOriginPolicy.matches(url: url, baseURL: "https://auth.privy.io"))
    }

    internal func testAllowsConfiguredStagingOriginAndPort() {
        XCTAssertTrue(
            EmbeddedWalletOriginPolicy.matches(
                scheme: "https",
                host: "auth.staging.privy.io",
                port: nil,
                baseURL: "https://auth.staging.privy.io"
            )
        )
        XCTAssertFalse(
            EmbeddedWalletOriginPolicy.matches(
                scheme: "https",
                host: "auth.staging.privy.io",
                port: 8443,
                baseURL: "https://auth.staging.privy.io"
            )
        )
    }

    internal func testRejectsUntrustedOriginsAndInsecureSchemes() throws {
        for string in [
            "http://auth.privy.io/apps/app-id/embedded-wallets",
            "https://auth.privy.io.attacker.example/apps/app-id/embedded-wallets",
            "https://attacker.example/apps/app-id/embedded-wallets",
            "https://auth.staging.privy.io/apps/app-id/embedded-wallets",
        ] {
            let url = try XCTUnwrap(URL(string: string))
            XCTAssertFalse(EmbeddedWalletOriginPolicy.matches(url: url, baseURL: "https://auth.privy.io"), string)
        }
    }
}
