import SwiftUI

@main
struct TiebaGlassApp: App {
    var body: some Scene {
        WindowGroup {
            RootTabView()
                .overlay(alignment: .top) {
                    TopGradientBlur()
                        .ignoresSafeArea(edges: .top)
                }
        }
    }
}
