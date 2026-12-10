import Foundation

/// Wallet critical path breadcrumb events, named `wallet.<operation>.started/completed/failed`.
extension PrivyBreadcrumb {
    internal static func walletCreateStarted(chainType: ChainType) -> PrivyBreadcrumb {
        PrivyBreadcrumb(event: "wallet.create.started", timestamp: Date(), data: ["chain-type": chainType.rawValue])
    }

    internal static func walletCreateCompleted(chainType: ChainType) -> PrivyBreadcrumb {
        PrivyBreadcrumb(event: "wallet.create.completed", timestamp: Date(), data: ["chain-type": chainType.rawValue])
    }

    internal static func walletCreateFailed(chainType: ChainType, error: any Error) -> PrivyBreadcrumb {
        PrivyBreadcrumb(
            event: "wallet.create.failed",
            timestamp: Date(),
            data: ["chain-type": chainType.rawValue, "error": error.breadcrumbCode]
        )
    }

    internal static func walletImportStarted(chainType: WalletImportSupportedChainType) -> PrivyBreadcrumb {
        PrivyBreadcrumb(event: "wallet.import.started", timestamp: Date(), data: ["chain-type": chainType.rawValue])
    }

    internal static func walletImportCompleted(chainType: WalletImportSupportedChainType) -> PrivyBreadcrumb {
        PrivyBreadcrumb(event: "wallet.import.completed", timestamp: Date(), data: ["chain-type": chainType.rawValue])
    }

    internal static func walletImportFailed(chainType: WalletImportSupportedChainType, error: any Error) -> PrivyBreadcrumb {
        PrivyBreadcrumb(
            event: "wallet.import.failed",
            timestamp: Date(),
            data: ["chain-type": chainType.rawValue, "error": error is CancellationError ? "cancelled" : error.breadcrumbCode]
        )
    }

    // Transfer breadcrumbs carry only chains, status and error type: no amounts, addresses or
    // reference ids.

    internal static func walletTransferStarted(sourceChain: String, destinationChain: String) -> PrivyBreadcrumb {
        PrivyBreadcrumb(
            event: "wallet.transfer.started",
            timestamp: Date(),
            data: transferData(sourceChain: sourceChain, destinationChain: destinationChain)
        )
    }

    internal static func walletTransferCompleted(sourceChain: String, destinationChain: String, status: String) -> PrivyBreadcrumb {
        PrivyBreadcrumb(
            event: "wallet.transfer.completed",
            timestamp: Date(),
            data: transferData(sourceChain: sourceChain, destinationChain: destinationChain).merging(["status": status]) { _, new in new }
        )
    }

    internal static func walletTransferFailed(sourceChain: String, destinationChain: String, error: any Error) -> PrivyBreadcrumb {
        PrivyBreadcrumb(
            event: "wallet.transfer.failed",
            timestamp: Date(),
            data: transferData(sourceChain: sourceChain, destinationChain: destinationChain)
                .merging(["error": error is CancellationError ? "cancelled" : error.breadcrumbCode]) { _, new in new }
        )
    }

    internal static func walletTransferStatusFetched(status: String) -> PrivyBreadcrumb {
        PrivyBreadcrumb(event: "wallet.transfer.status.fetched", timestamp: Date(), data: ["status": status])
    }

    internal static func walletTransferStatusFailed(error: any Error) -> PrivyBreadcrumb {
        PrivyBreadcrumb(
            event: "wallet.transfer.status.failed",
            timestamp: Date(),
            data: ["error": error is CancellationError ? "cancelled" : error.breadcrumbCode]
        )
    }

    private static func transferData(sourceChain: String, destinationChain: String?) -> [String: String] {
        var data = ["chain": sourceChain]
        if let destinationChain {
            data["destination-chain"] = destinationChain
        }
        return data
    }

    internal static func walletMigrationStarted() -> PrivyBreadcrumb {
        PrivyBreadcrumb(event: "wallet.migration.started", timestamp: Date(), data: [:])
    }

    internal static func walletMigrationCompleted() -> PrivyBreadcrumb {
        PrivyBreadcrumb(event: "wallet.migration.completed", timestamp: Date(), data: [:])
    }

    internal static func walletMigrationFailed(error: any Error) -> PrivyBreadcrumb {
        PrivyBreadcrumb(event: "wallet.migration.failed", timestamp: Date(), data: ["error": error.breadcrumbCode])
    }

    /// The webview/iframe bridge failed to complete a wallet operation (e.g. the bridge timed out
    /// or errored), as opposed to the operation itself being rejected by the server.
    internal static func walletBridgeFailed(operation: String, error: any Error) -> PrivyBreadcrumb {
        PrivyBreadcrumb(
            event: "wallet.bridge.failed",
            timestamp: Date(),
            data: ["operation": operation, "error": error.breadcrumbCode]
        )
    }
}
