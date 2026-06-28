import Foundation

/// Manages localized string lookups for the Poda application.
public final class LocalizationManager {

    // MARK: - Singleton

    /// The shared localization manager instance.
    public static let shared = LocalizationManager()

    // MARK: - Initialization

    /// The bundle in which localized resources are searched.
    private let bundle: Bundle

    /// Initializes a new localization manager.
    /// - Parameter bundle: The resource bundle to search. Defaults to the main bundle.
    public init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    // MARK: - Public API

    /// Looks up a localized string for the given key.
    /// - Parameters:
    ///   - key: The localization key to look up.
    ///   - defaultValue: The value to return when the key is not found. Defaults to the key itself.
    /// - Returns: The localized string for ``key``, or ``defaultValue`` when unavailable.
    public func localize(key: String, defaultValue: String = "") -> String {
        let value = bundle.localizedString(forKey: key, value: defaultValue, table: nil)
        return value
    }

    /// Invalidates the internal localized string cache.
    public func reload() {
        // Cache invalidation not supported on this platform
    }
}
