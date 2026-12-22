import SwiftUI

// 个人资料保存在手机本地，之后 AI 给建议时会参考
enum ProfileKey {
    static let name = "profileName"
    static let goal = "profileGoal"
    static let days = "profileDaysPerWeek"
    static let equipment = "profileEquipment"
    static let notes = "profileNotes"
}

// MARK: - 「我」页：头像 + 信息列表，点一行进去改
struct ProfileView: View {
    @AppStorage(ProfileKey.name) private var name = ""
    @AppStorage(ProfileKey.goal) private var goal = ""
    @AppStorage(ProfileKey.days) private var daysPerWeek = 0      // 0 = 还没设置
    @AppStorage(ProfileKey.equipment) private var equipment = ""
    @AppStorage(ProfileKey.notes) private var notes = ""

    @State private var flow: ProfileFlow?

    // 还没填的必要信息（注意事项可以不填）
    private var missing: [ProfileQuestion] {
        ProfileQuestion.allCases.filter { $0 != .notes && value(of: $0) == nil }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 40) {
                header
                if !missing.isEmpty { setupCard }

                VStack(alignment: .leading, spacing: 8) {
                    Text("训练偏好")
                        .font(.headline)
                        .padding(.bottom, 8)
                    ForEach([ProfileQuestion.goal, .days, .equipment, .notes]) { question in
                        row(question)
                    }
                }

                Label("这些信息保存在这台手机上", systemImage: "lock.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 32)
        }
        .scrollIndicators(.hidden)
        .fullScreenCover(item: $flow) { ProfileFlowView(questions: $0.questions) }
    }

