import SwiftUI

struct MeView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    profileCard
                    section(title: "阅读", rows: [
                        ("图片比例", "对齐原版"),
                        ("卡片", "液态玻璃"),
                        ("转场", "缩放 (zoom)")
                    ])
                    section(title: "关于", rows: [
                        ("版本", "0.1.0"),
                        ("模式", "只读 / 匿名"),
                        ("数据", "贴吧公开接口")
                    ])
                }
                .padding(TiebaTheme.pagePadding)
            }
            .background(TiebaBackdrop())
            .navigationTitle("我的")
        }
    }

    private var profileCard: some View {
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
                Text("当前为只读浏览模式")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .glassCard()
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
