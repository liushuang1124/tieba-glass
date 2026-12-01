import Foundation
import Observation

@MainActor
@Observable
final class SettingsStore {
    static let shared = SettingsStore()

    private enum Key {
        static let autoHighQuality = "settings.autoHighQualityImages"
        static let hideVideoThreads = "settings.hideVideoThreads"
    }

    var autoHighQuality: Bool
    var hideVideoThreads: Bool

    var isLowPowerMode: Bool {
        ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    /// 低电量模式强制用缩略图，减少解码和网络开销。
    var effectiveHighQuality: Bool {
        autoHighQuality && !isLowPowerMode
    }

    private init() {
        let defaults = UserDefaults.standard
        autoHighQuality = defaults.object(forKey: Key.autoHighQuality) as? Bool ?? true
        hideVideoThreads = defaults.object(forKey: Key.hideVideoThreads) as? Bool ?? false
    }

    func setAutoHighQuality(_ value: Bool) {
        autoHighQuality = value
        UserDefaults.standard.set(value, forKey: Key.autoHighQuality)
    }

    func setHideVideoThreads(_ value: Bool) {
        hideVideoThreads = value
        UserDefaults.standard.set(value, forKey: Key.hideVideoThreads)
    }
}
