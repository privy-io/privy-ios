import XCTest
@testable import FactoryKit
@testable import PrivySDK

internal final class WalletSignerServiceTests: PrivyTestCase {
    private static let walletId = "signer-wallet-id"

    private var testAuthManager: TestAuthManager!
    private var testWalletApiRepository: TestWalletApiRepository!

    override internal func setUp() {
        super.setUp()

        let testAuthManager = TestAuthManager()
        testAuthManager.refreshSessionIfNeededResult = .success(.test())
        testAuthManager.refreshUserResult = .success(InternalAuthSession.test().user)
        let testWalletApiRepository = TestWalletApiRepository()
        testWalletApiRepository.getWalletResult = .success(Self.walletResponse())
        testWalletApiRepository.updateWalletResult = .success(Self.walletResponse())

        register(\PrivyContainer.authManager) { testAuthManager }
        register(\PrivyContainer.walletApiRepository) { testWalletApiRepository }

        self.testAuthManager = testAuthManager
        self.testWalletApiRepository = testWalletApiRepository
    }

    // MARK: - addSigners

    internal func testAddSignersMergesNewSignersWithExistingOnes() async throws {
        testWalletApiRepository.getWalletResult = .success(
            Self.walletResponse(signers: [AdditionalSignerResponse(signerId: "kq_existing", overridePolicyIds: ["policy-1"])])
        )
        let service: WalletSignerService = resolve(\PrivyContainer.walletSignerService)

        try await service.addSigners(
            to: Self.wallet(),
            signers: [SignerInput(signerId: "kq_new", policyIds: ["policy-2"])]
        )

        let request = try XCTUnwrap(testWalletApiRepository.updateWalletRequests.first)
        XCTAssertEqual(testWalletApiRepository.updateWalletRequests.count, 1)
        XCTAssertEqual(request.walletId, Self.walletId)
        XCTAssertEqual(request.token, "test-auth-token")
        let signers = try XCTUnwrap(request.params.additionalSigners)
        XCTAssertEqual(signers.map(\.signerId), ["kq_existing", "kq_new"])
        XCTAssertEqual(signers.map(\.overridePolicyIds), [["policy-1"], ["policy-2"]])
    }

    internal func testAddSignersDoesNotDeduplicateRepeatedSignerIds() async throws {
        testWalletApiRepository.getWalletResult = .success(
            Self.walletResponse(signers: [AdditionalSignerResponse(signerId: "kq_a", overridePolicyIds: nil)])
        )
        let service: WalletSignerService = resolve(\PrivyContainer.walletSignerService)

        try await service.addSigners(to: Self.wallet(), signers: [SignerInput(signerId: "kq_a")])

        let signers = try XCTUnwrap(testWalletApiRepository.updateWalletRequests.first?.params.additionalSigners)
        XCTAssertEqual(signers.map(\.signerId), ["kq_a", "kq_a"])
    }

    internal func testAddSignersFailsBeforeAnyRequestForNonTeeWallets() async {
        let service: WalletSignerService = resolve(\PrivyContainer.walletSignerService)

        for wallet in [Self.wallet(recoveryMethod: "user-passcode"), Self.wallet(id: nil)] {
            await XCTAssertThrowsErrorAsync(
                try await service.addSigners(to: wallet, signers: [SignerInput(signerId: "kq_a")])
            ) { error in
                let privyError = error as? PrivyError
                XCTAssertEqual(privyError?.breadcrumbCode, "embeddedWalletFailure.signerError")
            }
        }

        XCTAssertTrue(testWalletApiRepository.getWalletRequests.isEmpty)
    }

    internal func testAddSignersFailsBeforeAnyRequestWhenSignersIsEmpty() async {
        let service: WalletSignerService = resolve(\PrivyContainer.walletSignerService)

        await XCTAssertThrowsErrorAsync(
            try await service.addSigners(to: Self.wallet(), signers: [])
        ) { error in
            let privyError = error as? PrivyError
            XCTAssertEqual(privyError?.breadcrumbCode, "embeddedWalletFailure.signerError")
            XCTAssertTrue(privyError?.localizedDescription.contains("At least one signer") ?? false)
        }

        XCTAssertTrue(testWalletApiRepository.getWalletRequests.isEmpty)
    }

    internal func testAddSignersPropagatesApiFailures() async {
        testWalletApiRepository.updateWalletResult = .failure(URLError(.notConnectedToInternet))
        let service: WalletSignerService = resolve(\PrivyContainer.walletSignerService)

        await XCTAssertThrowsErrorAsync(
            try await service.addSigners(to: Self.wallet(), signers: [SignerInput(signerId: "kq_a")])
        ) { error in
            XCTAssertTrue(error is URLError)
        }
    }

    // MARK: - removeSigner

