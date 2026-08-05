// ⚠️ 预留未接线：LocalizationManager.shared.localize(...) 没有任何调用点，
// UI 字符串（PomodoroView / NotificationManager）均为硬编码中文。
// Sources/Resources/Localizable.xcstrings 仅含 10 个 key，与 UI 实际字符串脱节。
// 全量接入需要把各处硬编码替换为 localize() 调用并补全 xcstrings；当前默认
// 本地化为 zh-Hans，接入后行为无可见变化，故暂缓。保留此类型以记录本地化设计意图。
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
