import SwiftUI

enum Theme {
    static let accent = Color.primary              // 浅色模式黑，深色模式白
    static let onAccent = Color(.systemBackground)  // 按钮上的文字，自动反色
}

// 界面是中文的，日期也固定用中文，不跟着系统语言变
extension Date.FormatStyle {
    static var chinese: Date.FormatStyle {
        Date.FormatStyle(locale: Locale(identifier: "zh_CN"))
    }
}
