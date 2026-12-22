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
    var planUID: UUID?              // 来自周计划的哪个动作，自己加的为 nil
    var customized: Bool = false    // 今天单独改过，不再跟着计划变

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

// 周计划里的一个动作：每周重复
@Model
final class PlanItem {
    var weekday: Int        // 1 = 周日，2 = 周一 … 7 = 周六
    var name: String
    var order: Int
    var setCount: Int
    var reps: Int
    var weight: Double      // kg，0 表示徒手
    var uid: UUID?          // 跟今日动作对应的编号

    init(weekday: Int, name: String, order: Int, setCount: Int, reps: Int, weight: Double) {
        self.weekday = weekday
        self.name = name
        self.order = order
        self.setCount = setCount
        self.reps = reps
        self.weight = weight
        self.uid = UUID()
    }

    var summary: String {
        var text = "\(setCount) × \(reps)"
        if weight > 0 { text += " · \(weight.formatted()) kg" }
        return text
    }

    func makeSets() -> [SetEntry] {
        (0..<setCount).map { _ in SetEntry(reps: reps, weight: weight) }
    }

    // 今天的动作是否跟计划一致
    func matches(_ exercise: Exercise) -> Bool {
        exercise.name == name && exercise.sets.count == setCount
            && exercise.sets.allSatisfy { $0.reps == reps && $0.weight == weight }
    }
}

// 常用动作：添加过的自动记住，连同上次的组数、次数和重量
@Model
final class SavedMove {
    var name: String
    var setCount: Int
    var reps: Int
    var weight: Double
    var lastUsed: Date
    var partName: String?       // 自己新建的动作属于哪个部位

    init(name: String, setCount: Int, reps: Int, weight: Double, partName: String?) {
        self.name = name
        self.partName = partName
        self.setCount = setCount
        self.reps = reps
        self.weight = weight
        self.lastUsed = .now
    }

    var part: BodyPart? {
        partName.flatMap(BodyPart.init(rawValue:)) ?? MoveLibrary.move(named: name)?.part
    }

    var summary: String {
        var text = "\(setCount) × \(reps)"
        if weight > 0 { text += " · \(weight.formatted()) kg" }
        return text
    }
}
