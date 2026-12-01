import XCTest
@testable import FactoryKit
@testable import PrivySDK

internal final class WalletTransferServiceTests: PrivyTestCase {
    private static let walletId = "transfer-wallet-id"
    private static let recipient = "0x1234567890abcdef1234567890abcdef12345678"

    private var testAuthManager: TestAuthManager!
    private var testWalletApiRepository: TestWalletApiRepository!
    private var testBreadcrumbEmitter: TestBreadcrumbEmitter!

    override internal func setUp() {
        super.setUp()

        let testAuthManager = TestAuthManager()
        testAuthManager.refreshSessionIfNeededResult = .success(.test())
        let testWalletApiRepository = TestWalletApiRepository()
        testWalletApiRepository.transferResult = .success(Self.response())
        let testBreadcrumbEmitter = TestBreadcrumbEmitter()

        register(\PrivyContainer.authManager) { testAuthManager }
        register(\PrivyContainer.walletApiRepository) { testWalletApiRepository }
        register(\PrivyContainer.breadcrumbEmitter) { testBreadcrumbEmitter }

        self.testAuthManager = testAuthManager
        self.testWalletApiRepository = testWalletApiRepository
        self.testBreadcrumbEmitter = testBreadcrumbEmitter
    }

    // MARK: - Success

    internal func testSameChainTransferSendsANamedAssetAndMapsTheAction() async throws {
        let service: WalletTransferService = resolve(\PrivyContainer.walletTransferService)
        let params = TransferParams(
            amount: "1.5",
            asset: .named("usdc"),
            chain: .base,
            destination: TransferDestination(address: Self.recipient)
        )

        let action = try await service.transfer(from: Self.wallet(), params: params)

        let request = try XCTUnwrap(testWalletApiRepository.transferRequests.first)
        XCTAssertEqual(testWalletApiRepository.transferRequests.count, 1)
        XCTAssertEqual(request.walletId, Self.walletId)
        XCTAssertEqual(request.token, "test-auth-token")
        XCTAssertEqual(request.params.amount, "1.5")
        XCTAssertEqual(request.params.source.asset, "usdc")
        XCTAssertNil(request.params.source.assetAddress)
        XCTAssertEqual(request.params.source.chain, "base")
        XCTAssertEqual(request.params.destination.address, Self.recipient)
        XCTAssertNil(request.params.destination.chain)
        XCTAssertNil(request.params.amountType)

        XCTAssertEqual(action.id, "action-id")
        XCTAssertEqual(action.walletId, Self.walletId)
        XCTAssertEqual(action.source.chain, "base")
        XCTAssertEqual(action.destination.address, Self.recipient)
    }

    internal func testCustomTokenSendsTheAssetAddress() async throws {
        let service: WalletTransferService = resolve(\PrivyContainer.walletTransferService)
        let params = TransferParams(
            amount: "1.5",
            asset: .custom(address: "0xToken"),
            chain: .base,
            destination: TransferDestination(address: Self.recipient)
        )

        _ = try await service.transfer(from: Self.wallet(), params: params)

        let source = try XCTUnwrap(testWalletApiRepository.transferRequests.first).params.source
        XCTAssertNil(source.asset)
        XCTAssertEqual(source.assetAddress, "0xToken")
    }

    internal func testCrossChainTransferSendsTheDestinationAndOptionalFields() async throws {
        let service: WalletTransferService = resolve(\PrivyContainer.walletTransferService)
        let params = TransferParams(
            amount: "1.5",
            asset: .named("usdc"),
            chain: .base,
            destination: TransferDestination(address: Self.recipient, chain: .arbitrum),
            amountType: .exactOutput,
            slippageBps: 50,
            referenceId: "ref-1"
        )

        _ = try await service.transfer(from: Self.wallet(), params: params)

        let request = try XCTUnwrap(testWalletApiRepository.transferRequests.first).params
        XCTAssertEqual(request.destination.chain, "arbitrum")
        XCTAssertEqual(request.amountType, "exact_output")
        XCTAssertEqual(request.slippageBps, 50)
        XCTAssertEqual(request.referenceId, "ref-1")
    }

