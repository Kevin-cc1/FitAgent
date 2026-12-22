import SwiftUI
import SwiftData

struct TodayView: View {
    @Environment(\.modelContext) private var context
    @Query private var exercises: [Exercise]
    @Query(sort: \PlanItem.order) private var planItems: [PlanItem]

    @State private var showReason = false
    @State private var showAdd = false
    @State private var training = false
    @State private var editing: Exercise?
    @State private var health = HealthManager()

    // 今天要不要同步计划：每天问一次，记住选择
    @AppStorage("sync.day") private var syncDay = 0.0
    @AppStorage("sync.enabled") private var syncEnabled = false
    @AppStorage("sync.skipped") private var skipped = ""    // 今天在今日页删掉的计划动作
    @State private var askSync = false

    private let day: Date

    // 只显示这一天的动作，按顺序排列
    init(day: Date) {
        self.day = day
        let start = day
        _exercises = Query(filter: #Predicate<Exercise> { $0.day == start },
                           sort: \Exercise.order)
    }

    private var doneSets: Int { exercises.reduce(0) { $0 + $1.doneCount } }
    private var totalSets: Int { exercises.reduce(0) { $0 + $1.sets.count } }
    private var allDone: Bool { !exercises.isEmpty && exercises.allSatisfy(\.isDone) }

    var body: some View {
        List {
            header
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 32, leading: 24, bottom: 24, trailing: 24))

