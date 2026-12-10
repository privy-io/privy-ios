import XCTest
@testable import FactoryKit
@testable import PrivySDK

internal final class WalletTransactionServiceTests: PrivyTestCase {
    private static let walletId = "tx-wallet-id"

    private var testAuthManager: TestAuthManager!
    private var testWalletApiRepository: TestWalletApiRepository!

    override internal func setUp() {
        super.setUp()

        let testAuthManager = TestAuthManager()
        testAuthManager.refreshSessionIfNeededResult = .success(.test())
        let testWalletApiRepository = TestWalletApiRepository()
        testWalletApiRepository.getTransactionsResult = .success(Self.response())

        register(\PrivyContainer.authManager) { testAuthManager }
        register(\PrivyContainer.walletApiRepository) { testWalletApiRepository }

        self.testAuthManager = testAuthManager
        self.testWalletApiRepository = testWalletApiRepository
    }

    // MARK: - Success

    internal func testGetTransactionsFetchesForTheWalletWithTheUsersToken() async throws {
        let service: WalletTransactionService = resolve(\PrivyContainer.walletTransactionService)
        let params = GetTransactionsParams(chain: .base)

        let page = try await service.getTransactions(for: Self.wallet(), params: params)

        let request = try XCTUnwrap(testWalletApiRepository.getTransactionsRequests.first)
        XCTAssertEqual(testWalletApiRepository.getTransactionsRequests.count, 1)
        XCTAssertEqual(request.walletId, Self.walletId)
        XCTAssertEqual(request.token, "test-auth-token")
        XCTAssertEqual(request.params.chain.queryValue, "base")
        XCTAssertEqual(page.nextCursor, "next-page")
        XCTAssertEqual(page.transactions.count, 1)
    }

    internal func testGetTransactionsMapsKnownStatuses() async throws {
        let expectations: [(api: String, matches: (TransactionStatus) -> Bool)] = [
            ("broadcasted", { if case .broadcasted = $0 { true } else { false } }),
            ("confirmed", { if case .confirmed = $0 { true } else { false } }),
            ("execution_reverted", { if case .executionReverted = $0 { true } else { false } }),
            ("failed", { if case .failed = $0 { true } else { false } }),
            ("replaced", { if case .replaced = $0 { true } else { false } }),
            ("finalized", { if case .finalized = $0 { true } else { false } }),
            ("provider_error", { if case .providerError = $0 { true } else { false } }),
            ("pending", { if case .pending = $0 { true } else { false } }),
        ]
        testWalletApiRepository.getTransactionsResult = .success(
            Self.response(transactions: expectations.map { Self.transaction(status: $0.api) })
        )
        let service: WalletTransactionService = resolve(\PrivyContainer.walletTransactionService)

        let page = try await service.getTransactions(for: Self.wallet(), params: GetTransactionsParams(chain: .base))

        for (index, expectation) in expectations.enumerated() {
            let status = page.transactions[index].status
            XCTAssertTrue(expectation.matches(status), "\(expectation.api) mapped to \(status)")
        }
    }

    internal func testGetTransactionsMapsKnownDetailTypes() async throws {
        testWalletApiRepository.getTransactionsResult = .success(
            Self.response(transactions: [
                Self.transaction(detailType: "transfer_sent"),
                Self.transaction(detailType: "transfer_received"),
            ])
        )
        let service: WalletTransactionService = resolve(\PrivyContainer.walletTransactionService)

        let page = try await service.getTransactions(for: Self.wallet(), params: GetTransactionsParams(chain: .base))

        guard case .transferSent = page.transactions[0].details?.type else {
            return XCTFail("Unexpected type \(String(describing: page.transactions[0].details?.type))")
        }
        guard case .transferReceived = page.transactions[1].details?.type else {
            return XCTFail("Unexpected type \(String(describing: page.transactions[1].details?.type))")
        }
    }

    internal func testGetTransactionsFallsBackToUnknownForUnrecognizedStatusesAndTypes() async throws {
        testWalletApiRepository.getTransactionsResult = .success(
            Self.response(transactions: [Self.transaction(status: "something_new", detailType: "swap")])
        )
        let service: WalletTransactionService = resolve(\PrivyContainer.walletTransactionService)

        let page = try await service.getTransactions(for: Self.wallet(), params: GetTransactionsParams(chain: .base))

        guard case .unknown("something_new") = page.transactions[0].status else {
            return XCTFail("Unexpected status \(page.transactions[0].status)")
        }
        guard case .unknown("swap") = page.transactions[0].details?.type else {
            return XCTFail("Unexpected type \(String(describing: page.transactions[0].details?.type))")
        }
    }

