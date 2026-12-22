import SwiftUI
import SwiftData
import UIKit

// 训练模式：做一组 → 点完成 → 休息计时 → 点开始 → 下一组
struct WorkoutView: View {
    @Environment(\.dismiss) private var dismiss
    let exercises: [Exercise]

    private struct DoneSet {
        let exerciseID: PersistentIdentifier
        let setID: UUID
    }

    @State private var chosenID: PersistentIdentifier?      // 用户主动换到的动作
    @State private var history: [DoneSet] = []              // 用来撤销
    @State private var startedAt = Date.now
    @State private var finishedAt: Date?
    @State private var restingSince: Date?

    init(exercises: [Exercise]) {
        self.exercises = exercises
    }

    private var totalSets: Int { exercises.reduce(0) { $0 + $1.sets.count } }
    private var doneSets: Int { exercises.reduce(0) { $0 + $1.doneCount } }
    private var unfinished: [Exercise] { exercises.filter { !$0.isDone && !$0.sets.isEmpty } }

    // 正在做的动作：优先用户选的，否则是第一个没做完的
    private var current: Exercise? {
        unfinished.first { $0.persistentModelID == chosenID } ?? unfinished.first
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            if let exercise = current, let index = exercise.sets.firstIndex(where: { !$0.done }) {
                if let restingSince {
                    restPage(exercise, index: index, since: restingSince)
                        .transition(.push(from: .trailing))
                } else {
                    page(exercise, index: index)
                        .id(exercise.sets[index].id)
                        .transition(.push(from: .trailing))
                }
            } else {
                finishedPage
                    .transition(.opacity)
            }
        }
        .background(Color(.systemBackground))
        .sensoryFeedback(.success, trigger: doneSets)
        // 训练时不自动锁屏
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    // MARK: 顶部：关闭 + 总进度
    private var topBar: some View {
        HStack(spacing: 16) {
            Button { dismiss() } label: { CloseIcon(name: "xmark") }
            .accessibilityLabel("退出训练")

            ProgressView(value: Double(doneSets), total: Double(max(totalSets, 1)))
                .tint(Theme.accent)

            Text("\(doneSets)/\(totalSets)")
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
    }

    // MARK: 当前这一组
    private func page(_ exercise: Exercise, index: Int) -> some View {
        let set = exercise.sets[index]
        return VStack(alignment: .leading, spacing: 0) {
            Text(exercise.name)
                .font(.system(size: 44, weight: .heavy))
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            Text("第 \(index + 1) 组，共 \(exercise.sets.count) 组")
                .font(.title3.weight(.medium))
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
                .padding(.top, 8)
            SetProgress(sets: exercise.sets)
                .padding(.top, 20)

            Spacer(minLength: 16)

            HStack(spacing: 12) {
                bigTile("次数", value: "\(set.reps)")
                bigTile("重量", value: weightText(exercise, set))
            }

            Spacer(minLength: 16)

            actions(exercise)
                .padding(.bottom, 24)
            Button { complete(exercise, setID: set.id) } label: {
                bigButtonLabel("完成这一组", foreground: Theme.onAccent, background: Theme.accent)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func weightText(_ exercise: Exercise, _ set: SetEntry) -> String {
        if PlanCard.needsWeight(name: exercise.name, weight: set.weight) { return "重量未填" }
        return set.weight == 0 ? "徒手" : "\(set.weight.formatted()) kg"
    }

    private func bigTile(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.4)
        }
        .padding(22)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 28))
    }