            healthSection
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 0, leading: 24, bottom: 28, trailing: 24))

            sectionTitle
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 4, leading: 24, bottom: 8, trailing: 24))

            if exercises.isEmpty {
                statusText("还没有动作\n点下方按钮，添加今天要练的动作")
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 16, leading: 24, bottom: 16, trailing: 24))
            }

            ForEach(exercises) { exercise in
                ExerciseRow(exercise: exercise) { editing = exercise }
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 6, leading: 24, bottom: 6, trailing: 24))
            }
            .onDelete(perform: delete)
        }
        .listStyle(.plain)
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) { bottomButton }
        .task { await health.start() }
        .onAppear(perform: checkPlan)
        .alert("今天是\(weekdayName)，要同步计划吗？", isPresented: $askSync) {
            Button("同步") { chooseSync(true) }
            Button("自己加", role: .cancel) { chooseSync(false) }
        } message: {
            Text("计划里有 \(todayPlan.count) 个动作。同步后，计划有改动，今日也会跟着变。")
        }
        .refreshable { await health.start() }
        .sheet(isPresented: $showReason) {
            HealthSheet(snapshot: health.snapshot)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(Color(.systemBackground))   // 不透明，后面的按钮不会透上来
        }
        .fullScreenCover(isPresented: $training) { WorkoutView(exercises: exercises) }
        .sheet(isPresented: $showAdd) {
            ExerciseEditor(exercise: nil, nextOrder: nextOrder)
        }
        .sheet(item: $editing) { exercise in
            ExerciseEditor(exercise: exercise, nextOrder: 0)
        }
    }

    // MARK: - 顶部：今天的进度
    private var header: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Text(day.formatted(Date.FormatStyle.chinese.month().day().weekday(.wide)))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                Text(headline)
                    .font(.system(size: 42, weight: .heavy))
                    .minimumScaleFactor(0.7)
                    .contentTransition(.numericText())
            }
            Spacer(minLength: 0)
            if totalSets > 0 { progressRing }
        }
    }

    private var headline: String {
        if totalSets == 0 { return "今天\n练点什么？" }
        if allDone { return "今天\n练完了" }
        return doneSets == 0 ? "今天\n练 \(totalSets) 组" : "还剩\n\(totalSets - doneSets) 组"
    }

    private var progressRing: some View {
        ZStack {
            Circle().stroke(Color(.secondarySystemBackground), lineWidth: 12)
            Circle()
                .trim(from: 0, to: Double(doneSets) / Double(max(totalSets, 1)))
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if allDone {
                Image(systemName: "checkmark")
                    .font(.system(size: 34, weight: .heavy))
                    .foregroundStyle(Theme.accent)
                    .transition(.scale.combined(with: .opacity))
            } else {
                VStack(spacing: 0) {
                    Text("\(doneSets)")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .contentTransition(.numericText())
                    Text("/ \(totalSets) 组")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: 112, height: 112)
        .animation(.snappy, value: doneSets)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "已完成 \(doneSets) 组，共 \(totalSets) 组"))
    }

    // MARK: - 身体数据：三个小方块，点开看全部
    @ViewBuilder
    private var healthSection: some View {
        switch health.status {
        case .checking, .loading:
            statusText("正在读取健康数据…")
        case .unavailable:
            statusText("这台设备不支持健康数据")
        case .failed:
            statusText("健康数据读取失败，下拉可以重试")
        case .needsPermission:
            connectCard
        case .ready:
            Button { showReason = true } label: {
                HStack(spacing: 10) {
                    tile("moon.fill", "睡眠", unit: "小时",
                         value: health.snapshot.sleepHours?.formatted(.number.precision(.fractionLength(1))))
                    tile("waveform.path.ecg", "HRV", unit: "ms", value: whole(health.snapshot.hrv))
                    tile("flame.fill", "消耗", unit: "千卡", value: whole(health.snapshot.activeCalories))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityHint("查看全部身体数据")
        }
    }

    private func whole(_ value: Double?) -> String? {
        value.map { "\(Int($0.rounded()))" }
    }

    private func tile(_ icon: String, _ title: String, unit: String, value: String?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.caption.weight(.bold))
                Text(title).font(.caption.weight(.semibold))
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value ?? "–")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                if value != nil {
                    Text(unit)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        }
        .foregroundStyle(Theme.accent)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
    }

    private var connectCard: some View {
        Button { Task { await health.connect() } } label: {
            HStack(spacing: 16) {
                CircleIcon(name: "applewatch", selected: true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("连接健康数据").font(.headline)
                    Text("看到手表记录的睡眠、HRV 和消耗")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(Theme.accent)
            .padding(18)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 24))
        }
        .buttonStyle(.borderless)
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

    // MARK: - 「今日训练」标题行，带计划同步状态
    private var sectionTitle: some View {
        HStack {
            Text("今日训练").font(.title3.weight(.bold))
            Spacer()
            if !todayPlan.isEmpty && syncDecided {
                if syncEnabled {
                    Label("已同步\(weekdayName)计划", systemImage: "arrow.triangle.2.circlepath")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                } else {
                    linkButton("同步\(weekdayName)计划") { chooseSync(true) }
                }
            }
            if !exercises.isEmpty {
                Button { showAdd = true } label: {
                    Image(systemName: "plus")
                        .font(.headline)
                        .foregroundStyle(Theme.accent)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("添加动作")
            }
        }
    }

    // MARK: - 底部按钮：有动作没做完 = 开始训练，否则 = 添加动作
    private var canTrain: Bool { doneSets < totalSets }

    private var bottomTitle: String {
        if !canTrain { return "添加动作" }
        return doneSets == 0 ? "开始训练" : "继续训练"
    }

    private var bottomButton: some View {
        Button {
            if canTrain { training = true } else { showAdd = true }
        } label: {
            Label(bottomTitle, systemImage: canTrain ? "play.fill" : "plus")
                .font(.headline)
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(Theme.accent, in: Capsule())
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }

    // 周计划里今天要练的动作
    private var weekday: Int { Calendar.current.component(.weekday, from: day) }
    private var weekdayName: String { Weekday.name(weekday) }
    private var todayPlan: [PlanItem] { planItems.filter { $0.weekday == weekday } }
    private var nextOrder: Int { (exercises.map(\.order).max() ?? -1) + 1 }
    private var syncDecided: Bool { syncDay == day.timeIntervalSinceReferenceDate }

    // 每次打开今日页：没选过就问，选了同步就更新
    private func checkPlan() {
        if syncDecided {
            if syncEnabled { syncPlan() }
        } else if !todayPlan.isEmpty {
            askSync = true
        }
    }

    private func chooseSync(_ enabled: Bool) {
        syncDay = day.timeIntervalSinceReferenceDate
        syncEnabled = enabled
        skipped = ""
        if enabled { syncPlan() }
    }

    // 计划 → 今日，单向。打过勾或今天单独改过的动作不动
    private func syncPlan() {
        let skippedIDs = Set(skipped.split(separator: ",").map(String.init))
        var order = nextOrder
        var planIDs = Set<UUID>()

        for item in todayPlan {
            let uid = item.uid ?? UUID()
            item.uid = uid
            planIDs.insert(uid)

            if let exercise = exercises.first(where: { $0.planUID == uid }) {
                if exercise.doneCount == 0 && !exercise.customized && !item.matches(exercise) {
                    exercise.name = item.name
                    exercise.sets = item.makeSets()
                }
            } else if let same = exercises.first(where: { $0.planUID == nil && $0.name == item.name }) {
                // 自己已经加过同名动作：认作同一个，保留自己的设置
                same.planUID = uid
                same.customized = true
            } else if !skippedIDs.contains(uid.uuidString) {
                let exercise = Exercise(name: item.name, day: day, order: order, sets: item.makeSets())
                exercise.planUID = uid
                context.insert(exercise)
                order += 1
            }
        }

        // 计划里删掉的动作，今日也删掉
        for exercise in exercises {
            if let uid = exercise.planUID, !planIDs.contains(uid),
               exercise.doneCount == 0, !exercise.customized {
                context.delete(exercise)
            }
        }
    }

    private func delete(at offsets: IndexSet) {
        let removed = offsets.map { exercises[$0] }
        for exercise in removed {
            // 记下来，免得下次同步又加回来
            if let uid = exercise.planUID { skipped += "\(uid.uuidString)," }
            context.delete(exercise)
        }
    }
}

// MARK: - 动作卡片：显示每组进度，点名字编辑，右边圆圈一次全勾
struct ExerciseRow: View {
    var exercise: Exercise
    var onEdit: () -> Void

    private var weightText: String {
        let weight = exercise.sets.first?.weight ?? 0
        if PlanCard.needsWeight(name: exercise.name, weight: weight) { return "填重量" }
        return weight == 0 ? "徒手" : "\(weight.formatted()) kg"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Button(action: onEdit) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(exercise.name)
                            .font(.title3.weight(.bold))
                            .strikethrough(exercise.isDone)
                            .foregroundStyle(exercise.isDone ? Color.secondary : Color.primary)
                            .multilineTextAlignment(.leading)
                        Text("\(exercise.sets.count) 组 × \(exercise.sets.first?.reps ?? 0) 次 · \(weightText)")
                            .font(.subheadline)
                            .foregroundStyle(Color.secondary)
                            .contentTransition(.numericText())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityHint("编辑动作")

                checkButton
            }

            SetProgress(sets: exercise.sets)
        }
        .padding(18)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 24))
        .sensoryFeedback(.impact(weight: .light), trigger: exercise.doneCount)
    }

    private var checkButton: some View {
        Button {
            withAnimation(.snappy) { exercise.toggleAll() }
        } label: {
            Image(systemName: exercise.isDone ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 30, weight: .regular))
                .foregroundStyle(exercise.isDone ? Theme.accent : Color.secondary.opacity(0.5))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(Text(verbatim: exercise.isDone ? "取消全部完成" : "全部完成"))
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
    TodayView(day: Calendar.current.startOfDay(for: .now))
        .modelContainer(for: [Exercise.self, PlanItem.self, SavedMove.self], inMemory: true)
}