    internal func testGetTransactionsPreservesTransactionsWithoutDetails() async throws {
        testWalletApiRepository.getTransactionsResult = .success(
            Self.response(transactions: [Self.transaction(status: "pending", includeDetails: false)])
        )
        let service: WalletTransactionService = resolve(\PrivyContainer.walletTransactionService)

        let page = try await service.getTransactions(for: Self.wallet(), params: GetTransactionsParams(chain: .base))

        XCTAssertNil(page.transactions[0].details)
    }

    // MARK: - Wallet guard

    internal func testGetTransactionsFailsBeforeAnyRequestForNonTeeWallets() async {
        let service: WalletTransactionService = resolve(\PrivyContainer.walletTransactionService)

        for wallet in [Self.wallet(recoveryMethod: "user-passcode"), Self.wallet(id: nil)] {
            await XCTAssertThrowsErrorAsync(
                try await service.getTransactions(for: wallet, params: GetTransactionsParams(chain: .base))
            ) { error in
                let privyError = error as? PrivyError
                XCTAssertEqual(privyError?.breadcrumbCode, "embeddedWalletFailure.transactionError")
                XCTAssertTrue(privyError?.localizedDescription.contains("TEE wallet") ?? false)
            }
        }

        XCTAssertTrue(testWalletApiRepository.getTransactionsRequests.isEmpty)
    }

    // MARK: - Error wrapping

    internal func testGetTransactionsWrapsNonPrivyApiFailures() async {
        testWalletApiRepository.getTransactionsResult = .failure(URLError(.notConnectedToInternet))
        let service: WalletTransactionService = resolve(\PrivyContainer.walletTransactionService)

        await XCTAssertThrowsErrorAsync(
            try await service.getTransactions(for: Self.wallet(), params: GetTransactionsParams(chain: .base))
        ) { error in
            XCTAssertEqual((error as? PrivyError)?.breadcrumbCode, "embeddedWalletFailure.transactionError")
        }
    }

    internal func testGetTransactionsPassesThroughExistingPrivyErrors() async {
        let underlying = PrivyError(.embeddedWalletFailure(reason: .transactionError(message: "already wrapped")))
        testWalletApiRepository.getTransactionsResult = .failure(underlying)
        let service: WalletTransactionService = resolve(\PrivyContainer.walletTransactionService)

        await XCTAssertThrowsErrorAsync(
            try await service.getTransactions(for: Self.wallet(), params: GetTransactionsParams(chain: .base))
        ) { error in
            XCTAssertTrue((error as? PrivyError)?.localizedDescription.contains("already wrapped") ?? false)
        }
    }

    // MARK: - Helpers

    private static func wallet(id: String? = WalletTransactionServiceTests.walletId, recoveryMethod: String? = "privy-v2") -> EmbeddedWallet {
        TestEmbeddedWallet(id: id, recoveryMethod: recoveryMethod)
    }

    private static func response(transactions: [[String: Any]]? = nil, nextCursor: String? = "next-page") -> WalletTransactionsResponse {
        let json: [String: Any] = [
            "transactions": transactions ?? [Self.transaction()],
            "next_cursor": nextCursor as Any,
        ]
        return try! JSONDecoder().decode(WalletTransactionsResponse.self, from: JSONSerialization.data(withJSONObject: json))
    }

    private static func transaction(
        status: String = "pending",
        detailType: String = "transfer_sent",
        includeDetails: Bool = true
    ) -> [String: Any] {
        var json: [String: Any] = [
            "caip2": "eip155:8453",
            "transaction_hash": "0xhash",
            "status": status,
            "created_at": 1_700_000_000_000,
            "sponsored": true,
            "wallet_id": walletId,
        ]
        if includeDetails {
            json["details"] = [
                "type": detailType,
                "sender": "0xsender",
                "recipient": "0xrecipient",
                "chain": "base",
                "asset": "usdc",
                "raw_value": "1000000",
                "raw_value_decimals": 6,
                "display_values": ["usd": "1.00"],
            ]
        }
        return json
    }
}
