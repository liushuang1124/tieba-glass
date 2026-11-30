import SwiftUI
import TiebaKit

/// 楼中楼列表。点帖子里的「N 条楼中楼」弹出，走 `/c/f/pb/floor`。
struct SubPostSheet: View {
    let threadID: Int64
    let post: TiebaPost

    @Environment(\.dismiss) private var dismiss
    @State private var items: [TiebaSubPost] = []
    @State private var isLoading = false
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(items) { item in
                        row(item)
                    }

                    if isLoading && items.isEmpty {
                        ProgressView()
                            .padding(.vertical, 32)
                    }

                    if let errorText, items.isEmpty {
                        Text(errorText)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 24)
                    }
                }
                .padding(TiebaTheme.pagePadding)
            }
            .background(TiebaBackdrop())
            .navigationTitle("楼中楼")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .task { await load() }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func row(_ item: TiebaSubPost) -> some View {
        HStack(alignment: .top, spacing: 10) {
            AvatarView(portrait: item.portrait, size: 28)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(item.authorName)
                        .font(.caption.weight(.semibold))
                    Spacer(minLength: 0)
                    if let date = item.createdAt {
                        Text(date, format: .dateTime.month().day().hour().minute())
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Text(item.text)
                    .font(.callout)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            items = try await AccountStore.shared.client.subPosts(threadID: threadID, postID: post.id)
        } catch {
            if let localized = error as? LocalizedError, let description = localized.errorDescription {
                errorText = description
            } else {
                errorText = error.localizedDescription
            }
        }
    }
}