    internal func testRemoveSignerFiltersOutTheMatchingSigner() async throws {
        testWalletApiRepository.getWalletResult = .success(
            Self.walletResponse(signers: [
                AdditionalSignerResponse(signerId: "kq_keep", overridePolicyIds: nil),
                AdditionalSignerResponse(signerId: "kq_remove", overridePolicyIds: ["policy-1"]),
            ])
        )
        let service: WalletSignerService = resolve(\PrivyContainer.walletSignerService)

        try await service.removeSigner(from: Self.wallet(), signerId: "kq_remove")

        let signers = try XCTUnwrap(testWalletApiRepository.updateWalletRequests.first?.params.additionalSigners)
        XCTAssertEqual(signers.map(\.signerId), ["kq_keep"])
    }

    internal func testRemoveSignerFailsWhenSignerIsNotFound() async {
        testWalletApiRepository.getWalletResult = .success(
            Self.walletResponse(signers: [AdditionalSignerResponse(signerId: "kq_other", overridePolicyIds: nil)])
        )
        let service: WalletSignerService = resolve(\PrivyContainer.walletSignerService)

        await XCTAssertThrowsErrorAsync(
            try await service.removeSigner(from: Self.wallet(), signerId: "kq_missing")
        ) { error in
            let privyError = error as? PrivyError
            XCTAssertEqual(privyError?.breadcrumbCode, "embeddedWalletFailure.signerError")
            XCTAssertTrue(privyError?.localizedDescription.contains("kq_missing") ?? false)
        }

        XCTAssertTrue(testWalletApiRepository.updateWalletRequests.isEmpty)
    }

    internal func testRemoveSignerFailsBeforeAnyRequestForNonTeeWallets() async {
        let service: WalletSignerService = resolve(\PrivyContainer.walletSignerService)

        await XCTAssertThrowsErrorAsync(
            try await service.removeSigner(from: Self.wallet(recoveryMethod: "user-passcode"), signerId: "kq_a")
        ) { error in
            XCTAssertEqual((error as? PrivyError)?.breadcrumbCode, "embeddedWalletFailure.signerError")
        }

        XCTAssertTrue(testWalletApiRepository.getWalletRequests.isEmpty)
    }

    internal func testRemoveSignerPropagatesApiFailures() async {
        testWalletApiRepository.getWalletResult = .failure(URLError(.notConnectedToInternet))
        let service: WalletSignerService = resolve(\PrivyContainer.walletSignerService)

        await XCTAssertThrowsErrorAsync(
            try await service.removeSigner(from: Self.wallet(), signerId: "kq_a")
        ) { error in
            XCTAssertTrue(error is URLError)
        }
    }

    // MARK: - removeAllSigners

    internal func testRemoveAllSignersSendsAnEmptyListWithoutFetchingFirst() async throws {
        let service: WalletSignerService = resolve(\PrivyContainer.walletSignerService)

        try await service.removeAllSigners(from: Self.wallet())

        XCTAssertTrue(testWalletApiRepository.getWalletRequests.isEmpty)
        let request = try XCTUnwrap(testWalletApiRepository.updateWalletRequests.first)
        XCTAssertEqual(request.params.additionalSigners?.isEmpty, true)
    }

    internal func testRemoveAllSignersFailsBeforeAnyRequestForNonTeeWallets() async {
        let service: WalletSignerService = resolve(\PrivyContainer.walletSignerService)

        await XCTAssertThrowsErrorAsync(
            try await service.removeAllSigners(from: Self.wallet(id: nil))
        ) { error in
            XCTAssertEqual((error as? PrivyError)?.breadcrumbCode, "embeddedWalletFailure.signerError")
        }

        XCTAssertTrue(testWalletApiRepository.updateWalletRequests.isEmpty)
    }

    internal func testRemoveAllSignersPropagatesApiFailures() async {
        testWalletApiRepository.updateWalletResult = .failure(URLError(.notConnectedToInternet))
        let service: WalletSignerService = resolve(\PrivyContainer.walletSignerService)

        await XCTAssertThrowsErrorAsync(
            try await service.removeAllSigners(from: Self.wallet())
        ) { error in
            XCTAssertTrue(error is URLError)
        }
    }

    // MARK: - Helpers

    private static func wallet(id: String? = WalletSignerServiceTests.walletId, recoveryMethod: String? = "privy-v2") -> EmbeddedWallet {
        TestEmbeddedWallet(id: id, recoveryMethod: recoveryMethod)
    }

    private static func walletResponse(signers: [AdditionalSignerResponse] = []) -> WalletApiGetResponse {
        WalletApiGetResponse(id: walletId, address: "0x1111111111111111111111111111111111111111", chainType: "ethereum", additionalSigners: signers)
    }
}
