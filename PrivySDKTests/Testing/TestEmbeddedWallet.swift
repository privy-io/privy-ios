import Foundation
@testable import PrivySDK

/// Minimal `EmbeddedWallet` test double for service tests that only need a wallet's identity and recovery method.
internal struct TestEmbeddedWallet: EmbeddedWallet {
    internal let id: String?
    internal let recoveryMethod: String?
    internal let address = "0x1111111111111111111111111111111111111111"
    internal let hdWalletIndex = 0
    internal let chainType = ChainType.ethereum
    internal let imported = false

    internal func addSigners(_ signers: [SignerInput]) async throws {}
    internal func removeSigner(signerId: String) async throws {}
    internal func removeAllSigners() async throws {}
    internal func getTransactions(_ params: GetTransactionsParams) async throws -> TransactionsPage { fatalError("unused") }
    internal func transfer(_ params: TransferParams) async throws -> TransferAction { fatalError("unused") }
    internal func getTransferAction(_ actionId: String) async throws -> TransferAction { fatalError("unused") }
}
