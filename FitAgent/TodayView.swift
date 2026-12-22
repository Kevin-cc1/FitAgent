import SwiftUI
import SwiftData

struct TodayView: View {
    @Environment(\.modelContext) private var context
    @Query private var exercises: [Exercise]

    @State private var showReason = false
    @State private var showAdd = false
    @State private var editing: Exercise?
    @State private var health = HealthManager()

    // 只显示今天的动作，按顺序排列
    init() {
        let start = Calendar.current.startOfDay(for: .now)
        _exercises = Query(filter: #Predicate<Exercise> { $0.day == start },
                           sort: \Exercise.order)
    }

    private var doneCount: Int { exercises.filter(\.isDone).count }
    private var allDone: Bool { !exercises.isEmpty && exercises.allSatisfy(\.isDone) }

    var body: some View {
        List {
            header
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 32, leading: 24, bottom: 24, trailing: 24))

            sectionTitle
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 8, leading: 24, bottom: 4, trailing: 24))

            if exercises.isEmpty {
                Text("还没有动作\n点下方按钮，添加今天要练的动作")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 16, leading: 24, bottom: 16, trailing: 24))
            }

            ForEach(exercises) { exercise in
                ExerciseRow(exercise: exercise) { editing = exercise }
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 14, leading: 24, bottom: 14, trailing: 24))
            }
            .onDelete(perform: delete)
        }
        .listStyle(.plain)
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) { bottomButton }
        .task { await health.start() }
        .refreshable { await health.start() }
        .sheet(isPresented: $showReason) {
            HealthSheet(snapshot: health.snapshot)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showAdd) {
            ExerciseEditor(exercise: nil, nextOrder: exercises.count)
        }
        .sheet(item: $editing) { exercise in
            ExerciseEditor(exercise: exercise, nextOrder: 0)
        }
    }

    // MARK: - 顶部
    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(Date.now.formatted(.dateTime.month().day().weekday(.wide)))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            Text("今天适合\n练上肢")
                .font(.system(size: 44, weight: .heavy))

            healthStatus
        }
    }

    // MARK: - 手表数据状态
    @ViewBuilder
    private var healthStatus: some View {
        switch health.status {
        case .checking, .loading:
            statusText("正在读取健康数据…")
        case .unavailable:
            statusText("这台设备不支持健康数据")
        case .failed:
            statusText("读取失败，下拉可以重试")
        case .needsPermission:
            linkButton("连接健康数据") { Task { await health.connect() } }
        case .ready:
            statusText(healthSummary)
            linkButton("查看身体数据") { showReason = true }
        }
    }

    private var healthSummary: String {
        var parts: [String] = []
        if let sleep = health.snapshot.sleepHours {
            parts.append("睡眠 \(sleep.formatted(.number.precision(.fractionLength(1)))) 小时")
        }
        if let hrv = health.snapshot.hrv {
            parts.append("HRV \(Int(hrv.rounded())) ms")
        }
        if !parts.isEmpty { return parts.joined(separator: " · ") }
        return health.snapshot.isEmpty ? "暂无健康数据" : "暂无睡眠和 HRV 数据"
    }

    private func statusText(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }

    private func linkButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title)
                Image(systemName: "chevron.right").font(.caption.weight(.bold))
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.accent)
        }
        .buttonStyle(.borderless)
    }

    // MARK: - 「今日训练」标题行
    private var sectionTitle: some View {
        HStack {
            Text("今日训练").font(.headline)
            Spacer()
            Text("\(doneCount)/\(exercises.count)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
            Button { showAdd = true } label: {
                Image(systemName: "plus").font(.headline)
            }
            .buttonStyle(.borderless)
            .foregroundStyle(Theme.accent)
            .padding(.leading, 12)
        }
    }

    // MARK: - 底部按钮：没练完 = 添加动作；全部完成 = 生成总结
    private var bottomButton: some View {
        Button {
            if allDone {
                // 第 ④ 部分：AI 生成训练总结
            } else {
                showAdd = true
            }
        } label: {
            Label(allDone ? "生成训练总结" : "添加动作",
                  systemImage: allDone ? "sparkles" : "plus")
                .font(.headline)
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(Theme.accent, in: Capsule())
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets { context.delete(exercises[index]) }
    }
}

// MARK: - 单个动作：点圆圈整体勾，点名字展开逐组勾
struct ExerciseRow: View {
    var exercise: Exercise
    var onEdit: () -> Void
    @State private var expanded = false

    private var progress: CGFloat {
        exercise.sets.isEmpty ? 0 : CGFloat(exercise.doneCount) / CGFloat(exercise.sets.count)
    }

    private var summary: String {
        guard let first = exercise.sets.first else { return "未设置组数" }
        var text = "\(exercise.sets.count) × \(first.reps)"
        if first.weight > 0 { text += " · \(first.weight.formatted()) kg" }
        if exercise.doneCount > 0 && !exercise.isDone {
            text += " · 已完成 \(exercise.doneCount) 组"
        }
        return text
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(exercise.name)
                        .font(.title3.weight(.semibold))
                        .strikethrough(exercise.isDone)
                        .foregroundStyle(exercise.isDone ? .secondary : .primary)
                    Text(summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                checkButton
            }
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.snappy) { expanded.toggle() }
            }

            if expanded {
                ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { index, set in
                    HStack {
                        Text("第 \(index + 1) 组")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(set.weight > 0
                             ? "\(set.reps) 次 · \(set.weight.formatted()) kg"
                             : "\(set.reps) 次")
                        Button {
                            withAnimation(.snappy) { exercise.sets[index].done.toggle() }
                        } label: {
                            Image(systemName: set.done ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(set.done ? Theme.accent : Color.secondary.opacity(0.5))
                        }
                        .buttonStyle(.borderless)
                        .padding(.leading, 12)
                    }
                    .font(.subheadline)
                }

                Button(action: onEdit) {
                    Label("编辑动作", systemImage: "pencil")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.accent)
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: exercise.doneCount)
    }

    // 圆圈：未完成 = 空圈；部分完成 = 进度环；全部完成 = 实心勾
    private var checkButton: some View {
        Button {
            withAnimation(.snappy) { exercise.toggleAll() }
        } label: {
            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.3), lineWidth: 2)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                if exercise.isDone {
                    Image(systemName: "checkmark.circle.fill")
                        .resizable()
                        .foregroundStyle(Theme.accent)
                }
            }
            .frame(width: 28, height: 28)
        }
        .buttonStyle(.borderless)
    }
}

