import SwiftUI
import TiebaKit

struct MeView: View {
    @State private var account = AccountStore.shared
    @State private var settings = SettingsStore.shared
    @State private var showLogin = false
    @State private var cacheBytes = 0
    @State private var showClearCache = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    accountCard
                    settingsSection

                    if let errorText = account.errorText {
                        Text(errorText)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    section(title: "阅读", rows: [
                        ("图片比例", "对齐原版"),
                        ("卡片", "液态玻璃"),
                        ("转场", "缩放 (zoom)")
                    ])

                    cacheSection

                    section(title: "关于", rows: [
                        ("版本", appVersion),
                        ("模式", account.isLoggedIn ? "登录 / 只读" : "匿名 / 只读"),
                        ("数据", "贴吧公开接口")
                    ])
                }
                .padding(TiebaTheme.pagePadding)
            }
            .background(TiebaBackdrop())
            .tiebaTopBlur()
            .navigationTitle("我的")
            .task { await refreshCacheSize() }
            .alert("清理图片缓存？", isPresented: $showClearCache) {
                Button("清理", role: .destructive) {
                    Task {
                        await ImagePipeline.shared.clearCache()
                        await refreshCacheSize()
                    }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("会删除已下载的图片缓存，不影响账号、收藏和历史记录。")
            }
            .sheet(isPresented: $showLogin) {
                LoginSheet { credentials in
                    Task { await account.signIn(credentials) }
                }
            }
        }
    }

    /// 直接读安装包里的版本，装的是哪个包就显示哪个版本，避免写死对不上。
    private var appVersion: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return build.isEmpty ? short : "\(short) (\(build))"
    }

    private var accountCard: some View {
        VStack(spacing: 12) {
            if account.isLoggedIn {
                HStack(spacing: 14) {
                    AvatarView(portrait: account.profile?.portrait, size: 54)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(account.profile?.name ?? "已登录")
                            .font(.headline)
                        Text("UID \(account.credentials?.uid ?? "")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }

                HStack(spacing: 10) {
                    Button {
                        Task { await account.refresh() }
                    } label: {
                        Text(account.isRefreshing ? "刷新中…" : "刷新资料")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Button(role: .destructive) {
                        account.signOut()
                    } label: {
                        Text("退出登录")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
                .font(.subheadline)
            } else {
                HStack(spacing: 14) {
                    Circle()
                        .fill(.quaternary)
                        .frame(width: 54, height: 54)
                        .overlay {
                            Image(systemName: "person.fill")
                                .foregroundStyle(.secondary)
                        }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("未登录")
                            .font(.headline)
                        Text("登录后可读取关注/收藏，发帖回复下一版开放")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }

                Button {
                    showLogin = true
                } label: {
                    Text("登录贴吧账号")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .glassCard()
    }

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("内容与图片")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)

            VStack(spacing: 0) {
                Toggle("自动高清图片", isOn: Binding(
                    get: { settings.autoHighQuality },
                    set: { settings.setAutoHighQuality($0) }
                ))
                .padding(.vertical, 9)

                Divider().opacity(0.4)

                Toggle("屏蔽视频帖子", isOn: Binding(
                    get: { settings.hideVideoThreads },
                    set: { settings.setHideVideoThreads($0) }
                ))
                .padding(.vertical, 9)
            }
            .font(.subheadline)
            .padding(.horizontal, 14)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private var cacheSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("存储")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)

            Button {
                showClearCache = true
            } label: {
                HStack {
                    Text("清理图片缓存")
                    Spacer(minLength: 8)
                    Text(cacheLabel)
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .font(.subheadline)
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var cacheLabel: String {
        guard cacheBytes > 0 else { return "0 KB" }
        return ByteCountFormatter.string(fromByteCount: Int64(cacheBytes), countStyle: .file)
    }

    private func refreshCacheSize() async {
        cacheBytes = await ImagePipeline.shared.cacheDiskBytes()
    }

    private func section(title: String, rows: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)

            VStack(spacing: 0) {
                ForEach(rows.indices, id: \.self) { index in
                    HStack {
                        Text(rows[index].0)
                        Spacer(minLength: 8)
                        Text(rows[index].1)
                            .foregroundStyle(.secondary)
                    }
                    .font(.subheadline)
                    .padding(.vertical, 11)

                    if index != rows.count - 1 {
                        Divider().opacity(0.4)
                    }
                }
            }
            .padding(.horizontal, 14)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }
}