    private var header: some View {
        Button { flow = ProfileFlow(questions: [.name]) } label: {
            VStack(alignment: .leading, spacing: 20) {
                Group {
                    if let initial = name.first {
                        Text(String(initial)).font(.system(size: 34, weight: .heavy))
                    } else {
                        Image(systemName: "person.fill").font(.system(size: 30))
                    }
                }
                .foregroundStyle(Theme.onAccent)
                .frame(width: 80, height: 80)
                .background(Theme.accent, in: Circle())

                Text(name.isEmpty ? "你好" : name)
                    .font(.system(size: 44, weight: .heavy))
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("修改称呼")
    }

    // 没填完时出现，填完自动消失
    private var setupCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text("让建议更懂你").font(.title2.weight(.bold))
                Text("还有 \(missing.count) 个小问题")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Button {
                flow = ProfileFlow(questions: missing + (notes.isEmpty ? [.notes] : []))
            } label: {
                Text("开始设置")
                    .font(.headline)
                    .foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 14)
                    .background(Theme.accent, in: Capsule())
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 28))
    }

    private func row(_ question: ProfileQuestion) -> some View {
        Button { flow = ProfileFlow(questions: [question]) } label: {
            HStack(spacing: 16) {
                CircleIcon(name: question.icon)
                VStack(alignment: .leading, spacing: 3) {
                    Text(question.title).font(.body.weight(.semibold))
                    Text(value(of: question) ?? "未设置")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func value(of question: ProfileQuestion) -> String? {
        switch question {
        case .name: name.isEmpty ? nil : name
        case .goal: goal.isEmpty ? nil : goal
        case .days: daysPerWeek == 0 ? nil : "每周 \(daysPerWeek) 天"
        case .equipment: equipment.isEmpty ? nil : equipment
        case .notes: notes.isEmpty ? nil : notes
        }
    }
}

// 圆形图标，选中时黑白反转
struct CircleIcon: View {
    let name: String
    var selected = false

    var body: some View {
        Image(systemName: name)
            .font(.system(size: 19, weight: .semibold))
            .foregroundStyle(selected ? Theme.onAccent : Theme.accent)
            .frame(width: 48, height: 48)
            .background(selected ? Theme.accent : Color(.secondarySystemBackground), in: Circle())
    }
}

// MARK: - 问题内容
struct ProfileOption: Identifiable {
    let icon: String
    let title: String
    var id: String { title }
}

enum ProfileQuestion: Int, CaseIterable, Identifiable {
    case name, goal, days, equipment, notes
    var id: Int { rawValue }

    var icon: String {
        switch self {
        case .name: "person.fill"
        case .goal: "target"
        case .days: "calendar"
        case .equipment: "dumbbell.fill"
        case .notes: "bandage.fill"
        }
    }

    var title: String {
        switch self {
        case .name: "称呼"
        case .goal: "目标"
        case .days: "每周训练"
        case .equipment: "可用器材"
        case .notes: "需要注意的"
        }
    }

    var question: String {
        switch self {
        case .name: "怎么称呼你？"
        case .goal: "你想练成\n什么样？"
        case .days: "每周想练\n几天？"
        case .equipment: "你能用到\n哪些器材？"
        case .notes: "有什么需要\n避开的吗？"
        }
    }

    var hint: String {
        switch self {
        case .name: "会显示在你的主页上"
        case .goal, .equipment: "可以选多个"
        case .days: "选一个能长期坚持的频率"
        case .notes: "没有的话可以不选"
        }
    }

    var customPrompt: String {
        switch self {
        case .name: "你的名字"
        case .notes: "其他，例如不想练的动作"
        default: "其他，自己写"
        }
    }

    var options: [ProfileOption] {
        switch self {
        case .name, .days:
            []
        case .goal:
            [ProfileOption(icon: "figure.strengthtraining.traditional", title: "增肌"),
             ProfileOption(icon: "flame.fill", title: "减脂"),
             ProfileOption(icon: "figure.core.training", title: "练出腹肌"),
             ProfileOption(icon: "bolt.fill", title: "提升力量"),
             ProfileOption(icon: "heart.fill", title: "保持健康")]
        case .equipment:
            [ProfileOption(icon: "building.2.fill", title: "健身房全套"),
             ProfileOption(icon: "dumbbell.fill", title: "哑铃"),
             ProfileOption(icon: "figure.pilates", title: "弹力带"),
             ProfileOption(icon: "figure.walk", title: "只有徒手")]
        case .notes:
            [ProfileOption(icon: "figure.arms.open", title: "肩膀"),
             ProfileOption(icon: "figure.cooldown", title: "腰背"),
             ProfileOption(icon: "figure.run", title: "膝盖"),
             ProfileOption(icon: "hand.raised.fill", title: "手腕")]
        }
    }
}

// MARK: - 一屏一个问题
struct ProfileFlow: Identifiable {
    let id = UUID()
    let questions: [ProfileQuestion]
}

struct ProfileFlowView: View {
    @Environment(\.dismiss) private var dismiss
    let questions: [ProfileQuestion]
    @State private var index = 0
    @State private var forward = true

    private var isLast: Bool { index == questions.count - 1 }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                Button {
                    if index == 0 { dismiss() } else { move(-1) }
                } label: {
                    Image(systemName: index == 0 ? "xmark" : "arrow.left")
                        .font(.headline)
                        .foregroundStyle(Theme.accent)
                        .frame(width: 44, height: 44)
                        .background(Color(.secondarySystemBackground), in: Circle())
                }
                .accessibilityLabel(index == 0 ? "关闭" : "上一题")

                if questions.count > 1 {
                    ProgressView(value: Double(index + 1), total: Double(questions.count))
                        .tint(Theme.accent)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)

            ProfileQuestionPage(question: questions[index], isLast: isLast) {
                if isLast { dismiss() } else { move(1) }
            }
            .id(index)
            .transition(.push(from: forward ? .trailing : .leading))
        }
        .background(Color(.systemBackground))
    }

    private func move(_ step: Int) {
        forward = step > 0
        withAnimation(.snappy) { index += step }
    }
}

struct ProfileQuestionPage: View {
    let question: ProfileQuestion
    let isLast: Bool
    let onNext: () -> Void

    @State private var selected: Set<String>
    @State private var custom: String
    @State private var days: Int
    @FocusState private var typing: Bool

    // 读出已保存的内容：能对上选项的算选中，其余放进输入框
    init(question: ProfileQuestion, isLast: Bool, onNext: @escaping () -> Void) {
        self.question = question
        self.isLast = isLast
        self.onNext = onNext

        let saved = Self.key(for: question).flatMap { UserDefaults.standard.string(forKey: $0) } ?? ""
        let titles = Set(question.options.map(\.title))
        if titles.isEmpty {
            _selected = State(initialValue: [])
            _custom = State(initialValue: saved)
        } else {
            let parts = saved.components(separatedBy: "、").filter { !$0.isEmpty }
            _selected = State(initialValue: Set(parts).intersection(titles))
            _custom = State(initialValue: parts.filter { !titles.contains($0) }.joined(separator: "、"))
        }
        _days = State(initialValue: UserDefaults.standard.integer(forKey: ProfileKey.days))
    }

    private var isEmpty: Bool {
        question == .days ? days == 0 : answer.isEmpty
    }

    private var answer: String {
        var parts = question.options.map(\.title).filter { selected.contains($0) }
        let typed = custom.trimmingCharacters(in: .whitespacesAndNewlines)
        if !typed.isEmpty { parts.append(typed) }
        return parts.joined(separator: "、")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(question.question)
                        .font(.system(size: 40, weight: .heavy))
                    Text(question.hint)
                        .foregroundStyle(.secondary)
                }

                if question == .days {
                    CirclePicker(options: Array(1...7), selection: $days) { "\($0)" }
                } else {
                    VStack(spacing: 4) {
                        ForEach(question.options) { optionRow($0) }
                    }
                    TextField(question.title, text: $custom, prompt: Text(question.customPrompt))
                        .font(question == .name ? .title2.weight(.semibold) : .body)
                        .focused($typing)
                        .submitLabel(.done)
                        .padding(20)
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
                        .overlay {
                            RoundedRectangle(cornerRadius: 20)
                                .stroke(Theme.accent, lineWidth: typing ? 2 : 0)
                        }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { nextButton }
        .onAppear { typing = question == .name }
    }

    private func optionRow(_ option: ProfileOption) -> some View {
        let isOn = selected.contains(option.title)
        return Button {
            withAnimation(.snappy) {
                if isOn { selected.remove(option.title) } else { selected.insert(option.title) }
            }
        } label: {
            HStack(spacing: 16) {
                CircleIcon(name: option.icon, selected: isOn)
                Text(option.title).font(.title3.weight(.semibold))
                Spacer()
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isOn ? Theme.accent : Color.secondary.opacity(0.4))
                    .contentTransition(.symbolEffect(.replace))
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isOn)
    }

    private var nextButton: some View {
        Button {
            save()
            onNext()
        } label: {
            Text(isLast ? "保存" : (isEmpty ? "跳过" : "继续"))
                .font(.headline)
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(Theme.accent, in: Capsule())
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }

    private func save() {
        if question == .days {
            UserDefaults.standard.set(days, forKey: ProfileKey.days)
        } else if let key = Self.key(for: question) {
            UserDefaults.standard.set(answer, forKey: key)
        }
    }

    private static func key(for question: ProfileQuestion) -> String? {
        switch question {
        case .name: ProfileKey.name
        case .goal: ProfileKey.goal
        case .equipment: ProfileKey.equipment
        case .notes: ProfileKey.notes
        case .days: nil
        }
    }
}

#Preview {
    ProfileView()
}
