import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var today = Calendar.current.startOfDay(for: .now)

    var body: some View {
        TabView {
            Tab("今日", systemImage: "sun.max") { TodayView(day: today).id(today) }
            Tab("计划", systemImage: "calendar") { PlanView() }
            Tab("对话", systemImage: "bubble.left") { PlaceholderView(title: "对话") }
            Tab("趋势", systemImage: "chart.line.uptrend.xyaxis") { TrendsView() }
            Tab("我", systemImage: "person") { ProfileView() }
        }
        .tint(Theme.accent)
        // 过了半夜再回到 App，今日页换成新的一天
        .onChange(of: scenePhase) {
            if scenePhase == .active { today = Calendar.current.startOfDay(for: .now) }
        }
    }
}

struct PlaceholderView: View {
    let title: String
    var body: some View {
        Text(title)
            .font(.largeTitle.bold())
            .foregroundStyle(.secondary)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Exercise.self, PlanItem.self, SavedMove.self], inMemory: true)
}
