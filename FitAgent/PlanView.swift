import SwiftUI
import SwiftData

// 周计划：每周重复，到了当天，今日页会问要不要同步
struct PlanView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \PlanItem.order) private var allItems: [PlanItem]
    @AppStorage(ProfileKey.days) private var weeklyGoal = 0

    @State private var weekday = Weekday.today
    @State private var showAdd = false
    @State private var editing: PlanItem?

    private var items: [PlanItem] { items(on: weekday) }
    private var totalSets: Int { items.reduce(0) { $0 + $1.setCount } }
    private var nextOrder: Int { (items.map(\.order).max() ?? -1) + 1 }

    private func items(on day: Int) -> [PlanItem] { allItems.filter { $0.weekday == day } }

    var body: some View {
        List {
            header
                .planRow(top: 32, bottom: 28)
            WeekLoadPicker(sets: setsPerDay, selection: $weekday)
                .planRow(top: 0, bottom: 28)

            if items.isEmpty {
                restDay.planRow(top: 0, bottom: 24)
            } else {
                listTitle.planRow(top: 4, bottom: 8)
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    Button { editing = item } label: { PlanCard(number: index + 1, item: item) }
                        .buttonStyle(.plain)
                        .planRow(top: 6, bottom: 6)
                }
                .onDelete(perform: delete)
                .onMove(perform: move)
            }
        }
        .listStyle(.plain)
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) { addButton }
        .sheet(isPresented: $showAdd) {
            ExerciseEditor(planItem: nil, weekday: weekday, nextOrder: nextOrder)
        }
        .sheet(item: $editing) { item in
            ExerciseEditor(planItem: item, weekday: item.weekday, nextOrder: item.order)
        }
    }

    // MARK: 顶部
    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(weekCaption)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            Text(headline)
                .font(.system(size: 44, weight: .heavy))
                .contentTransition(.numericText())
        }
    }

    private var weekCaption: String {
        let planned = setsPerDay.values.filter { $0 > 0 }.count
        guard weeklyGoal > 0 else { return "每周安排了 \(planned) 天" }
        return "每周安排了 \(planned) 天 · 目标 \(weeklyGoal) 天"
    }

    private var headline: String {
        let day = weekday == Weekday.today ? "今天" : Weekday.name(weekday)
        return items.isEmpty ? "\(day)\n休息" : "\(day)\n练 \(totalSets) 组"
    }

    private var setsPerDay: [Int: Int] {
        allItems.reduce(into: [:]) { $0[$1.weekday, default: 0] += $1.setCount }
    }

    // MARK: 动作列表标题 + 复制到其他天
    private var listTitle: some View {
        HStack {
            // 按每组连同休息约 3 分钟估算
            Text("\(items.count) 个动作 · 约 \(totalSets * 3) 分钟")
                .font(.headline)
            Spacer()
            Menu {
                Section("复制到") {
                    ForEach(Weekday.order.filter { $0 != weekday }, id: \.self) { day in
                        Button(Weekday.name(day)) { copy(to: day) }
                    }
                }
            } label: {
                Image(systemName: "square.on.square")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("复制到其他天")
        }
    }

    // MARK: 休息日：可以从模板开始
    private var restDay: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("想在这天训练？").font(.headline)
                Text("选一个模板开始，加进来以后都能改")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(PlanTemplate.all) { template in
                    Button { apply(template) } label: {
                        VStack(alignment: .leading, spacing: 20) {
                            Image(systemName: template.icon)
                                .font(.title2.weight(.semibold))
                            VStack(alignment: .leading, spacing: 3) {
                                Text(template.title).font(.title3.weight(.bold))
                                Text(template.detail)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .foregroundStyle(Theme.accent)
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 24))
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
    }

    private var addButton: some View {
        Button { showAdd = true } label: {
            Label("添加动作", systemImage: "plus")
                .font(.headline)
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(Theme.accent, in: Capsule())
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }

    // MARK: 操作
    private func apply(_ template: PlanTemplate) {
        withAnimation(.snappy) {
            for (index, move) in template.moves.enumerated() {
                context.insert(PlanItem(weekday: weekday, name: move.name, order: index,
                                        setCount: move.sets, reps: move.reps, weight: 0))
            }
        }
    }

    // 接在那一天已有动作的后面，不会覆盖
    private func copy(to day: Int) {
        let start = (items(on: day).map(\.order).max() ?? -1) + 1
        for (index, item) in items.enumerated() {
            context.insert(PlanItem(weekday: day, name: item.name, order: start + index,
                                    setCount: item.setCount, reps: item.reps, weight: item.weight))
        }
        withAnimation(.snappy) { weekday = day }
    }

    private func move(from source: IndexSet, to destination: Int) {
        var sorted = items
        sorted.move(fromOffsets: source, toOffset: destination)
        for (index, item) in sorted.enumerated() { item.order = index }
    }

    private func delete(at offsets: IndexSet) {
        let removed = offsets.map { items[$0] }
        for item in removed { context.delete(item) }
    }
}

private extension View {
    func planRow(top: CGFloat, bottom: CGFloat) -> some View {
        listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: top, leading: 24, bottom: bottom, trailing: 24))
    }
}

// MARK: - 一周训练量：每天一根柱子，越高练得越多，点一下切换
struct WeekLoadPicker: View {
    let sets: [Int: Int]
    @Binding var selection: Int

