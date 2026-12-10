import Foundation

/// Parameters for a token transfer out of a TEE embedded wallet.
///
/// A transfer is same-chain and same-asset unless ``destination`` names a different
/// ``TransferDestination/chain`` or ``TransferDestination/asset``, in which case ``amountType``
/// is required.
public struct TransferParams: Sendable {
    /// Amount as a decimal string in the token's standard unit (e.g. `"1.5"` for 1.5 USDC), not the
    /// smallest on-chain unit. At most 100 characters. For ``TransferAmountType/exactInput`` this is
    /// the amount sent; for ``TransferAmountType/exactOutput`` it is the exact amount received.
    public let amount: String
    /// The asset to send from this wallet.
    public let asset: TransferAsset
    /// The chain to send from. Use ``TransactionChain/custom(_:)`` for chains without a predefined
    /// case, such as other testnets.
    public let chain: TransactionChain
    /// Where the funds go.
    public let destination: TransferDestination
    /// Whether ``amount`` is the amount sent or received. Required for cross-chain and cross-asset
    /// transfers.
    public let amountType: TransferAmountType?
    /// Maximum allowed slippage in basis points (1 bps = 0.01%), 0 to 10,000. Only applies to
    /// cross-chain and cross-asset transfers; omit to use the provider default.
    public let slippageBps: Int?
    /// Optional caller-provided identifier to correlate the action with your own records. 1 to 64
    /// characters, and unique per app.
    public let referenceId: String?

    public init(
        amount: String,
        asset: TransferAsset,
        chain: TransactionChain,
        destination: TransferDestination,
        amountType: TransferAmountType? = nil,
        slippageBps: Int? = nil,
        referenceId: String? = nil
    ) {
        self.amount = amount
        self.asset = asset
        self.chain = chain
        self.destination = destination
        self.amountType = amountType
        self.slippageBps = slippageBps
        self.referenceId = referenceId
    }
}

/// The asset being sent.
public enum TransferAsset: Sendable {
    /// A first-class asset maintained by Privy: `"usdc"`, `"usdb"`, `"usdt"`, `"eurc"`, `"ousd"`,
    /// `"pathusd"`, `"eth"` (native Ethereum) or `"sol"` (native Solana).
    case named(String)
    /// A token identified by its contract address (EVM) or mint address (Solana).
    case custom(address: String)
}

/// The recipient of a transfer.
public struct TransferDestination: Sendable {
    /// Recipient address: hex for EVM chains, base58 for Solana.
    public let address: String
    /// The asset the recipient receives, when different from the asset sent. Required for
    /// cross-asset transfers.
    public let asset: String?
    /// The chain the recipient receives on, when different from the chain sent from. Required for
    /// cross-chain transfers.
    public let chain: TransactionChain?

    public init(address: String, asset: String? = nil, chain: TransactionChain? = nil) {
        self.address = address
        self.asset = asset
        self.chain = chain
    }
}

/// Whether a transfer amount refers to the asset sent or the asset received.
public enum TransferAmountType: Sendable {
    /// The amount is what the wallet sends.
    case exactInput
    /// The amount is what the destination receives.
    case exactOutput
}
