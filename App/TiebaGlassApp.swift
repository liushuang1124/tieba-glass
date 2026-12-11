import SwiftUI

@main
struct TiebaGlassApp: App {
    var body: some Scene {
        WindowGroup {
            RootTabView()
                .overlay(alignment: .top) {
                    StatusBarMaterial()
                        .frame(height: 62)
                        .ignoresSafeArea(edges: .top)
                }
        }
    }
}
