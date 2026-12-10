/// A blockchain type
public enum ChainType: String, Codable, Sendable {
    /// The Ethereum blockchain type
    case ethereum = "ethereum"
    /// The Solana blockchain type
    case solana = "solana"

    /// Maps a `chain_type` sent by the API. Returns `nil` for chains the SDK doesn't support yet,
    /// so callers can exclude them instead of treating them as Ethereum.
    internal init?(chainType: String) {
        switch chainType {
        case "ethereum": self = .ethereum
        case "solana": self = .solana
        default: return nil
        }
    }
}
