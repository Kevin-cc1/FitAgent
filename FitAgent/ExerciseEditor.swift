import SwiftUI
import SwiftData

struct ExerciseEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let exercise: Exercise?     // nil = 新建，有值 = 编辑
    let nextOrder: Int

    @State private var name: String
    @State private var setCount: Double
    @State private var reps: Double
    @State private var weight: Double
    @FocusState private var nameFocused: Bool

    // 编辑时填入原来的数据，新建时用默认值
    init(exercise: Exercise?, nextOrder: Int) {
        self.exercise = exercise
        self.nextOrder = nextOrder
        let first = exercise?.sets.first
        _name = State(initialValue: exercise?.name ?? "")
        _setCount = State(initialValue: first == nil ? 3 : Double(exercise?.sets.count ?? 3))
        _reps = State(initialValue: Double(first?.reps ?? 10))
        _weight = State(initialValue: first?.weight ?? 0)
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            closeButton

            TextField("动作名称", text: $name)
                .font(.system(size: 36, weight: .heavy))
                .focused($nameFocused)
                .submitLabel(.done)

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    NumberField(title: "组数", value: $setCount, range: 1...20)
                    NumberField(title: "次数", value: $reps, range: 1...100)
                    NumberField(title: "重量 kg", value: $weight, range: 0...500, allowsDecimal: true)
                }
                Text("重量填 0 表示徒手")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .safeAreaInset(edge: .bottom) { saveButton }
        .presentationDetents([.large])
        .presentationBackground(Color(.systemBackground))   // 不透明，后面的按钮不会透上来
        .onAppear { nameFocused = exercise == nil }
    }

    private var closeButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "xmark")
                .font(.headline)
                .foregroundStyle(Theme.accent)
                .frame(width: 44, height: 44)
                .background(Color(.secondarySystemBackground), in: Circle())
        }
        .accessibilityLabel("取消")
    }

    private var saveButton: some View {
        Button(action: save) {
            Text(exercise == nil ? "添加" : "保存")
                .font(.headline)
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(Theme.accent, in: Capsule())
        }
        .disabled(trimmedName.isEmpty)
        .opacity(trimmedName.isEmpty ? 0.3 : 1)
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }

    // 保存：编辑就更新，新建就插入数据库
    private func save() {
        if let exercise {
            let old = exercise.sets
            exercise.name = trimmedName
            exercise.sets = (0..<Int(setCount)).map { i in
                SetEntry(reps: Int(reps), weight: weight, done: i < old.count ? old[i].done : false)
            }
        } else {
            let sets = (0..<Int(setCount)).map { _ in SetEntry(reps: Int(reps), weight: weight) }
            context.insert(Exercise(name: trimmedName, order: nextOrder, sets: sets))
        }
        dismiss()
    }
}

// MARK: - 数字输入框：点一下直接输入，旧数字变成灰色提示；没输入就保持原来的值
struct NumberField: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var allowsDecimal = false

    @State private var text = ""
    @FocusState private var focused: Bool

    private var valueText: String {
        value.formatted(.number.grouping(.never).precision(.fractionLength(0...2)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            TextField(title, text: $text, prompt: Text(valueText))
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.5)
                .keyboardType(allowsDecimal ? .decimalPad : .numberPad)
                .focused($focused)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .stroke(Theme.accent, lineWidth: focused ? 2 : 0)
        }
        .contentShape(Rectangle())
        .onTapGesture { focused = true }        // 点整个方块都能输入
        .onAppear { text = valueText }
        .onChange(of: focused) { text = focused ? "" : valueText }
        .onChange(of: text) { update() }
    }

    // 超出范围的数字会自动收回到范围内
    private func update() {
        guard focused, let number = Double(text.replacingOccurrences(of: ",", with: ".")) else { return }
        let limited = min(max(number, range.lowerBound), range.upperBound)
        value = allowsDecimal ? limited : limited.rounded()
    }
}

#Preview {
    ExerciseEditor(exercise: nil, nextOrder: 0)
        .modelContainer(for: Exercise.self, inMemory: true)
}
