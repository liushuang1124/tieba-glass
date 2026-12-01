import Foundation
import Observation
import TiebaKit

/// 全局登录态。所有 API 都从这里取 client，保证带上 BDUSS/STOKEN。
@MainActor
@Observable
final class AccountStore {
    static let shared = AccountStore()

    var credentials: TiebaCredentials?
    var profile: TiebaUser?
    var errorText: String?
    var isRefreshing = false

    var isLoggedIn: Bool {
        credentials?.isUsable == true
    }

    var client: TiebaClient {
        TiebaClient(credentials: credentials)
    }

    private init() {
        if let data = KeychainStore.load(),
           let saved = try? JSONDecoder().decode(TiebaCredentials.self, from: data) {
            credentials = saved
        }
    }

    func signIn(_ credentials: TiebaCredentials) async {
        self.credentials = credentials
        persist()
        await refresh()
    }

    func signOut() {
        credentials = nil
        profile = nil
        errorText = nil
        KeychainStore.delete()
    }

    func refresh() async {
        guard credentials?.isUsable == true else { return }
        isRefreshing = true
        errorText = nil
        defer { isRefreshing = false }

        do {
            let user = try await client.currentUser()
            profile = user
            credentials?.uid = user.id
            credentials?.name = user.name
            credentials?.portrait = user.portrait ?? ""
            if let tbs = user.tbs, !tbs.isEmpty {
                credentials?.tbs = tbs
            }
            persist()
        } catch {
            if let localized = error as? LocalizedError, let description = localized.errorDescription {
                errorText = description
            } else {
                errorText = error.localizedDescription
            }
        }
    }

    private func persist() {
        guard let credentials, let data = try? JSONEncoder().encode(credentials) else { return }
        KeychainStore.save(data)
    }
}
