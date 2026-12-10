import XCTest
@testable import PrivySDK

internal final class EmbeddedWalletImplTransferTests: XCTestCase {
    private static let params = TransferParams(
        amount: "1.5",
        asset: .named("usdc"),
        chain: .base,
        destination: TransferDestination(address: "0x1234567890abcdef1234567890abcdef12345678")
    )

    // MARK: - Ethereum

    internal func testEthereumWalletTransferDelegatesToTheTransferServiceWithItself() async throws {
        let service = TestWalletTransferService()
        service.transferResult = .success(Self.action())
        let wallet = Self.ethereumWallet(transferService: service)

        let action = try await wallet.transfer(Self.params)

        XCTAssertEqual(action.id, "action-id")
        let request = try XCTUnwrap(service.transferRequests.first)
        XCTAssertEqual(service.transferRequests.count, 1)
        XCTAssertEqual(request.wallet.id, wallet.id)
        XCTAssertEqual(request.wallet.address, wallet.address)
        XCTAssertEqual(request.wallet.chainType, .ethereum)
        XCTAssertEqual(request.params.amount, "1.5")
        XCTAssertEqual(request.params.chain.queryValue, "base")
    }

    internal func testEthereumWalletTransferPropagatesTheServiceError() async {
        let service = TestWalletTransferService()
        service.transferResult = .failure(PrivyError(.embeddedWalletFailure(reason: .transferError(message: "nope"))))
        let wallet = Self.ethereumWallet(transferService: service)

        await XCTAssertThrowsErrorAsync(try await wallet.transfer(Self.params)) { error in
            XCTAssertEqual((error as? PrivyError)?.breadcrumbCode, "embeddedWalletFailure.transferError")
        }
    }

    // MARK: - Solana

    internal func testSolanaWalletTransferDelegatesToTheTransferServiceWithItself() async throws {
        let service = TestWalletTransferService()
        service.transferResult = .success(Self.action())
        let wallet = Self.solanaWallet(transferService: service)

        let action = try await wallet.transfer(Self.params)

        XCTAssertEqual(action.id, "action-id")
        let request = try XCTUnwrap(service.transferRequests.first)
        XCTAssertEqual(service.transferRequests.count, 1)
        XCTAssertEqual(request.wallet.id, wallet.id)
        XCTAssertEqual(request.wallet.address, wallet.address)
        XCTAssertEqual(request.wallet.chainType, .solana)
        XCTAssertEqual(request.params.amount, "1.5")
        XCTAssertEqual(request.params.chain.queryValue, "base")
    }

    internal func testSolanaWalletTransferPropagatesTheServiceError() async {
        let service = TestWalletTransferService()
        service.transferResult = .failure(PrivyError(.embeddedWalletFailure(reason: .transferError(message: "nope"))))
        let wallet = Self.solanaWallet(transferService: service)

        await XCTAssertThrowsErrorAsync(try await wallet.transfer(Self.params)) { error in
            XCTAssertEqual((error as? PrivyError)?.breadcrumbCode, "embeddedWalletFailure.transferError")
        }
    }

    // MARK: - Helpers

    private static func ethereumWallet(transferService: WalletTransferService) -> EmbeddedEthereumWalletImpl {
        EmbeddedEthereumWalletImpl(
            id: "ethereum-wallet-id",
            imported: false,
            userCanSign: true,
            address: "0x1111111111111111111111111111111111111111",
            recoveryMethod: "privy-v2",
            hdWalletIndex: 0,
            provider: UnusedEthereumProvider(),
            walletSignerService: UnusedWalletSignerService(),
            walletTransactionService: UnusedWalletTransactionService(),
            walletTransferService: transferService
        )
    }

    private static func solanaWallet(transferService: WalletTransferService) -> EmbeddedSolanaWalletImpl {
        EmbeddedSolanaWalletImpl(
            id: "solana-wallet-id",
            imported: false,
            userCanSign: true,
            address: "SolanaAddress1111111111111111111111111111111",
            recoveryMethod: "privy-v2",
            hdWalletIndex: 0,
            provider: UnusedSolanaProvider(),
            walletSignerService: UnusedWalletSignerService(),
            walletTransactionService: UnusedWalletTransactionService(),
            walletTransferService: transferService
        )
    }

    private static func action() -> TransferAction {
        TransferAction(
            id: "action-id",
            status: .pending,
            walletId: "wallet-id",
            createdAt: "2026-01-01T00:00:00Z",
            referenceId: nil,
            failureMessage: nil,
            amountType: nil,
            source: TransferActionSource(asset: "usdc", assetAddress: nil, assetDecimals: nil, amount: "1.5", chain: "base"),
            destination: TransferActionDestination(address: "0x2222", asset: nil, chain: nil, amount: nil),
            estimatedFees: nil,
            estimatedGas: nil,
            fees: nil,
            gas: nil
        )
    }
}

// The wallets under test only touch their transfer service, so every other dependency fatal-errors.

private struct UnusedEthereumProvider: EmbeddedEthereumWalletProvider {
    var chainId: Int { get async { fatalError("unused") } }
    func request(_ request: EthereumRpcRequest) async throws -> String { fatalError("unused") }
    func switchChain(chainId: Int, rpcUrl: String?) async { fatalError("unused") }
}

private struct UnusedSolanaProvider: EmbeddedSolanaWalletProvider {
    func signMessage(message: String) async throws -> String { fatalError("unused") }
    func signTransaction(transaction: Data) async throws -> String { fatalError("unused") }
    func signAndSendTransaction(transaction: Data, cluster: SolanaCluster, options: SolanaSendOptions?) async throws -> String {
        fatalError("unused")
    }
}

private struct UnusedWalletSignerService: WalletSignerService {
    func addSigners(to wallet: EmbeddedWallet, signers: [SignerInput]) async throws { fatalError("unused") }
    func removeSigner(from wallet: EmbeddedWallet, signerId: String) async throws { fatalError("unused") }
    func removeAllSigners(from wallet: EmbeddedWallet) async throws { fatalError("unused") }
}

private struct UnusedWalletTransactionService: WalletTransactionService {
    func getTransactions(for wallet: EmbeddedWallet, params: GetTransactionsParams) async throws -> TransactionsPage {
        fatalError("unused")
    }
}
