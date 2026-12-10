import Foundation
internal import FactoryKit

internal protocol AnalyticsRepository: Sendable {
    func logEvent(_ analyticsEvent: AnalyticsEvent) async throws
}

extension PrivyContainer {
    internal var analyticsRepository: Factory<AnalyticsRepository> {
        self { AnalyticsRepositoryImpl() }.shared
    }
}

private final class AnalyticsRepositoryImpl: AnalyticsRepository {
    private let networkService: NetworkService = resolve(\PrivyContainer.networkService)
    private let caidRepository: ClientAnalyticsIdRepository = resolve(\PrivyContainer.caidRepository)

    func logEvent(_ analyticsEvent: AnalyticsEvent) async throws {
        var request = try await networkService.makeRequest(path: "/api/v1/analytics_events", token: nil)

        let clientId = await caidRepository.loadClientId()

        var body: [String: Any] = [
            "event_name": analyticsEvent.name,
            "client_id": clientId,
        ]
        if let payload = analyticsEvent.payload {
            body["payload"] = payload
        }

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        // Analytics request expects empty response body
        let _: EmptyResponse = try await request.execute()
    }
}

private extension AnalyticsEvent {
    var name: String {
        switch self {
        case .sdkInitialize:
            "sdk_initialize"
        }
    }

    // #SdkAnalyticsAllowlist: keys (including any set by wrapper SDKs via PrivyInternal) must be listed on the API-side
    // allowlist to be persisted.
    var payload: [String: String]? {
        switch self {
        case .sdkInitialize:
            return sdkInitializePayload(
                extraProperties: PrivyInternal.settings?.analyticsProperties ?? [:],
                operatingSystem: operatingSystemDescription(),
                xcodeVersion: hostAppXcodeVersion()
            )
        }
    }
}

/// Builds the `sdk_initialize` payload. Extra properties reported by a wrapper SDK (e.g. Flutter) are merged in,
/// but native-provided keys (`operatingSystem`, `xcodeVersion`) take precedence.
internal func sdkInitializePayload(
    extraProperties: [String: String],
    operatingSystem: String,
    xcodeVersion: String?
) -> [String: String] {
    var payload = ["operatingSystem": operatingSystem]
    if let xcodeVersion {
        payload["xcodeVersion"] = xcodeVersion
    }
    return payload.merging(extraProperties) { native, _ in native }
}

/// The Xcode build number the host app was built with (e.g. `1640` for Xcode 16.4), read from the
/// app's Info.plist. This stands in for the app's Swift toolchain version, which is not available
/// at runtime: the SDK ships prebuilt, so compile-time checks would report Privy's toolchain.
private func hostAppXcodeVersion() -> String? {
    Bundle.main.object(forInfoDictionaryKey: "DTXcode") as? String
}

/// A coarse, non-identifying description of the host OS in the form `<os>:<version>`, e.g.
/// `ios:26.6.2`. Matches the format the Expo SDK reports so every platform can be read the same way.
private func operatingSystemDescription() -> String {
    #if os(iOS)
        let name = "ios"
    #else
        let name = "macos"
    #endif

    let version = ProcessInfo.processInfo.operatingSystemVersion
    // A zero patch is omitted (`ios:27.0`, not `ios:27.0.0`) to match the other SDKs.
    let components = version.patchVersion == 0
        ? [version.majorVersion, version.minorVersion]
        : [version.majorVersion, version.minorVersion, version.patchVersion]
    return "\(name):\(components.map(String.init).joined(separator: "."))"
}
