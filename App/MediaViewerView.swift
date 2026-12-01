import Foundation
import SwiftUI
import TiebaKit

struct MediaViewerView: View {
    let images: [TiebaImage]

    @State private var index: Int
    @Environment(\.dismiss) private var dismiss

    init(images: [TiebaImage], startID: String) {
        self.images = images
        let start = images.firstIndex(where: { $0.id == startID }) ?? 0
        _index = State(initialValue: start)
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()

            TabView(selection: $index) {
                ForEach(images.indices, id: \.self) { position in
                    ZStack {
                        // 点空白处直接关闭；点图片本身不触发，留给双击缩放
                        Color.black
                            .ignoresSafeArea()
                            .onTapGesture { dismiss() }
                        ZoomableImage(url: images[position].original ?? images[position].thumbnail)
                    }
                    .tag(position)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea()

            closeButton
        }
        .statusBarHidden()
    }

    private var closeButton: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 15, weight: .bold))
                .frame(width: 38, height: 38)
                .glassEffect(.regular, in: Circle())
        }
        .padding(.top, 18)
        .padding(.trailing, 18)
    }
}

private struct ZoomableImage: View {
    let url: URL?

    @State private var scale: CGFloat = 1
    @State private var committedScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var committedOffset: CGSize = .zero

    var body: some View {
        CachedAsyncImage(url: url, targetSize: nil) { phase in
            if let image = phase.image {
                image.resizable().scaledToFit()
            } else if phase.error != nil {
                Image(systemName: "photo")
                    .font(.largeTitle)
                    .foregroundStyle(.white.opacity(0.35))
            } else {
                ProgressView().tint(.white)
            }
        }
        .scaleEffect(scale)
        .offset(offset)
        .gesture(magnify)
        .simultaneousGesture(drag)
        .onTapGesture(count: 2) { toggleZoom() }
    }

    private var magnify: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                scale = min(max(committedScale * value.magnification, 1), 4)
            }
            .onEnded { _ in
                committedScale = scale
                if scale <= 1 {
                    offset = .zero
                    committedOffset = .zero
                }
            }
    }

    private var drag: some Gesture {
        DragGesture()
            .onChanged { value in
                guard scale > 1 else { return }
                offset = CGSize(
                    width: committedOffset.width + value.translation.width,
                    height: committedOffset.height + value.translation.height
                )
            }
            .onEnded { _ in
                committedOffset = offset
            }
    }

    private func toggleZoom() {
        withAnimation(.snappy) {
            if scale > 1 {
                scale = 1
                committedScale = 1
                offset = .zero
                committedOffset = .zero
            } else {
                scale = 2.4
                committedScale = 2.4
            }
        }
    }
}
