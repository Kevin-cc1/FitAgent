import SwiftUI
import SwiftData

struct ContentView: View {
    var body: some View {
        TabView {
            Tab("今日", systemImage: "sun.max") { TodayView() }
            Tab("计划", systemImage: "calendar") { PlaceholderView(title: "计划") }
            Tab("对话", systemImage: "bubble.left") { PlaceholderView(title: "对话") }
            Tab("趋势", systemImage: "chart.line.uptrend.xyaxis") { PlaceholderView(title: "趋势") }
            Tab("我", systemImage: "person") { PlaceholderView(title: "我") }
        }
        .tint(Theme.accent)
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
        .modelContainer(for: Exercise.self, inMemory: true)
}
