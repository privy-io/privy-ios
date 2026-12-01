import Foundation
@testable import PrivySDK

/// In-memory `WalletApiRepository` test double. Only the wallet create, import, transfer, get,
/// update and getTransactions members are stubbable today; the `rpc` member, and a stubbable
/// member whose result is left `nil`, fatal-errors if a test exercises it.
internal final class TestWalletApiRepository: WalletApiRepository, @unchecked Sendable {
    internal var initImportResult: Result<WalletApiImportInitResponse, Error>?
    internal private(set) var initImportRequests: [(params: WalletApiImportInitRequest, token: String)] = []

    internal var submitImportResult: Result<WalletApiCreateResponse, Error>?
    internal private(set) var submitImportRequests: [(params: WalletApiImportSubmitRequest, token: String)] = []

    internal var createWalletResult: Result<WalletApiCreateResponse, Error>?
    internal private(set) var createWalletRequests: [(params: WalletApiCreateRequest, token: String)] = []

    internal var transferResult: Result<WalletApiTransferResponse, Error>?
    internal private(set) var transferRequests: [(walletId: String, params: WalletApiTransferRequest, token: String)] = []

    internal func initImport(_ params: WalletApiImportInitRequest, token: String) async throws -> WalletApiImportInitResponse {
        guard let initImportResult else { notStubbed("initImport") }
        initImportRequests.append((params, token))
        return try initImportResult.get()
    }

    internal func submitImport(_ params: WalletApiImportSubmitRequest, token: String) async throws -> WalletApiCreateResponse {
        guard let submitImportResult else { notStubbed("submitImport") }
        submitImportRequests.append((params, token))
        return try submitImportResult.get()
    }

    internal func createWallet(_ params: WalletApiCreateRequest, token: String) async throws -> WalletApiCreateResponse {
        guard let createWalletResult else { notStubbed("createWallet") }
        createWalletRequests.append((params, token))
        return try createWalletResult.get()
    }

    internal func rpc(_ params: WalletApiRpcRequest, walletId: String, token: String) async throws -> WalletApiRpcResponse {
        notStubbed("rpc")
    }

    internal var getWalletResult: Result<WalletApiGetResponse, Error>?
    internal private(set) var getWalletRequests: [(walletId: String, token: String)] = []

    internal func getWallet(walletId: String, token: String) async throws -> WalletApiGetResponse {
        guard let getWalletResult else { notStubbed("getWallet") }
        getWalletRequests.append((walletId, token))
        return try getWalletResult.get()
    }

    internal var updateWalletResult: Result<WalletApiUpdateWalletResponse, Error>?
    internal private(set) var updateWalletRequests: [(walletId: String, params: WalletApiUpdateWalletRequest, token: String)] = []

    internal func updateWallet(walletId: String, params: WalletApiUpdateWalletRequest, token: String) async throws -> WalletApiUpdateWalletResponse {
        guard let updateWalletResult else { notStubbed("updateWallet") }
        updateWalletRequests.append((walletId, params, token))
        return try updateWalletResult.get()
    }

    internal var getTransactionsResult: Result<WalletTransactionsResponse, Error>?
    internal private(set) var getTransactionsRequests: [(walletId: String, params: GetTransactionsParams, token: String)] = []

    internal func getTransactions(walletId: String, params: GetTransactionsParams, token: String) async throws -> WalletTransactionsResponse {
        guard let getTransactionsResult else { notStubbed("getTransactions") }
        getTransactionsRequests.append((walletId, params, token))
        return try getTransactionsResult.get()
    }

    internal var getActionResult: Result<WalletApiActionResponse, Error>?
    internal private(set) var getActionRequests: [(walletId: String, actionId: String, token: String)] = []

    internal func getAction(walletId: String, actionId: String, token: String) async throws -> WalletApiActionResponse {
        guard let getActionResult else { notStubbed("getAction") }
        getActionRequests.append((walletId, actionId, token))
        return try getActionResult.get()
    }

    internal func transfer(walletId: String, params: WalletApiTransferRequest, token: String) async throws -> WalletApiTransferResponse {
        guard let transferResult else { notStubbed("transfer") }
        transferRequests.append((walletId, params, token))
        return try transferResult.get()
    }

    private func notStubbed(_ member: String) -> Never {
        fatalError("TestWalletApiRepository.\(member) was called but isn't stubbed for this test.")
    }
}
