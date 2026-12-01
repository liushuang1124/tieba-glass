import Foundation
import UIKit
import SwiftUI
import TiebaKit

struct ForumView: View {
    let forumName: String

    @State private var model = ForumFeedModel()
    @State private var onlyGood = false
    @State private var sort: TiebaForumSort = .replyTime
    @Namespace private var zoom

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                filterBar

                ForEach(visibleThreads) { thread in
                    NavigationLink(value: ThreadRoute(threadID: thread.id, forum: forumName)) {
                        ThreadRow(thread: thread)
                    }
                    .buttonStyle(.plain)
                    .matchedTransitionSource(id: thread.id, in: zoom)
                    .onAppear {
                        guard thread.id == visibleThreads.last?.id else { return }
                        Task { await model.loadMore(forum: forumName) }
                    }
                }

                if model.isLoading {
                    ProgressView()
                        .padding(.vertical, 14)
                }

                if let errorText = model.errorText, model.threads.isEmpty {
                    Text(errorText)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 24)
                }
            }
            .padding(.horizontal, TiebaTheme.pagePadding)
            .padding(.vertical, 12)
        }
        .background(TiebaBackdrop())
        .background(SwipeBackEnabler().frame(width: 0, height: 0))
        .tiebaTopBlur()
        .navigationTitle(forumName)
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await model.reload(forum: forumName, sort: sort, onlyGood: onlyGood) }
        .task { await model.loadIfNeeded(forum: forumName, sort: sort, onlyGood: onlyGood) }
        .onChange(of: onlyGood) { _, _ in
            Task { await model.reload(forum: forumName, sort: sort, onlyGood: onlyGood) }
        }
        .onChange(of: sort) { _, _ in
            Task { await model.reload(forum: forumName, sort: sort, onlyGood: onlyGood) }
        }
        .navigationDestination(for: ThreadRoute.self) { route in
            ThreadView(route: route)
                .navigationTransition(.zoom(sourceID: route.threadID, in: zoom))
        }
    }

    private var visibleThreads: [ForumThread] {
        SettingsStore.shared.hideVideoThreads
            ? model.threads.filter { !$0.hasVideo }
            : model.threads
    }

    private var filterBar: some View {        HStack(spacing: 10) {
            Picker("分类", selection: $onlyGood) {
                Text("最新").tag(false)
                Text("精华").tag(true)
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 170)

            Menu {
                Picker("排序", selection: $sort) {
                    Text("回复时间").tag(TiebaForumSort.replyTime)
                    Text("发帖时间").tag(TiebaForumSort.createTime)
                }
            } label: {
                Label(sort == .replyTime ? "回复时间" : "发帖时间", systemImage: "arrow.up.arrow.down")
                    .font(.footnote)
            }
            .glassPill()

            Spacer(minLength: 0)
        }
        .padding(.bottom, 2)
    }
}

struct ThreadRow: View {
    let thread: ForumThread

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if thread.isTop {
                    badge("置顶", color: .orange)
                }
                if thread.isGood {
                    badge("精品", color: .blue)
                }
                Text(thread.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }

            if !thread.abstractText.isEmpty {
                Text(thread.abstractText)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            if !thread.previewImages.isEmpty {
                HStack(spacing: 4) {
                    ForEach(thread.previewImages.prefix(3)) { image in
                        MediaThumb(image: image, size: 62)
                    }
                    Spacer(minLength: 0)
                }
            }

            HStack(spacing: 12) {
                Label("\(thread.replyCount)", systemImage: "bubble.right")
                Label("\(thread.viewCount)", systemImage: "eye")
                Spacer(minLength: 8)
                Text(thread.authorName)
                    .lineLimit(1)
                Text(relativeTime)
                    .foregroundStyle(.tertiary)
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .background(
            Color(uiColor: .systemBackground),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .foregroundStyle(color)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
    }

    private var relativeTime: String {
        guard let date = thread.lastReplyAt else { return "" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
