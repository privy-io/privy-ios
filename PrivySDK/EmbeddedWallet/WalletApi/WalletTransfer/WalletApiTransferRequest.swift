import Foundation

// MARK: - POST /api/v1/wallets/{wallet_id}/transfer request body

/// Body of `POST /wallets/{id}/transfer`. This is also the body that gets signed, and the server
/// rejects unknown or null keys on this strict schema, so optional fields must stay omitted
/// rather than encoded as `null`. The synthesized `Encodable` does that for optionals.
internal struct WalletApiTransferRequest: Encodable {
    internal let amount: String
    internal let amountType: String?
    internal let source: Source
    internal let destination: Destination
    internal let slippageBps: Int?
    internal let referenceId: String?

    private enum CodingKeys: String, CodingKey {
        case amount
        case amountType = "amount_type"
        case source
        case destination
        case slippageBps = "slippage_bps"
        case referenceId = "reference_id"
    }

    /// Exactly one of `asset` (named) or `assetAddress` (custom token) is set.
    internal struct Source: Encodable {
        internal let asset: String?
        internal let assetAddress: String?
        internal let chain: String

        private enum CodingKeys: String, CodingKey {
            case asset
            case assetAddress = "asset_address"
            case chain
        }
    }

    internal struct Destination: Encodable {
        internal let address: String
        internal let asset: String?
        internal let chain: String?
    }
}
