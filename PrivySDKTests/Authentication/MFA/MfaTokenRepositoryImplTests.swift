import XCTest
@testable import FactoryKit
@testable import PrivySDK

/// The iframe only holds an MFA token for on-device wallets, so `delete()` must decide whether to
/// clear it from all of the user's embedded wallets rather than from the index-0 wallet. TEE users can
/// have wallets at any index, or none at index 0.
internal final class MfaTokenRepositoryImplTests: PrivyTestCase {
    private var testAuthManager: TestAuthManager!
    private var testWebviewHandler: TestWebviewHandler!
    private var mfaTokenRepository: MfaTokenRepository!

    override internal func setUp() {
        super.setUp()
        let testAuthManager = TestAuthManager()
        let testWebviewHandler = TestWebviewHandler()
        let storageAdapter = InMemoryStorageAdapter()
        register(\PrivyContainer.authManager) { testAuthManager }
        register(\PrivyContainer.webViewHandler) { testWebviewHandler }
        register(\PrivyContainer.storageAdapter) { storageAdapter }
        testWebviewHandler.clearMfaResult = .failure(PrivyError(.embeddedWalletFailure(reason: .noWalletAvailable)))
        self.testAuthManager = testAuthManager
        self.testWebviewHandler = testWebviewHandler
        self.mfaTokenRepository = resolve(\PrivyContainer.mfaTokenRepository)
    }

    internal func testDeleteSkipsTheIframeForTeeUsersWithoutAnIndexZeroWallet() async throws {
        testAuthManager.ensureAuthenticatedResult = .success(
            .test(linkedAccounts: [
                .embeddedEthereumWallet(.test(id: "ethereum-wallet-1", hdWalletIndex: 1)),
                .embeddedSolanaWallet(.test(id: "solana-wallet-3", hdWalletIndex: 3)),
            ])
        )
        try await mfaTokenRepository.save(mfaToken: "mfa-token")

        await mfaTokenRepository.delete()

        let storedToken = await mfaTokenRepository.retrieve()
        XCTAssertNil(storedToken)
        XCTAssertTrue(testWebviewHandler.clearMfaRequests.isEmpty)
    }

    internal func testDeleteClearsTheIframeForOnDeviceWalletsAtAnyIndex() async {
        testAuthManager.ensureAuthenticatedResult = .success(
            .test(
                userId: "on-device-user",
                linkedAccounts: [.embeddedEthereumWallet(.test(id: nil, hdWalletIndex: 1))]
            )
        )

        await mfaTokenRepository.delete()

        XCTAssertEqual(testWebviewHandler.clearMfaRequests.map { $0.userId }, ["on-device-user"])
    }
}

/// In-memory `StorageAdapter`, so the tests don't touch the keychain.
private actor InMemoryStorageAdapter: StorageAdapter {
    private var values: [String: Data] = [:]

    internal func createOrUpdate(key: String, data: Data) async throws {
        values[key] = data
    }

    internal func get(key: String) async -> Data? {
        values[key]
    }

    internal func delete(key: String) async {
        values[key] = nil
    }
}
