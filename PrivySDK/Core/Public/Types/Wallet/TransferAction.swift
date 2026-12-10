import Foundation

/// A transfer created through the Wallet API.
///
/// ``EmbeddedWallet/transfer(_:)`` returns as soon as the action is created, so ``status`` is
/// normally ``TransferStatus/pending`` and the destination amount, fees, and gas may not be known
/// yet. Those fields are optional for that reason, and for transfers where they don't apply (fees
/// and gas are only reported for cross-chain transfers).
public struct TransferAction: Sendable {
    /// The ID of the wallet action.
    public let id: String
    /// Current status of the action.
    public let status: TransferStatus
    /// The wallet the transfer is sent from.
    public let walletId: String
    /// ISO 8601 timestamp of when the action was created.
    public let createdAt: String
    /// The caller-provided reference ID, if one was given.
    public let referenceId: String?
    /// Why the action failed or was rejected. Present only when it did.
    public let failureMessage: String?
    /// Whether the amount is the amount sent or received.
    public let amountType: TransferAmountType?
    /// What was sent, and from where.
    public let source: TransferActionSource
    /// Who receives the transfer, and what they receive.
    public let destination: TransferActionDestination
    /// Estimated fee breakdown from the provider quote.
    public let estimatedFees: [TransferFee]?
    /// Estimated source-chain gas cost from the provider quote.
    public let estimatedGas: TransferGas?
    /// Actual fees paid, once the transfer confirms.
    public let fees: [TransferFee]?
    /// Actual source-chain gas cost, once the transfer confirms.
    public let gas: TransferGas?
}

/// The source side of a ``TransferAction``.
public struct TransferActionSource: Sendable {
    /// Named asset sent. Absent for custom-token transfers.
    public let asset: String?
    /// Token contract or mint address sent. Present for custom tokens.
    public let assetAddress: String?
    /// Decimals of the custom token, when resolved on-chain.
    public let assetDecimals: Int?
    /// Decimal amount sent on the source chain.
    public let amount: String?
    /// Chain the transfer is sent from.
    public let chain: String
}

/// The destination side of a ``TransferAction``.
public struct TransferActionDestination: Sendable {
    /// Recipient address.
    public let address: String
    /// Asset received, for cross-asset transfers.
    public let asset: String?
    /// Chain received on, for cross-chain transfers.
    public let chain: String?
    /// Amount received on the destination chain. Nil until known.
    public let amount: String?
}

/// Status of a wallet action.
public enum TransferStatus: Sendable {
    /// At least one step of the action has not finished.
    case pending
    /// Every step completed successfully.
    case succeeded
    /// Failed before any on-chain effect, so it is safe to retry.
    case rejected
    /// Something went wrong and there may be on-chain effects.
    case failed
    /// A status not yet recognized by this SDK version. Contains the raw server string for debugging.
    case unknown(String)

    /// Whether the action has stopped changing. Keep polling ``EmbeddedWallet/getTransferAction(_:)``
    /// while this is `false`.
    ///
    /// ``unknown(_:)`` is not terminal: a status this SDK version doesn't recognize could still
    /// change.
    public var isTerminal: Bool {
        switch self {
        case .pending, .unknown: false
        case .succeeded, .rejected, .failed: true
        }
    }
}

/// A fee assessed on a transfer.
public struct TransferFee: Sendable {
    /// Who the fee is paid to.
    public let type: TransferFeeType
    /// Amount in USD, as a decimal string.
    public let amount: String
    /// Address the fee is paid to, when applicable.
    public let recipient: String?
}

/// Who a ``TransferFee`` is paid to.
public enum TransferFeeType: Sendable {
    /// The relayer that submits the transaction.
    case relayer
    /// Privy.
    case privy
    /// The app developer.
    case developer
    /// A fee type not yet recognized by this SDK version. Contains the raw server string for debugging.
    case unknown(String)
}

/// Gas cost of a transfer.
public struct TransferGas: Sendable {
    /// Cost in the gas token's base units (e.g. wei).
    public let baseAmount: String
    /// Cost as a human-readable decimal string.
    public let amount: String
    /// Gas token symbol (e.g. `"ETH"`).
    public let gasAsset: String
}
