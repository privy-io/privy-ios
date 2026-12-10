// swiftlint:disable missing_docs
public class PrivyInternal {
    private static let KEY_PLATFORM = "platform"
    private static let KEY_VERSION = "version"

    nonisolated(unsafe) internal static var settings: PrivyInternalSettings?

    @available(*, deprecated, message: "Use setConfig(platform:sdkVersion:) instead. Will be removed in a future major release.")
    public static func setConfig(config: [String: String]) {
        guard let platform = config[KEY_PLATFORM], let version = config[KEY_VERSION] else {
            return
        }

        settings = PrivyInternalSettings(platform: platform, sdkVersion: version)
    }

    /// Reserved for Privy's own platform wrapper SDKs (e.g. flutter-sdk) to report their
    /// platform/version to Privy's backend via the `privy-client` header. Gated by the
    /// `PrivyFlutterBridge` SPI, so it is invisible to normal public API consumers — only
    /// files that `@_spi(PrivyFlutterBridge) import PrivySDK` can call it.
    @_spi(PrivyFlutterBridge)
    public static func setConfig(platform: String, sdkVersion: String) {
        settings = PrivyInternalSettings(platform: platform, sdkVersion: sdkVersion)
    }

    /// Same as `setConfig(platform:sdkVersion:)`, additionally letting the wrapper SDK report extra
    /// properties (e.g. the Flutter and Dart versions) on the `sdk_initialize` analytics event. Keys
    /// must also be listed on the API-side allowlist to be persisted. Native properties
    /// (`operatingSystem`, `xcodeVersion`) take precedence over the wrapper-provided ones.
    @_spi(PrivyFlutterBridge)
    public static func setConfig(platform: String, sdkVersion: String, analyticsProperties: [String: String]) {
        settings = PrivyInternalSettings(
            platform: platform,
            sdkVersion: sdkVersion,
            analyticsProperties: analyticsProperties
        )
    }
}

internal struct PrivyInternalSettings {
    internal let platform: String
    internal let sdkVersion: String
    internal let analyticsProperties: [String: String]

    internal init(platform: String, sdkVersion: String, analyticsProperties: [String: String] = [:]) {
        self.platform = platform
        self.sdkVersion = sdkVersion
        self.analyticsProperties = analyticsProperties
    }
}

// Updated together with version.txt by release-please. A source build can be
// statically linked into the host app, whose bundle version is unrelated.
internal enum SDKVersion {
    // x-release-please-start-version
    internal static let current = "2.20.0-rc.1"
    // x-release-please-end

    // Binary prereleases historically reported the numeric framework marketing version.
    internal static var httpHeader: String {
        #if SWIFT_PACKAGE
            current
        #else
            String(current.prefix { $0 != "-" })
        #endif
    }
}
