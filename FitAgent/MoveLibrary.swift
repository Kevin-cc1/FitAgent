import Foundation

// 训练部位
enum BodyPart: String, CaseIterable, Identifiable {
    case chest = "胸"
    case back = "背"
    case shoulder = "肩"
    case arm = "手臂"
    case leg = "腿"
    case glute = "臀"
    case abs = "腹"
    case waist = "腰"

    var id: String { rawValue }
    // 圆形图标里只放一个字
    var short: String { self == .arm ? "臂" : rawValue }
}

// 内置动作库：每个部位挑几个常见的
struct LibraryMove: Identifiable {
    let name: String
    let part: BodyPart
    let equipment: String
    let sets: Int
    let reps: Int
    var id: String { name }
}

enum MoveLibrary {
    static let bodyweight = "徒手"

    static let all: [LibraryMove] = [
        LibraryMove(name: "杠铃卧推", part: .chest, equipment: "杠铃", sets: 4, reps: 8),
        LibraryMove(name: "哑铃卧推", part: .chest, equipment: "哑铃", sets: 4, reps: 10),
        LibraryMove(name: "上斜哑铃卧推", part: .chest, equipment: "哑铃", sets: 3, reps: 10),
        LibraryMove(name: "蝴蝶机夹胸", part: .chest, equipment: "器械", sets: 3, reps: 12),
        LibraryMove(name: "俯卧撑", part: .chest, equipment: bodyweight, sets: 3, reps: 12),

        LibraryMove(name: "引体向上", part: .back, equipment: bodyweight, sets: 3, reps: 6),
        LibraryMove(name: "高位下拉", part: .back, equipment: "器械", sets: 4, reps: 10),
        LibraryMove(name: "坐姿划船", part: .back, equipment: "器械", sets: 3, reps: 10),
        LibraryMove(name: "杠铃划船", part: .back, equipment: "杠铃", sets: 4, reps: 8),
        LibraryMove(name: "哑铃划船", part: .back, equipment: "哑铃", sets: 4, reps: 10),

        LibraryMove(name: "哑铃推举", part: .shoulder, equipment: "哑铃", sets: 3, reps: 10),
        LibraryMove(name: "杠铃推举", part: .shoulder, equipment: "杠铃", sets: 4, reps: 8),
        LibraryMove(name: "哑铃侧平举", part: .shoulder, equipment: "哑铃", sets: 3, reps: 12),
        LibraryMove(name: "哑铃俯身飞鸟", part: .shoulder, equipment: "哑铃", sets: 3, reps: 12),
        LibraryMove(name: "绳索面拉", part: .shoulder, equipment: "绳索", sets: 3, reps: 15),

        LibraryMove(name: "哑铃弯举", part: .arm, equipment: "哑铃", sets: 3, reps: 12),
        LibraryMove(name: "哑铃锤式弯举", part: .arm, equipment: "哑铃", sets: 3, reps: 12),
        LibraryMove(name: "杠铃弯举", part: .arm, equipment: "杠铃", sets: 3, reps: 10),
        LibraryMove(name: "绳索下压", part: .arm, equipment: "绳索", sets: 3, reps: 12),
        LibraryMove(name: "哑铃颈后臂屈伸", part: .arm, equipment: "哑铃", sets: 3, reps: 12),

        LibraryMove(name: "杠铃深蹲", part: .leg, equipment: "杠铃", sets: 4, reps: 8),
        LibraryMove(name: "哑铃深蹲", part: .leg, equipment: "哑铃", sets: 4, reps: 10),
        LibraryMove(name: "腿举", part: .leg, equipment: "器械", sets: 4, reps: 10),
        LibraryMove(name: "腿屈伸", part: .leg, equipment: "器械", sets: 3, reps: 12),
        LibraryMove(name: "腿弯举", part: .leg, equipment: "器械", sets: 3, reps: 12),
        LibraryMove(name: "弓步蹲", part: .leg, equipment: bodyweight, sets: 3, reps: 10),
        LibraryMove(name: "提踵", part: .leg, equipment: bodyweight, sets: 3, reps: 15),

        LibraryMove(name: "杠铃臀推", part: .glute, equipment: "杠铃", sets: 4, reps: 10),
        LibraryMove(name: "哑铃罗马尼亚硬拉", part: .glute, equipment: "哑铃", sets: 3, reps: 10),
        LibraryMove(name: "哑铃保加利亚分腿蹲", part: .glute, equipment: "哑铃", sets: 3, reps: 10),
        LibraryMove(name: "髋外展", part: .glute, equipment: "器械", sets: 3, reps: 15),
        LibraryMove(name: "臀桥", part: .glute, equipment: bodyweight, sets: 3, reps: 15),

        LibraryMove(name: "卷腹", part: .abs, equipment: bodyweight, sets: 3, reps: 15),
        LibraryMove(name: "仰卧抬腿", part: .abs, equipment: bodyweight, sets: 3, reps: 12),
        LibraryMove(name: "悬垂举腿", part: .abs, equipment: bodyweight, sets: 3, reps: 10),
        LibraryMove(name: "俄罗斯转体", part: .abs, equipment: bodyweight, sets: 3, reps: 20),
        LibraryMove(name: "绳索卷腹", part: .abs, equipment: "绳索", sets: 3, reps: 12),

        LibraryMove(name: "山羊挺身", part: .waist, equipment: bodyweight, sets: 3, reps: 12),
        LibraryMove(name: "超人式", part: .waist, equipment: bodyweight, sets: 3, reps: 12),
        LibraryMove(name: "鸟狗式", part: .waist, equipment: bodyweight, sets: 3, reps: 10),
        LibraryMove(name: "杠铃硬拉", part: .waist, equipment: "杠铃", sets: 3, reps: 5)
    ]

    private static let byName = Dictionary(all.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })

    static func move(named name: String) -> LibraryMove? { byName[name] }

    static func moves(for part: BodyPart) -> [LibraryMove] { all.filter { $0.part == part } }

    // 这个动作是不是要用器材（所以重量不该是 0）
    static func usesEquipment(_ name: String) -> Bool {
        if let move = move(named: name) { return move.equipment != bodyweight }
        return ["哑铃", "杠铃", "器械", "绳索"].contains { name.contains($0) }
    }
}
