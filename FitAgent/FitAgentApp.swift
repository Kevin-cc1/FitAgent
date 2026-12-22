import SwiftUI
import SwiftData

@main
struct FitAgentApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [Exercise.self, PlanItem.self, SavedMove.self])
    }
}
