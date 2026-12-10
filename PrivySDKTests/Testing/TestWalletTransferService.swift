import Foundation
@testable import PrivySDK

/// In-memory `WalletTransferService` test double that records its inputs and returns a fixed result.
internal final class TestWalletTransferService: WalletTransferService, @unchecked Sendable {
    /// `nil` fatal-errors, so a test that transfers must say what the transfer returns.
    internal var transferResult: Result<TransferAction, Error>?
    internal private(set) var transferRequests: [(wallet: EmbeddedWallet, params: TransferParams)] = []

    /// `nil` fatal-errors, so a test that fetches a transfer action must say what it returns.
    internal var getTransferActionResult: Result<TransferAction, Error>?
    internal private(set) var getTransferActionRequests: [(wallet: EmbeddedWallet, actionId: String)] = []

    internal func transfer(from wallet: EmbeddedWallet, params: TransferParams) async throws -> TransferAction {
        guard let transferResult else {
            fatalError("TestWalletTransferService.transfer was called but isn't stubbed for this test.")
        }
        transferRequests.append((wallet, params))
        return try transferResult.get()
    }

    internal func getTransferAction(from wallet: EmbeddedWallet, actionId: String) async throws -> TransferAction {
        guard let getTransferActionResult else {
            fatalError("TestWalletTransferService.getTransferAction was called but isn't stubbed for this test.")
        }
        getTransferActionRequests.append((wallet, actionId))
        return try getTransferActionResult.get()
    }
}