    private let height: CGFloat = 96
    private var maxSets: Int { max(sets.values.max() ?? 0, 1) }

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Weekday.order, id: \.self) { day in
                Button {
                    withAnimation(.snappy) { selection = day }
                } label: {
                    column(day)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text(verbatim: "\(Weekday.name(day))，\(sets[day] ?? 0) 组"))
                .accessibilityAddTraits(day == selection ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func column(_ day: Int) -> some View {
        let count = sets[day] ?? 0
        let selected = day == selection
        // 有安排的至少留出能放下数字的高度
        let fill = count == 0 ? 0 : 32 + (height - 32) * CGFloat(count) / CGFloat(maxSets)
        return VStack(spacing: 10) {
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(.secondarySystemBackground))
                RoundedRectangle(cornerRadius: 14)
                    .fill(Theme.accent.opacity(selected ? 1 : 0.18))
                    .frame(height: fill)
                if count > 0 {
                    Text("\(count)")
                        .font(.system(.footnote, design: .rounded, weight: .bold))
                        .foregroundStyle(selected ? Theme.onAccent : Theme.accent)
                        .padding(.bottom, 8)
                }
            }
            .frame(height: height)
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.accent, lineWidth: 2)
                }
            }
            Text(Weekday.shortName(day))
                .font(.subheadline.weight(selected ? .bold : .medium))
                .foregroundStyle(selected ? Color.primary : Color.secondary)
            Circle()
                .fill(day == Weekday.today ? Theme.accent : Color.clear)
                .frame(width: 5, height: 5)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}

// MARK: - 动作卡片
struct PlanCard: View {
    let number: Int
    let item: PlanItem

    // 名字里带器械、重量却是 0：提醒填重量，不要显示成徒手
    static func needsWeight(name: String, weight: Double) -> Bool {
        weight == 0 && MoveLibrary.usesEquipment(name)
    }

    private var needsWeight: Bool { Self.needsWeight(name: item.name, weight: item.weight) }

    private var weightText: String {
        if needsWeight { return "填重量" }
        return item.weight == 0 ? "徒手" : "\(item.weight.formatted()) kg"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                Text("\(number)")
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 36, height: 36)
                    .background(Theme.accent, in: Circle())
                Text(item.name)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.accent)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                pill("\(item.setCount) 组")
                pill("\(item.reps) 次")
                pill(weightText, outlined: needsWeight)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 24))
        .contentShape(Rectangle())
    }

    private func pill(_ text: String, outlined: Bool = false) -> some View {
        Text(text)
            .font(.system(.subheadline, design: .rounded, weight: .semibold))
            .foregroundStyle(Theme.accent)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(outlined ? Color.clear : Color(.systemBackground), in: Capsule())
            .overlay {
                if outlined { Capsule().strokeBorder(Theme.accent, lineWidth: 1.5) }
            }
    }
}

// MARK: - 模板：只给动作和组数次数，重量由自己填
struct PlanTemplate: Identifiable {
    struct Move {
        let name: String
        let sets: Int
        let reps: Int
    }

    let title: String
    let detail: String
    let icon: String
    let moves: [Move]
    var id: String { title }

    static let all = [
        PlanTemplate(title: "推", detail: "胸 · 肩 · 三头", icon: "figure.strengthtraining.traditional", moves: [
            Move(name: "哑铃卧推", sets: 4, reps: 10),
            Move(name: "哑铃推举", sets: 3, reps: 10),
            Move(name: "哑铃侧平举", sets: 3, reps: 12),
            Move(name: "俯卧撑", sets: 3, reps: 12)
        ]),
        PlanTemplate(title: "拉", detail: "背 · 二头", icon: "figure.rower", moves: [
            Move(name: "引体向上", sets: 3, reps: 6),
            Move(name: "哑铃划船", sets: 4, reps: 10),
            Move(name: "哑铃俯身飞鸟", sets: 3, reps: 12),
            Move(name: "哑铃弯举", sets: 3, reps: 12)
        ]),
        PlanTemplate(title: "腿", detail: "大腿 · 臀 · 小腿", icon: "figure.run", moves: [
            Move(name: "哑铃深蹲", sets: 4, reps: 10),
            Move(name: "哑铃罗马尼亚硬拉", sets: 3, reps: 10),
            Move(name: "弓步蹲", sets: 3, reps: 10),
            Move(name: "提踵", sets: 3, reps: 15)
        ]),
        PlanTemplate(title: "核心", detail: "腹部 · 下背", icon: "figure.core.training", moves: [
            Move(name: "卷腹", sets: 3, reps: 15),
            Move(name: "仰卧抬腿", sets: 3, reps: 12),
            Move(name: "俄罗斯转体", sets: 3, reps: 20),
            Move(name: "鸟狗式", sets: 3, reps: 10)
        ])
    ]
}

// 星期：数字跟系统日历一致，1 = 周日，2 = 周一 … 7 = 周六
enum Weekday {
    static let order = [2, 3, 4, 5, 6, 7, 1]
    static var today: Int { Calendar.current.component(.weekday, from: .now) }
    static func shortName(_ day: Int) -> String { ["日", "一", "二", "三", "四", "五", "六"][day - 1] }
    static func name(_ day: Int) -> String { "周" + shortName(day) }
}

// 一排圆形选项，选中的变成黑底白字
struct CirclePicker: View {
    let options: [Int]
    @Binding var selection: Int
    let label: (Int) -> String

    var body: some View {
        HStack(spacing: 6) {
            ForEach(options, id: \.self) { option in
                let selected = option == selection
                Button {
                    withAnimation(.snappy) { selection = option }
                } label: {
                    Text(label(option))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(selected ? Theme.onAccent : Theme.accent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(selected ? Theme.accent : Color(.secondarySystemBackground), in: Circle())
                }
                .buttonStyle(.borderless)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

#Preview {
    PlanView()
        .modelContainer(for: [Exercise.self, PlanItem.self, SavedMove.self], inMemory: true)
}
