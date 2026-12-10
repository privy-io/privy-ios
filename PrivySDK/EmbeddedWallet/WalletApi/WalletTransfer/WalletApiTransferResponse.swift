import Foundation

// MARK: - POST /api/v1/wallets/{wallet_id}/transfer and GET /api/v1/wallets/{wallet_id}/actions/{action_id} response body

internal struct WalletApiTransferResponse: Decodable {
    internal let id: String
    internal let type: String?
    internal let status: String
    internal let walletId: String
    internal let createdAt: String
    internal let referenceId: String?
    internal let failureReason: FailureReason?
    internal let amountType: String?
    internal let sourceAsset: String?
    internal let sourceAssetAddress: String?
    internal let sourceAssetDecimals: Int?
    internal let sourceAmount: String?
    internal let sourceChain: String
    internal let destinationAddress: String
    internal let destinationAsset: String?
    internal let destinationChain: String?
    internal let destinationAmount: String?
    internal let estimatedFees: [FeeLineItem]?
    internal let estimatedGas: Gas?
    internal let fees: [FeeLineItem]?
    internal let gas: Gas?

    private enum CodingKeys: String, CodingKey {
        case id
        case type
        case status
        case walletId = "wallet_id"
        case createdAt = "created_at"
        case referenceId = "reference_id"
        case failureReason = "failure_reason"
        case amountType = "amount_type"
        case sourceAsset = "source_asset"
        case sourceAssetAddress = "source_asset_address"
        case sourceAssetDecimals = "source_asset_decimals"
        case sourceAmount = "source_amount"
        case sourceChain = "source_chain"
        case destinationAddress = "destination_address"
        case destinationAsset = "destination_asset"
        case destinationChain = "destination_chain"
        case destinationAmount = "destination_amount"
        case estimatedFees = "estimated_fees"
        case estimatedGas = "estimated_gas"
        case fees
        case gas
    }

    internal struct FailureReason: Decodable {
        internal let message: String
    }

    internal struct FeeLineItem: Decodable {
        internal let type: String
        internal let amount: String
        internal let recipient: String?
    }

    internal struct Gas: Decodable {
        internal let baseAmount: String
        internal let amount: String
        internal let gasAsset: String

        private enum CodingKeys: String, CodingKey {
            case baseAmount = "base_amount"
            case amount
            case gasAsset = "gas_asset"
        }
    }
}
