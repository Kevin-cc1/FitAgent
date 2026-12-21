import SwiftUI

enum Theme {
    static let accent = Color.primary              // 浅色模式黑，深色模式白
    static let onAccent = Color(.systemBackground)  // 按钮上的文字，自动反色
}

struct Exercise: Identifiable {
    let id = UUID()
    var name: String
    var detail: String
    var done = false
}
