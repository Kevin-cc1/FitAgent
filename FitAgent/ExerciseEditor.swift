import SwiftUI
import SwiftData

struct ExerciseEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let exercise: Exercise?     // nil = 新建，有值 = 编辑
    let nextOrder: Int

    @State private var name = ""
    @State private var setCount = 3
    @State private var reps = 10
    @State private var weight = 0.0

    private var weightText: String {
        weight == 0 ? "徒手" : "\(weight.formatted()) kg"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("动作") {
                    TextField("例如：哑铃推举", text: $name)
                }
                Section("训练量") {
                    Stepper("组数　\(setCount)", value: $setCount, in: 1...10)
                    Stepper("每组次数　\(reps)", value: $reps, in: 1...50)
                    Stepper("重量　\(weightText)", value: $weight, in: 0...200, step: 2.5)
                }
            }
            .navigationTitle(exercise == nil ? "添加动作" : "编辑动作")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: load)
        }
        .presentationDetents([.medium, .large])
    }

    // 编辑时：把原来的数据填进表单
    private func load() {
        guard let exercise else { return }
        name = exercise.name
        if let first = exercise.sets.first {
            setCount = exercise.sets.count
            reps = first.reps
            weight = first.weight
        }
    }

    // 保存：编辑就更新，新建就插入数据库
    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if let exercise {
            let old = exercise.sets
            exercise.name = trimmed
            exercise.sets = (0..<setCount).map { i in
                SetEntry(reps: reps, weight: weight, done: i < old.count ? old[i].done : false)
            }
        } else {
            let sets = (0..<setCount).map { _ in SetEntry(reps: reps, weight: weight) }
            context.insert(Exercise(name: trimmed, order: nextOrder, sets: sets))
        }
        dismiss()
    }
}