// MARK: - 身体数据面板（来自 HealthKit 的真实数据）
struct HealthSheet: View {
    let snapshot: HealthSnapshot

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("身体数据").font(.title2.bold())

                ReasonRow(icon: "bed.double.fill", title: "昨晚睡眠",
                          note: snapshot.sleepHours.map {
                              "\($0.formatted(.number.precision(.fractionLength(1)))) 小时"
                          } ?? "暂无数据")
                ReasonRow(icon: "waveform.path.ecg", title: "HRV", note: hrvNote)
                ReasonRow(icon: "heart.fill", title: "静息心率",
                          note: whole(snapshot.restingHeartRate, unit: "次/分"))
                ReasonRow(icon: "flame.fill", title: "今日活动消耗",
                          note: whole(snapshot.activeCalories, unit: "千卡"))

                if snapshot.workouts.isEmpty {
                    ReasonRow(icon: "figure.strengthtraining.traditional", title: "今日训练记录", note: "暂无数据")
                }
                ForEach(snapshot.workouts) { workout in
                    ReasonRow(icon: "figure.strengthtraining.traditional", title: "今日训练记录",
                              note: workoutNote(workout))
                }
            }
            .padding(24)
            .padding(.top, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var hrvNote: String {
        guard let hrv = snapshot.hrv else { return "暂无数据" }
        var text = "\(Int(hrv.rounded())) ms"
        if let week = snapshot.hrvWeekAverage {
            text += " · 7 天平均 \(Int(week.rounded())) ms"
        }
        return text
    }

    private func whole(_ value: Double?, unit: String) -> String {
        value.map { "\(Int($0.rounded())) \(unit)" } ?? "暂无数据"
    }

    private func workoutNote(_ workout: WorkoutInfo) -> String {
        var parts = ["\(Int(workout.minutes.rounded())) 分钟"]
        if let calories = workout.calories { parts.append("\(Int(calories.rounded())) 千卡") }
        if let rate = workout.averageHeartRate { parts.append("平均心率 \(Int(rate.rounded()))") }
        return parts.joined(separator: " · ")
    }
}

struct ReasonRow: View {
    let icon: String
    let title: String
    let note: String

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon).font(.title3).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(note).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}

#Preview {
    TodayView()
        .modelContainer(for: Exercise.self, inMemory: true)
}
