import SwiftUI

struct TodayView: View {
    @State private var exercises: [Exercise] = [
        Exercise(name: "俯卧撑", detail: "4 × 12"),
        Exercise(name: "哑铃推举", detail: "3 × 10 · 12 kg"),
        Exercise(name: "哑铃划船", detail: "3 × 12 · 12 kg"),
        Exercise(name: "卷腹", detail: "3 × 20")
    ]
    @State private var showReason = false

    private var doneCount: Int { exercises.filter(\.done).count }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 40) {
                header
                exerciseList
            }
            .padding(.horizontal, 24)
            .padding(.top, 32)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) { startButton }
        .sheet(isPresented: $showReason) {
            ReasonSheet()
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - 顶部：大标题 + 恢复状态
    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(Date.now.formatted(.dateTime.month().day().weekday(.wide)))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            Text("今天适合\n练上肢")
                .font(.system(size: 44, weight: .heavy))

            HStack(spacing: 8) {
                Circle().fill(.green).frame(width: 8, height: 8)
                Text("恢复 78 · 睡得不错")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Button {
                showReason = true
            } label: {
                HStack(spacing: 4) {
                    Text("为什么？")
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accent)
            }
        }
    }

    // MARK: - 训练清单
    private var exerciseList: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack {
                Text("今日训练").font(.headline)
                Spacer()
                Text("\(doneCount)/\(exercises.count)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
            ForEach($exercises) { $exercise in
                ExerciseRow(exercise: $exercise)
            }
        }
    }

    // MARK: - 底部胶囊按钮
    private var startButton: some View {
        Button {
            // 下一部分：进入训练模式
        } label: {
            Text("开始训练")
                .font(.headline)
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(Theme.accent, in: Capsule())
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }
}

// MARK: - 单个动作（点击打勾）
struct ExerciseRow: View {
    @Binding var exercise: Exercise

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(exercise.name)
                    .font(.title3.weight(.semibold))
                    .strikethrough(exercise.done)
                    .foregroundStyle(exercise.done ? .secondary : .primary)
                Text(exercise.detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: exercise.done ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(exercise.done ? Theme.accent : Color.secondary.opacity(0.5))
                .contentTransition(.symbolEffect(.replace))
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.snappy) { exercise.done.toggle() }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: exercise.done)
    }
}

// MARK: - 「为什么？」底部面板
struct ReasonSheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("为什么这样安排")
                .font(.title2.bold())
            ReasonRow(icon: "bed.double.fill", title: "睡眠 7.2 小时", note: "比你的 7 天平均多 0.4 小时")
            ReasonRow(icon: "waveform.path.ecg", title: "HRV 52 ms", note: "处于正常范围，恢复良好")
            ReasonRow(icon: "figure.strengthtraining.traditional", title: "昨天练了腿", note: "今天换上肢，让下肢休息")
            Spacer()
        }
        .padding(24)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ReasonRow: View {
    let icon: String
    let title: String
    let note: String

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.title3)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(note).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}

#Preview {
    TodayView()
}
