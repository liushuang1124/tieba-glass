import Foundation
import Observation

/// 本地屏蔽的吧。首页推荐流会过滤掉这些吧的帖子。
@MainActor
@Observable
final class BlockedForumsStore {
    static let shared = BlockedForumsStore()

    private let storageKey = "settings.blockedForums"
    private(set) var forums: [String] = []

    private init() {
        forums = UserDefaults.standard.stringArray(forKey: storageKey) ?? []
    }

    func isBlocked(_ forum: String) -> Bool {
        forums.contains { $0.caseInsensitiveCompare(forum) == .orderedSame }
    }

    func block(_ forum: String) {
        let trimmed = forum.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isBlocked(trimmed) else { return }
        forums.append(trimmed)
        persist()
    }

    func unblock(_ forum: String) {
        forums.removeAll { $0.caseInsensitiveCompare(forum) == .orderedSame }
        persist()
    }

    private func persist() {
        UserDefaults.standard.set(forums, forKey: storageKey)
    }
}
