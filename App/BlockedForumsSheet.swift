import SwiftUI

struct BlockedForumsSheet: View {
    let store: BlockedForumsStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if store.forums.isEmpty {
                    ContentUnavailableView(
                        "还没有屏蔽任何吧",
                        systemImage: "eye.slash",
                        description: Text("在首页卡片右上角点「⋯」可以屏蔽")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(store.forums, id: \.self) { forum in
                        HStack {
                            Text("#\(forum)")
                            Spacer()
                            Button("取消屏蔽") {
                                store.unblock(forum)
                            }
                            .font(.footnote)
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
            .navigationTitle("已屏蔽的吧")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
