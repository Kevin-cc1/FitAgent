import SwiftUI
import SwiftData

struct ExerciseEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var savedMoves: [SavedMove]

    // 保存到哪里：今天的动作，或周计划。nil = 新建，有值 = 编辑
    private enum Target {
        case today(Exercise?, nextOrder: Int)
        case plan(PlanItem?, weekday: Int, nextOrder: Int)
    }

    private let target: Target
    private let isNew: Bool

    @State private var name: String
    @State private var setCount: Double
    @State private var reps: Double
    @State private var weight: Double
    @State private var part: BodyPart?      // 在选动作页选中的部位
    @State private var picking: Bool        // 新建时先进选动作的列表

    // 编辑时填入原来的数据，新建时用默认值
    init(exercise: Exercise?, nextOrder: Int) {
        target = .today(exercise, nextOrder: nextOrder)
        isNew = exercise == nil
        _picking = State(initialValue: exercise == nil)
        let first = exercise?.sets.first
        _name = State(initialValue: exercise?.name ?? "")
        _setCount = State(initialValue: first == nil ? 3 : Double(exercise?.sets.count ?? 3))
        _reps = State(initialValue: Double(first?.reps ?? 10))
        _weight = State(initialValue: first?.weight ?? 0)
    }

    init(planItem: PlanItem?, weekday: Int, nextOrder: Int) {
        target = .plan(planItem, weekday: weekday, nextOrder: nextOrder)
        isNew = planItem == nil
        _picking = State(initialValue: planItem == nil)
        _name = State(initialValue: planItem?.name ?? "")
        _setCount = State(initialValue: Double(planItem?.setCount ?? 3))
        _reps = State(initialValue: Double(planItem?.reps ?? 10))
        _weight = State(initialValue: planItem?.weight ?? 0)
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        ZStack {
            if picking {
                MovePicker(onClose: { dismiss() }, onPick: pick)
                    .transition(.move(edge: .leading))
            } else {
                form.transition(.move(edge: .trailing))
            }
        }
        .presentationDetents([.large])
        .presentationBackground(Color(.systemBackground))   // 不透明，后面的按钮不会透上来
    }

    private func pick(_ choice: MovePicker.Choice) {
        name = choice.name
        setCount = Double(choice.sets)
        reps = Double(choice.reps)
        weight = choice.weight
        part = choice.part
        withAnimation(.snappy) { picking = false }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 32) {
            closeButton

            TextField("动作名称", text: $name)
                .font(.system(size: 36, weight: .heavy))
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
    }

    // 新建时返回动作列表，编辑时直接关闭
    private var closeButton: some View {
        Button {
            if isNew { withAnimation(.snappy) { picking = true } } else { dismiss() }
        } label: {
            CloseIcon(name: isNew ? "arrow.left" : "xmark")
        }
        .accessibilityLabel(Text(verbatim: isNew ? "返回" : "取消"))
    }

    private var saveButton: some View {
        Button(action: save) {
            Text(isNew ? "添加" : "保存")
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
        let count = Int(setCount)
        let repCount = Int(reps)
        switch target {
        case .today(let exercise?, _):
            let old = exercise.sets
            exercise.name = trimmedName
            exercise.customized = true
            exercise.sets = (0..<count).map { i in
                SetEntry(reps: repCount, weight: weight, done: i < old.count ? old[i].done : false)
            }
        case .today(nil, let nextOrder):
            let sets = (0..<count).map { _ in SetEntry(reps: repCount, weight: weight) }
            context.insert(Exercise(name: trimmedName, order: nextOrder, sets: sets))
        case .plan(let item?, _, _):
            item.name = trimmedName
            item.setCount = count
            item.reps = repCount
            item.weight = weight
        case .plan(nil, let weekday, let nextOrder):
            context.insert(PlanItem(weekday: weekday, name: trimmedName, order: nextOrder,
                                    setCount: count, reps: repCount, weight: weight))
        }
        remember(count: count, reps: repCount)
        dismiss()
    }

    // 记到常用动作里，下次点一下就能选
    private func remember(count: Int, reps: Int) {
        if let move = savedMoves.first(where: { $0.name == trimmedName }) {
            move.setCount = count
            move.reps = reps
            move.weight = weight
            move.lastUsed = .now
        } else {
            context.insert(SavedMove(name: trimmedName, setCount: count, reps: reps, weight: weight,
                                     partName: part?.rawValue))
        }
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
        .modelContainer(for: [Exercise.self, PlanItem.self, SavedMove.self], inMemory: true)
}
