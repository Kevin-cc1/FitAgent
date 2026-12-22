import Foundation
import SwiftData

// 一组：次数、重量、是否完成
struct SetEntry: Codable, Identifiable, Hashable {
    var id = UUID()
    var reps: Int
    var weight: Double      // kg，0 表示徒手
    var done = false
}

// 一个动作：会被保存到手机里
@Model
final class Exercise {
    var name: String
    var day: Date           // 属于哪一天
    var order: Int          // 排序
    var sets: [SetEntry]

    init(name: String, day: Date = .now, order: Int = 0, sets: [SetEntry]) {
        self.name = name
        self.day = Calendar.current.startOfDay(for: day)
        self.order = order
        self.sets = sets
    }

    var doneCount: Int { sets.filter(\.done).count }
    var isDone: Bool { !sets.isEmpty && doneCount == sets.count }

    // 整个动作一键勾选 / 取消
    func toggleAll() {
        let target = !isDone
        for i in sets.indices { sets[i].done = target }
    }
}
