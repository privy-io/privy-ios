import Foundation

// MARK: - GET /api/v1/wallets/{wallet_id}/actions/{action_id} response body

/// A wallet action, discriminated by its `type`, mirroring the API's discriminated union.
///
/// New action types the API returns should get a new case here, keeping the repository a 1:1
/// mapping of the API. Callers that only care about one action type are responsible for
/// extracting it and rejecting the rest.
internal enum WalletApiActionResponse: Decodable {
    case transfer(WalletApiTransferResponse)
    /// An action type this SDK version doesn't parse yet.
    case unsupported(type: String?)

    private enum CodingKeys: String, CodingKey {
        case type
    }

    internal init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decodeIfPresent(String.self, forKey: .type)

        switch type {
        // Older actions may omit `type` entirely; treat that as a transfer for back-compat.
        case "transfer", nil:
            self = .transfer(try WalletApiTransferResponse(from: decoder))
        default:
            self = .unsupported(type: type)
        }
    }
}
