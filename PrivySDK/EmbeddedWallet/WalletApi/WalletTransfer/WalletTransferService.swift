import Foundation
internal import FactoryKit

extension PrivyContainer {
    internal var walletTransferService: Factory<WalletTransferService> {
        self { WalletTransferServiceImpl() }.shared
    }
}

internal protocol WalletTransferService: Sendable {
    /// Transfers tokens out of a TEE wallet. Returns as soon as the transfer action is created,
    /// without waiting for it to finish.
    ///
    /// - Parameters:
    ///   - wallet: The embedded wallet to send from.
    ///   - params: What to send, and where.
    ///
    /// - Returns: The created transfer action.
    /// - Throws: ``PrivyError`` with `.transferError` if the wallet is not a TEE wallet or the
    ///   API call fails, including when the API rejects the params.
    func transfer(from wallet: EmbeddedWallet, params: TransferParams) async throws -> TransferAction

    /// Fetches the current state of a transfer.
    ///
    /// - Parameters:
    ///   - wallet: The embedded wallet the transfer was sent from.
    ///   - actionId: The ID of the transfer action.
    ///
    /// - Returns: The current transfer action.
    /// - Throws: ``PrivyError`` with `.transferError` if the wallet is not a TEE wallet, the action
    ///   isn't a transfer, or the API call fails.
    func getTransferAction(from wallet: EmbeddedWallet, actionId: String) async throws -> TransferAction
}

private final class WalletTransferServiceImpl: WalletTransferService {
    private let walletApi: WalletApiRepository = resolve(\PrivyContainer.walletApiRepository)
    private let authManager: AuthManager = resolve(\PrivyContainer.authManager)
    private let breadcrumbEmitter: BreadcrumbEmitter = resolve(\PrivyContainer.breadcrumbEmitter)
    private let logger: Logger = resolve(\PrivyContainer.logger)

    internal func transfer(from wallet: EmbeddedWallet, params: TransferParams) async throws -> TransferAction {
        let sourceChain = params.chain.queryValue
        let destinationChain = params.destination.chain?.queryValue ?? sourceChain
        breadcrumbEmitter.emit(.walletTransferStarted(sourceChain: sourceChain, destinationChain: destinationChain))

        do {
            let action = try await performTransfer(from: wallet, params: params)
            breadcrumbEmitter.emit(
                .walletTransferCompleted(
                    sourceChain: sourceChain,
                    destinationChain: destinationChain,
                    status: action.status.breadcrumbName
                )
            )
            return action
        } catch {
            let transferError = mapTransferError(error)
            logger.error("Transfer failed for wallet \(wallet.id ?? wallet.address)", error: transferError)
            breadcrumbEmitter.emit(
                .walletTransferFailed(
                    sourceChain: sourceChain,
                    destinationChain: destinationChain,
                    error: transferError
                )
            )
            throw transferError
        }
    }

    internal func getTransferAction(from wallet: EmbeddedWallet, actionId: String) async throws -> TransferAction {
        do {
            let action = try await performGetTransferAction(from: wallet, actionId: actionId)
            breadcrumbEmitter.emit(.walletTransferStatusFetched(status: action.status.breadcrumbName))
            return action
        } catch {
            let transferError = mapTransferError(error, failurePrefix: "Failed to get transfer action")
            logger.error("Get transfer action failed for wallet \(wallet.id ?? wallet.address)", error: transferError)
            breadcrumbEmitter.emit(.walletTransferStatusFailed(error: transferError))
            throw transferError
        }
    }

    private func performGetTransferAction(from wallet: EmbeddedWallet, actionId: String) async throws -> TransferAction {
        guard wallet.isTEEWallet, let walletId = wallet.id else {
            throw transferFailure("getTransferAction requires a TEE wallet.")
        }

        let auth = try await authManager.refreshSessionIfNeeded()
        let response = try await walletApi.getAction(walletId: walletId, actionId: actionId, token: auth.authToken)

        switch response {
        case .transfer(let transfer):
            return transfer.toTransferAction()
        case .unsupported(let type):
            throw transferFailure("Action \(actionId) is a \(type ?? "unknown") action, not a transfer.")
        }
    }

    private func performTransfer(from wallet: EmbeddedWallet, params: TransferParams) async throws -> TransferAction {
        guard wallet.isTEEWallet, let walletId = wallet.id else {
            throw transferFailure("transfer requires a TEE wallet.")
        }

        logger.info("Transferring from wallet \(walletId) on chain \(params.chain.queryValue)")

        let auth = try await authManager.refreshSessionIfNeeded()
        let response = try await walletApi.transfer(walletId: walletId, params: params.toApiRequest(), token: auth.authToken)
        let action = response.toTransferAction()

        logger.info("Created transfer action \(action.id) for wallet \(walletId)")
        return action
    }

    private func transferFailure(_ message: String) -> PrivyError {
        PrivyError(.embeddedWalletFailure(reason: .transferError(message: message)))
    }

    /// Wraps any error that isn't a ``PrivyError`` into one. Cancellation passes through.
    private func mapTransferError(_ error: any Error, failurePrefix: String = "Failed to transfer") -> any Error {
        if error is CancellationError || error is PrivyError {
            return error
        }
        return transferFailure("\(failurePrefix): \(error.localizedDescription)")
    }
}

extension TransferStatus {
    /// A stable, non-sensitive name for breadcrumb payloads.
    fileprivate var breadcrumbName: String {
        switch self {
        case .pending: "pending"
        case .succeeded: "succeeded"
        case .rejected: "rejected"
        case .failed: "failed"
        case .unknown: "unknown"
        }
    }
}
