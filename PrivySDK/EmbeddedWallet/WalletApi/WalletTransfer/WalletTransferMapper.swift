import Foundation

extension TransferParams {
    internal func toApiRequest() -> WalletApiTransferRequest {
        let source = switch asset {
        case .named(let symbol):
            WalletApiTransferRequest.Source(asset: symbol, assetAddress: nil, chain: chain.queryValue)
        case .custom(let address):
            WalletApiTransferRequest.Source(asset: nil, assetAddress: address, chain: chain.queryValue)
        }

        return WalletApiTransferRequest(
            amount: amount,
            amountType: amountType?.apiValue,
            source: source,
            destination: WalletApiTransferRequest.Destination(
                address: destination.address,
                asset: destination.asset,
                chain: destination.chain?.queryValue
            ),
            slippageBps: slippageBps,
            referenceId: referenceId
        )
    }
}

extension TransferAmountType {
    fileprivate var apiValue: String {
        switch self {
        case .exactInput: "exact_input"
        case .exactOutput: "exact_output"
        }
    }
}

extension WalletApiTransferResponse {
    internal func toTransferAction() -> TransferAction {
        TransferAction(
            id: id,
            status: Self.mapStatus(status),
            walletId: walletId,
            createdAt: createdAt,
            referenceId: referenceId,
            failureMessage: failureReason?.message,
            amountType: amountType.flatMap(Self.mapAmountType),
            source: TransferActionSource(
                asset: sourceAsset,
                assetAddress: sourceAssetAddress,
                assetDecimals: sourceAssetDecimals,
                amount: sourceAmount,
                chain: sourceChain
            ),
            destination: TransferActionDestination(
                address: destinationAddress,
                asset: destinationAsset,
                chain: destinationChain,
                amount: destinationAmount
            ),
            estimatedFees: estimatedFees?.map(Self.mapFee),
            estimatedGas: estimatedGas.map(Self.mapGas),
            fees: fees?.map(Self.mapFee),
            gas: gas.map(Self.mapGas)
        )
    }

    private static func mapStatus(_ status: String) -> TransferStatus {
        switch status {
        case "pending": .pending
        case "succeeded": .succeeded
        case "rejected": .rejected
        case "failed": .failed
        default: .unknown(status)
        }
    }

    /// An amount type the server adds later shouldn't fail the whole response, and the public enum
    /// has no unknown case to hold it, so it's reported as absent.
    private static func mapAmountType(_ value: String) -> TransferAmountType? {
        switch value {
        case "exact_input": .exactInput
        case "exact_output": .exactOutput
        default: nil
        }
    }

    private static func mapFee(_ fee: FeeLineItem) -> TransferFee {
        let type: TransferFeeType = switch fee.type {
        case "relayer": .relayer
        case "privy": .privy
        case "developer": .developer
        default: .unknown(fee.type)
        }
        return TransferFee(type: type, amount: fee.amount, recipient: fee.recipient)
    }

    private static func mapGas(_ gas: Gas) -> TransferGas {
        TransferGas(baseAmount: gas.baseAmount, amount: gas.amount, gasAsset: gas.gasAsset)
    }
}
