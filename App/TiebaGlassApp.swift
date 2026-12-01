import SwiftUI

@main
struct TiebaGlassApp: App {
    var body: some Scene {
        WindowGroup {
            RootTabView()
                .overlay(alignment: .top) {
                    TopBlurBand()
                        .ignoresSafeArea(edges: .top)
                }
        }
    }
}
