import XCTest
@testable import PrivySDK

/// Locks in the public call shapes of `EmbeddedWallet` so that a future change to the
/// protocol (e.g. inserting/reordering a parameter) fails to *compile* instead of silently
/// breaking source compatibility for existing integrators.
///
/// See `PrivyUserAPICompatibilityTests` for the sibling test that motivated this pattern.
internal final class EmbeddedWalletAPICompatibilityTests: XCTestCase {
    /// A minimal conformer that doesn't implement `transfer`, like a conformer written
    /// before `transfer` was added, so it compiles and gets the default implementation.
    private struct WalletWithoutTransfer: EmbeddedWallet {
        internal let id: String? = nil
        internal let address: String = ""
        internal let recoveryMethod: String? = nil
        internal let hdWalletIndex: Int = 0
        internal let chainType: ChainType = .ethereum
        internal let imported: Bool = false

        internal func addSigners(_ signers: [SignerInput]) async throws {}
        internal func removeSigner(signerId: String) async throws {}
        internal func removeAllSigners() async throws {}
        internal func getTransactions(_ params: GetTransactionsParams) async throws -> TransactionsPage {
            fatalError("unused")
        }

        internal func getTransferAction(_ actionId: String) async throws -> TransferAction {
            fatalError("unused")
        }
    }

    /// A minimal conformer that doesn't implement `getTransferAction`, like a conformer written
    /// before `getTransferAction` was added, so it compiles and gets the default implementation.
    private struct WalletWithoutGetTransferAction: EmbeddedWallet {
        internal let id: String? = nil
        internal let address: String = ""
        internal let recoveryMethod: String? = nil
        internal let hdWalletIndex: Int = 0
        internal let chainType: ChainType = .ethereum
        internal let imported: Bool = false

        internal func addSigners(_ signers: [SignerInput]) async throws {}
        internal func removeSigner(signerId: String) async throws {}
        internal func removeAllSigners() async throws {}
        internal func getTransactions(_ params: GetTransactionsParams) async throws -> TransactionsPage {
            fatalError("unused")
        }

        internal func transfer(_ params: TransferParams) async throws -> TransferAction {
            fatalError("unused")
        }
    }

    internal func testConformersWithoutTransferGetADefaultThatThrowsTransferNotSupported() async {
        let wallet: EmbeddedWallet = WalletWithoutTransfer()

        let params = TransferParams(
            amount: "0",
            asset: .named("eth"),
            chain: .ethereum,
            destination: TransferDestination(address: "")
        )
        await XCTAssertThrowsErrorAsync(
            try await wallet.transfer(params)
        ) { error in
            XCTAssertEqual((error as? PrivyError)?.breadcrumbCode, "embeddedWalletFailure.transferNotSupported")
        }
    }

    internal func testConformersWithoutGetTransferActionGetADefaultThatThrowsGetTransferActionNotSupported() async {
        let wallet: EmbeddedWallet = WalletWithoutGetTransferAction()

        await XCTAssertThrowsErrorAsync(
            try await wallet.getTransferAction("action-id")
        ) { error in
            XCTAssertEqual((error as? PrivyError)?.breadcrumbCode, "embeddedWalletFailure.getTransferActionNotSupported")
        }
    }
}