    // MARK: 休息中
    private func restPage(_ exercise: Exercise, index: Int, since: Date) -> some View {
        let set = exercise.sets[index]
        return VStack(spacing: 0) {
            Text("休息一下")
                .font(.system(size: 36, weight: .heavy))
                .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 16)
            RestRing(since: since)
            Spacer(minLength: 16)

            actions(exercise)
                .padding(.bottom, 24)

            HStack(spacing: 16) {
                CircleIcon(name: "dumbbell.fill", selected: true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(exercise.name)
                        .font(.headline)
                        .lineLimit(1)
                    Text("第 \(index + 1) 组 · \(set.reps) 次 · \(weightText(exercise, set))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 24))
            .padding(.bottom, 16)

            Button {
                withAnimation(.snappy) { restingSince = nil }
            } label: {
                bigButtonLabel("开始下一组", foreground: Theme.onAccent, background: Theme.accent)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func bigButtonLabel(_ title: String, foreground: Color, background: Color) -> some View {
        Text(title)
            .font(.title3.weight(.bold))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .background(background, in: Capsule())
    }

    // 圆形图标 + 文字的次要操作
    private func actions(_ exercise: Exercise) -> some View {
        HStack(spacing: 32) {
            if !history.isEmpty {
                action("撤销", icon: "arrow.uturn.backward", run: undo)
            }
            if unfinished.count > 1 {
                action("先做别的", icon: "arrow.left.arrow.right") { skip(exercise) }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 76)
    }

    private func action(_ title: String, icon: String, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            VStack(spacing: 8) {
                CircleIcon(name: icon)
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.accent)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: 全部完成
    private var finishedPage: some View {
        VStack(alignment: .leading, spacing: 32) {
            Spacer()
            Image(systemName: "checkmark")
                .font(.system(size: 44, weight: .heavy))
                .foregroundStyle(Theme.onAccent)
                .frame(width: 104, height: 104)
                .background(Theme.accent, in: Circle())
            Text("今天\n练完了")
                .font(.system(size: 52, weight: .heavy))
            HStack(spacing: 10) {
                stat("\(doneSets)", "组")
                stat(volume.formatted(.number.precision(.fractionLength(0))), "kg 总重量")
                stat("\(minutes)", "分钟")
            }
            Spacer()
            Button { dismiss() } label: {
                bigButtonLabel("完成", foreground: Theme.onAccent, background: Theme.accent)
            }
            HStack {
                Button("撤销上一组", systemImage: "arrow.uturn.backward", action: undo)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .opacity(history.isEmpty ? 0 : 1)
                    .disabled(history.isEmpty)
                Spacer()
            }
            .frame(height: 44)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.system(size: 28, weight: .bold, design: .rounded))
            Text(label).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
    }

    private var volume: Double {
        exercises.flatMap(\.sets).filter(\.done).reduce(0.0) { $0 + Double($1.reps) * $1.weight }
    }

    private var minutes: Int {
        max(1, Int(((finishedAt ?? .now).timeIntervalSince(startedAt) / 60).rounded()))
    }

    // MARK: 操作
    private func complete(_ exercise: Exercise, setID: UUID) {
        guard let index = exercise.sets.firstIndex(where: { $0.id == setID }), !exercise.sets[index].done else { return }
        withAnimation(.snappy) {
            exercise.sets[index].done = true
            history.append(DoneSet(exerciseID: exercise.persistentModelID, setID: setID))
            // 跳过别的动作来做这个时，做完再回到前面没做完的
            chosenID = exercise.isDone ? nil : exercise.persistentModelID
            if unfinished.isEmpty {
                restingSince = nil
                finishedAt = .now
            } else {
                restingSince = .now
            }
        }
    }

    private func undo() {
        guard let last = history.popLast(),
              let exercise = exercises.first(where: { $0.persistentModelID == last.exerciseID }),
              let index = exercise.sets.firstIndex(where: { $0.id == last.setID }) else { return }
        withAnimation(.snappy) {
            exercise.sets[index].done = false
            chosenID = exercise.persistentModelID
            restingSince = nil
            finishedAt = nil
        }
    }

    // 换到下一个没做完的动作，到最后一个就从头开始
    private func skip(_ exercise: Exercise) {
        let list = unfinished
        guard let index = list.firstIndex(where: { $0.persistentModelID == exercise.persistentModelID }) else { return }
        withAnimation(.snappy) {
            chosenID = list[(index + 1) % list.count].persistentModelID
        }
    }
}

// 休息计时环：每分钟转一圈
struct RestRing: View {
    let since: Date

    var body: some View {
        TimelineView(.periodic(from: since, by: 1)) { timeline in
            let seconds = max(0, Int(timeline.date.timeIntervalSince(since).rounded()))
            ZStack {
                Circle().stroke(Color(.secondarySystemBackground), lineWidth: 14)
                Circle()
                    .trim(from: 0, to: Double(seconds % 60) / 60)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: seconds % 60 == 0 ? 0 : 1), value: seconds)
                VStack(spacing: 4) {
                    Text(String(format: "%d:%02d", seconds / 60, seconds % 60))
                        .font(.system(size: 64, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("已休息")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 250, height: 250)
        }
    }
}

// 一组一格的进度条
struct SetProgress: View {
    let sets: [SetEntry]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(sets) { set in
                Capsule()
                    .fill(set.done ? Theme.accent : Color.secondary.opacity(0.2))
                    .frame(height: 8)
            }
        }
        .accessibilityHidden(true)
    }
}