    internal func testRequestBodyOmitsUnsetFields() throws {
        let params = TransferParams(
            amount: "1.5",
            asset: .named("usdc"),
            chain: .base,
            destination: TransferDestination(address: Self.recipient)
        )

        let json = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(params.toApiRequest())) as? [String: Any]
        )

        XCTAssertEqual(Set(json.keys), ["amount", "source", "destination"])
        let source = try XCTUnwrap(json["source"] as? [String: Any])
        XCTAssertEqual(Set(source.keys), ["asset", "chain"])
        let destination = try XCTUnwrap(json["destination"] as? [String: Any])
        XCTAssertEqual(Set(destination.keys), ["address"])
    }

    internal func testMapsResponseFeesGasAndUnrecognizedValues() async throws {
        testWalletApiRepository.transferResult = .success(
            Self.response(
                status: "something_new",
                amountType: "something_new",
                failureMessage: "nope",
                fees: [
                    .init(type: "relayer", amount: "0.01", recipient: nil),
                    .init(type: "something_new", amount: "0.02", recipient: "0xFee"),
                ],
                gas: .init(baseAmount: "21000", amount: "0.0001", gasAsset: "ETH")
            )
        )
        let service: WalletTransferService = resolve(\PrivyContainer.walletTransferService)
        let params = TransferParams(
            amount: "1.5",
            asset: .named("usdc"),
            chain: .base,
            destination: TransferDestination(address: Self.recipient)
        )

        let action = try await service.transfer(from: Self.wallet(), params: params)

        guard case .unknown("something_new") = action.status else { return XCTFail("Unexpected status \(action.status)") }
        XCTAssertNil(action.amountType)
        XCTAssertEqual(action.failureMessage, "nope")
        let fees = try XCTUnwrap(action.fees)
        guard case .relayer = fees[0].type, case .unknown("something_new") = fees[1].type else {
            return XCTFail("Unexpected fee types \(fees.map(\.type))")
        }
        XCTAssertEqual(fees[1].recipient, "0xFee")
        XCTAssertEqual(action.gas?.baseAmount, "21000")
        XCTAssertEqual(action.gas?.gasAsset, "ETH")
        XCTAssertNil(action.estimatedFees)
        XCTAssertEqual(testBreadcrumbEmitter.emitted.last?.data["status"], "unknown")
    }

    // MARK: - Breadcrumbs

    internal func testSameChainTransferLogsTheSourceChainAsTheDestinationChain() async throws {
        let service: WalletTransferService = resolve(\PrivyContainer.walletTransferService)
        let params = TransferParams(
            amount: "1.5",
            asset: .named("usdc"),
            chain: .base,
            destination: TransferDestination(address: Self.recipient)
        )

        _ = try await service.transfer(from: Self.wallet(), params: params)

        XCTAssertEqual(testBreadcrumbEmitter.emitted.map(\.event), ["wallet.transfer.started", "wallet.transfer.completed"])
        XCTAssertEqual(
            testBreadcrumbEmitter.emitted.map(\.data),
            [
                ["chain": "base", "destination-chain": "base"],
                ["chain": "base", "destination-chain": "base", "status": "pending"],
            ]
        )
    }

    internal func testExplicitDestinationOnTheSourceChainIsLoggedAsThatChain() async throws {
        let service: WalletTransferService = resolve(\PrivyContainer.walletTransferService)
        let params = TransferParams(
            amount: "1.5",
            asset: .named("usdc"),
            chain: .base,
            destination: TransferDestination(address: Self.recipient, asset: "usdc", chain: .base)
        )

        _ = try await service.transfer(from: Self.wallet(), params: params)

        XCTAssertEqual(testBreadcrumbEmitter.emitted.first?.data, ["chain": "base", "destination-chain": "base"])
    }

    internal func testCrossChainTransferLogsTheDestinationChain() async throws {
        let service: WalletTransferService = resolve(\PrivyContainer.walletTransferService)
        let params = TransferParams(
            amount: "1.5",
            asset: .named("usdc"),
            chain: .base,
            destination: TransferDestination(address: Self.recipient, chain: .arbitrum),
            amountType: .exactOutput
        )

        _ = try await service.transfer(from: Self.wallet(), params: params)

        XCTAssertEqual(
            testBreadcrumbEmitter.emitted.map(\.data),
            [
                ["chain": "base", "destination-chain": "arbitrum"],
                ["chain": "base", "destination-chain": "arbitrum", "status": "pending"],
            ]
        )
    }

    internal func testApiFailureIsWrappedAndReportedInBreadcrumbs() async {
        testWalletApiRepository.transferResult = .failure(URLError(.notConnectedToInternet))
        let service: WalletTransferService = resolve(\PrivyContainer.walletTransferService)
        let params = TransferParams(
            amount: "1.5",
            asset: .named("usdc"),
            chain: .base,
            destination: TransferDestination(address: Self.recipient)
        )

        await XCTAssertThrowsErrorAsync(
            try await service.transfer(from: Self.wallet(), params: params)
        ) { error in
            XCTAssertEqual((error as? PrivyError)?.breadcrumbCode, "embeddedWalletFailure.transferError")
        }

        XCTAssertEqual(testBreadcrumbEmitter.emitted.map(\.event), ["wallet.transfer.started", "wallet.transfer.failed"])
        XCTAssertEqual(testBreadcrumbEmitter.emitted.last?.data["error"], "embeddedWalletFailure.transferError")
        XCTAssertEqual(testBreadcrumbEmitter.emitted.last?.data["destination-chain"], "base")
    }

    internal func testBreadcrumbsNeverContainAmountsAddressesOrReferenceIds() async throws {
        let service: WalletTransferService = resolve(\PrivyContainer.walletTransferService)
        let params = TransferParams(
            amount: "1.5",
            asset: .named("usdc"),
            chain: .base,
            destination: TransferDestination(address: Self.recipient),
            referenceId: "secret-reference"
        )

        _ = try await service.transfer(from: Self.wallet(), params: params)

        let values = testBreadcrumbEmitter.emitted.flatMap { $0.data.values }
        for sensitive in ["1.5", Self.recipient, "secret-reference", Self.walletId] {
            XCTAssertFalse(values.contains { $0.contains(sensitive) }, "Breadcrumb leaked \(sensitive)")
        }
    }

    // MARK: - Wallet guard

    internal func testOnDeviceWalletFailsBeforeAnyRequest() async {
        let service: WalletTransferService = resolve(\PrivyContainer.walletTransferService)

        await assertTransferFails(service, wallet: Self.wallet(recoveryMethod: "user-passcode"))
    }

    internal func testWalletWithoutAnIdFailsBeforeAnyRequest() async {
        let service: WalletTransferService = resolve(\PrivyContainer.walletTransferService)

        await assertTransferFails(service, wallet: Self.wallet(id: nil))
    }

    // MARK: - Get transfer action

    internal func testGetTransferActionFetchesForTheWalletWithTheUsersTokenAndMapsTheAction() async throws {
        testWalletApiRepository.getActionResult = .success(.transfer(Self.response(status: "succeeded")))
        let service: WalletTransferService = resolve(\PrivyContainer.walletTransferService)

        let action = try await service.getTransferAction(from: Self.wallet(), actionId: "action-id")

        let request = try XCTUnwrap(testWalletApiRepository.getActionRequests.first)
        XCTAssertEqual(testWalletApiRepository.getActionRequests.count, 1)
        XCTAssertEqual(request.walletId, Self.walletId)
        XCTAssertEqual(request.actionId, "action-id")
        XCTAssertEqual(request.token, "test-auth-token")
        XCTAssertEqual(action.id, "action-id")
        guard case .succeeded = action.status else { return XCTFail("Unexpected status \(action.status)") }
        XCTAssertTrue(action.status.isTerminal)
        XCTAssertEqual(testBreadcrumbEmitter.emitted.map(\.event), ["wallet.transfer.status.fetched"])
        XCTAssertEqual(testBreadcrumbEmitter.emitted.map(\.data), [["status": "succeeded"]])
    }

    internal func testOnlyFinishedStatusesAreTerminal() {
        XCTAssertFalse(TransferStatus.pending.isTerminal)
        XCTAssertFalse(TransferStatus.unknown("something_new").isTerminal)
        XCTAssertTrue(TransferStatus.succeeded.isTerminal)
        XCTAssertTrue(TransferStatus.rejected.isTerminal)
        XCTAssertTrue(TransferStatus.failed.isTerminal)
    }

    internal func testGetTransferActionAcceptsAResponseWithoutAType() async throws {
        testWalletApiRepository.getActionResult = .success(.transfer(Self.response(type: nil)))
        let service: WalletTransferService = resolve(\PrivyContainer.walletTransferService)

        let action = try await service.getTransferAction(from: Self.wallet(), actionId: "action-id")

        XCTAssertEqual(action.id, "action-id")
    }

    internal func testGetTransferActionRejectsANonTransferAction() async {
        testWalletApiRepository.getActionResult = .success(.unsupported(type: "swap"))
        let service: WalletTransferService = resolve(\PrivyContainer.walletTransferService)

        await XCTAssertThrowsErrorAsync(
            try await service.getTransferAction(from: Self.wallet(), actionId: "action-id")
        ) { error in
            let privyError = error as? PrivyError
            XCTAssertEqual(privyError?.breadcrumbCode, "embeddedWalletFailure.transferError")
            XCTAssertTrue(privyError?.localizedDescription.contains("swap") ?? false)
        }

        XCTAssertEqual(testBreadcrumbEmitter.emitted.map(\.event), ["wallet.transfer.status.failed"])
        XCTAssertEqual(testBreadcrumbEmitter.emitted.last?.data["error"], "embeddedWalletFailure.transferError")
    }

    internal func testGetTransferActionFailsBeforeAnyRequestForNonTEEWallets() async {
        let service: WalletTransferService = resolve(\PrivyContainer.walletTransferService)

        for wallet in [Self.wallet(recoveryMethod: "user-passcode"), Self.wallet(id: nil)] {
            await XCTAssertThrowsErrorAsync(
                try await service.getTransferAction(from: wallet, actionId: "action-id")
            ) { error in
                XCTAssertTrue((error as? PrivyError)?.localizedDescription.contains("TEE wallet") ?? false)
            }
        }

        XCTAssertTrue(testWalletApiRepository.getActionRequests.isEmpty)
    }

    internal func testGetTransferActionApiFailureIsWrapped() async {
        testWalletApiRepository.getActionResult = .failure(URLError(.notConnectedToInternet))
        let service: WalletTransferService = resolve(\PrivyContainer.walletTransferService)

        await XCTAssertThrowsErrorAsync(
            try await service.getTransferAction(from: Self.wallet(), actionId: "action-id")
        ) { error in
            XCTAssertEqual((error as? PrivyError)?.breadcrumbCode, "embeddedWalletFailure.transferError")
        }

        XCTAssertEqual(testBreadcrumbEmitter.emitted.map(\.event), ["wallet.transfer.status.failed"])
    }

    // MARK: - Helpers

    private func assertTransferFails(
        _ service: WalletTransferService,
        wallet: EmbeddedWallet,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        let params = TransferParams(
            amount: "1.5",
            asset: .named("usdc"),
            chain: .base,
            destination: TransferDestination(address: Self.recipient)
        )

        await XCTAssertThrowsErrorAsync(
            try await service.transfer(from: wallet, params: params),
            { error in
                guard let privyError = error as? PrivyError else {
                    return XCTFail("Expected a PrivyError, got \(error)", file: file, line: line)
                }
                XCTAssertEqual(privyError.breadcrumbCode, "embeddedWalletFailure.transferError", file: file, line: line)
                XCTAssertTrue(
                    privyError.localizedDescription.contains("transfer requires a TEE wallet."),
                    "\(privyError.localizedDescription) lacks the TEE wallet message",
                    file: file,
                    line: line
                )
            },
            file: file,
            line: line
        )

        XCTAssertTrue(testWalletApiRepository.transferRequests.isEmpty, file: file, line: line)
    }

    private static func wallet(id: String? = WalletTransferServiceTests.walletId, recoveryMethod: String? = "privy-v2") -> EmbeddedWallet {
        TestEmbeddedWallet(id: id, recoveryMethod: recoveryMethod)
    }

    private static func response(
        type: String? = "transfer",
        status: String = "pending",
        amountType: String? = nil,
        failureMessage: String? = nil,
        fees: [WalletApiTransferResponse.FeeLineItem]? = nil,
        gas: WalletApiTransferResponse.Gas? = nil
    ) -> WalletApiTransferResponse {
        WalletApiTransferResponse(
            id: "action-id",
            type: type,
            status: status,
            walletId: walletId,
            createdAt: "2026-01-01T00:00:00Z",
            referenceId: nil,
            failureReason: failureMessage.map(WalletApiTransferResponse.FailureReason.init(message:)),
            amountType: amountType,
            sourceAsset: "usdc",
            sourceAssetAddress: nil,
            sourceAssetDecimals: nil,
            sourceAmount: "1.5",
            sourceChain: "base",
            destinationAddress: recipient,
            destinationAsset: nil,
            destinationChain: nil,
            destinationAmount: nil,
            estimatedFees: nil,
            estimatedGas: nil,
            fees: fees,
            gas: gas
        )
    }
}

private struct TestEmbeddedWallet: EmbeddedWallet {
    let id: String?
    let recoveryMethod: String?
    let address = "0x1111111111111111111111111111111111111111"
    let hdWalletIndex = 0
    let chainType = ChainType.ethereum
    let imported = false

    func addSigners(_ signers: [SignerInput]) async throws {}
    func removeSigner(signerId: String) async throws {}
    func removeAllSigners() async throws {}
    func getTransactions(_ params: GetTransactionsParams) async throws -> TransactionsPage { fatalError("unused") }
    func transfer(_ params: TransferParams) async throws -> TransferAction { fatalError("unused") }
    func getTransferAction(_ actionId: String) async throws -> TransferAction { fatalError("unused") }
}
