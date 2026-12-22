import SwiftUI
import SwiftData
import Charts

// MARK: - 数据
struct DayValue: Identifiable {
    let day: Date
    let value: Double?      // nil = 当天没有数据
    var id: Date { day }
}

// 某一天的训练量
struct TrainingLog {
    var sets = 0
    var volume = 0.0        // 次数 × 重量，kg
}

enum TrendMetric: String, CaseIterable, Identifiable {
    case sets, volume, calories, minutes, sleep, hrv
    var id: String { rawValue }

    var title: String {
        switch self {
        case .sets: "完成组数"
        case .volume: "总重量"
        case .calories: "日均消耗"
        case .minutes: "训练时长"
        case .sleep: "平均睡眠"
        case .hrv: "平均 HRV"
        }
    }

    var unit: String {
        switch self {
        case .sets: "组"
        case .volume: "kg"
        case .calories: "千卡"
        case .minutes: "分钟"
        case .sleep: "小时"
        case .hrv: "ms"
        }
    }

    var icon: String {
        switch self {
        case .sets: "checkmark"
        case .volume: "dumbbell.fill"
        case .calories: "flame.fill"
        case .minutes: "timer"
        case .sleep: "moon.fill"
        case .hrv: "waveform.path.ecg"
        }
    }

    // 来自打勾记录；其余来自手表
    var isTraining: Bool { self == .sets || self == .volume }

    func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(self == .sleep ? 1 : 0)))
    }

    // 训练看总和，身体指标看每天平均
    func summarize(_ data: [DayValue]) -> Double? {
        // 今天还没过完，算日均消耗时不计入，免得拉低平均
        let counted = self == .calories ? data.filter { $0.day < TrendDates.today } : data
        let values = counted.compactMap(\.value)
        guard !values.isEmpty else { return nil }
        let total = values.reduce(0, +)
        return isTraining || self == .minutes ? total : total / Double(values.count)
    }
}

// MARK: - 趋势页
struct TrendsView: View {
    private static let historyDays = 60     // 够 30 天和前一个 30 天对比

    @Query private var exercises: [Exercise]
    @AppStorage(ProfileKey.days) private var weeklyGoal = 0
    @State private var health = HealthManager()
    @State private var healthDays: [DayHealth] = []
    @State private var loadFailed = false
    @State private var metric = TrendMetric.sets
    @State private var range = 7
    @State private var selectedDate: Date?
    @State private var showsSample = false      // 仅开发时：用示例数据看效果

    init() {
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .day, value: -Self.historyDays, to: calendar.startOfDay(for: .now)) ?? .now
        _exercises = Query(filter: #Predicate<Exercise> { $0.day >= start }, sort: \Exercise.day)
    }

    private var shownLogs: [Date: TrainingLog] { showsSample ? SampleTrends.logs : trainingLogs }
    private var shownHealth: [DayHealth] { showsSample ? SampleTrends.health : healthDays }

    var body: some View {
        ScrollView(.vertical) {
            content(logs: shownLogs, health: shownHealth)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.vertical, 32)
        }
        .scrollIndicators(.hidden)
        .overlay(alignment: .top) { if showsSample { sampleBadge } }
        .task { await reload() }
        .refreshable { await reload() }
        .sensoryFeedback(.selection, trigger: metric)
        .sensoryFeedback(.selection, trigger: range)
    }

    private func content(logs: [Date: TrainingLog], health bodyDays: [DayHealth]) -> some View {
        let all: [DayValue] = values(metric, logs: logs, health: bodyDays)
        let chartData: [DayValue] = Array(all.suffix(range))
        let onConnect: (() -> Void)? = needsConnect ? { connect() } : nil

        return VStack(alignment: .leading, spacing: 40) {
            WeekHero(logs: logs, goal: weeklyGoal)
            rangePicker
            TrendChart(metric: metric, range: range, data: chartData, selectedDate: $selectedDate,
                       emptyText: emptyText, onConnect: onConnect)
            cards(logs: logs, health: bodyDays)
            sampleButton
        }
    }

    @ViewBuilder
    private var sampleButton: some View {
        #if DEBUG
        Button {
            withAnimation(.snappy) { showsSample.toggle() }
        } label: {
            let title: String = showsSample ? "关闭示例数据" : "看示例数据（仅开发时显示）"
            Text(title)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        #endif
    }

    private var sampleBadge: some View {
        Text("示例数据")
            .font(.caption.weight(.semibold))
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Theme.accent, in: Capsule())
    }

    // MARK: 7 天 / 30 天
    private var rangePicker: some View {
        HStack(spacing: 8) {
            ForEach([7, 30], id: \.self) { days in
                let isOn = days == range
                Button {
                    withAnimation(.snappy) {
                        range = days
                        selectedDate = nil
                    }
                } label: {
                    Text("\(days) 天")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isOn ? Theme.onAccent : Theme.accent)
                        .padding(.horizontal, 18)
                        .frame(height: 40)
                        .background(isOn ? Theme.accent : Color(.secondarySystemBackground), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    // MARK: 指标卡，点一下切换上面的图表
    private func cards(logs: [Date: TrainingLog], health: [DayHealth]) -> some View {
        let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
        return LazyVGrid(columns: columns, spacing: 12) {
            ForEach(TrendMetric.allCases) { item in
                let all = values(item, logs: logs, health: health)
                Button {
                    withAnimation(.snappy) {
                        metric = item
                        selectedDate = nil
                    }
                } label: {
                    MetricCard(metric: item,
                               value: item.summarize(Array(all.suffix(range))),
                               previous: item.summarize(Array(all.dropLast(range).suffix(range))),
                               range: range,
                               selected: item == metric)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(item == metric ? .isSelected : [])
            }
        }
    }

    // MARK: 数据整理
    private var trainingLogs: [Date: TrainingLog] {
        var result: [Date: TrainingLog] = [:]
        for exercise in exercises {
            let done = exercise.sets.filter(\.done)
            guard !done.isEmpty else { continue }
            var log = result[exercise.day] ?? TrainingLog()
            log.sets += done.count
            log.volume += done.reduce(0.0) { $0 + Double($1.reps) * $1.weight }
            result[exercise.day] = log
        }
        return result
    }

    private func values(_ metric: TrendMetric, logs: [Date: TrainingLog], health: [DayHealth]) -> [DayValue] {
        let byDay = Dictionary(health.map { ($0.day, $0) }, uniquingKeysWith: { first, _ in first })
        return TrendDates.last(Self.historyDays).map { day in
            let value: Double? = switch metric {
            case .sets: Double(logs[day]?.sets ?? 0)
            case .volume: logs[day]?.volume ?? 0
            case .calories: byDay[day]?.activeCalories
            case .minutes: byDay[day]?.workoutMinutes
            case .sleep: byDay[day]?.sleepHours
            case .hrv: byDay[day]?.hrv
            }
            return DayValue(day: day, value: value)
        }
    }

    // MARK: 没有数据时说清楚怎么才会有
    private var needsConnect: Bool { !metric.isTraining && health.status == .needsPermission }

    private var emptyText: String {
        switch metric {
        case .sets: return "在今日页完成一组\n这里就会长出第一根柱子"
        case .volume: return "完成一组带重量的动作\n就能看到你一共举起了多少"
        case .calories, .minutes, .sleep, .hrv:
            if loadFailed || health.status == .failed { return "健康数据读取失败\n下拉可以重试" }
            switch health.status {
            case .unavailable: return "这台设备不支持健康数据"
            case .needsPermission: return "连接后就能看到手表记录的数据"
            case .checking, .loading: return "正在读取健康数据…"
            default:
                switch metric {
                case .calories: return "戴着手表活动\n这里会记录每天的消耗"
                case .minutes: return "用手表记录一次训练\n就能看到练了多久"
                default: return "戴着手表睡一晚\n第二天就能看到"
                }
            }
        }
    }

    private func connect() {
        Task {
            await health.connect()
            await loadHistory()
        }
    }

    private func reload() async {
        await health.start()
        await loadHistory()
    }

    private func loadHistory() async {
        guard health.status == .ready else { return }
        do {
            healthDays = try await health.history(days: Self.historyDays)
            loadFailed = false
        } catch {
            loadFailed = true
        }
    }
}

enum TrendDates {
    static var today: Date { Calendar.current.startOfDay(for: .now) }

    static func last(_ count: Int) -> [Date] {
        let end = today
        return (0..<count).reversed().compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: end) }
    }

    // 本周一到周日
    static var thisWeek: [Date] {
        let calendar = Calendar.current
        let sinceMonday = (calendar.component(.weekday, from: today) + 5) % 7
        return (0..<7).compactMap {
            calendar.date(byAdding: .day, value: $0 - sinceMonday, to: today)
        }
    }
}

// MARK: - 顶部：本周目标圆环 + 一周打卡
struct WeekHero: View {
    let logs: [Date: TrainingLog]
    let goal: Int           // 0 = 没设置
    @State private var appeared = false

    init(logs: [Date: TrainingLog], goal: Int) {
        self.logs = logs
        self.goal = goal
    }

    private var week: [Date] { TrendDates.thisWeek }
    private var trained: Int { week.filter { logs[$0] != nil }.count }
    private var fraction: Double { min(Double(trained) / Double(goal == 0 ? 7 : goal), 1) }

    private var ringLabel: String {
        goal == 0 ? "本周练了 \(trained) 天" : "本周练了 \(trained) 天，目标 \(goal) 天"
    }

    private var headline: String {
        if trained == 0 { return "这周\n从今天开始" }
        if goal == 0 { return "这周练了\n\(trained) 天" }
        return trained >= goal ? "本周目标\n达成了" : "再练 \(goal - trained) 天\n就达标"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("本周")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Text(headline)
                        .font(.system(size: 38, weight: .heavy))
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
                ring
            }
            weekStrip
        }
        .onAppear {
            withAnimation(.spring(duration: 0.9)) { appeared = true }
        }
    }

    private var ring: some View {
        ZStack {
            Circle().stroke(Color(.secondarySystemBackground), lineWidth: 12)
            Circle()
                .trim(from: 0, to: appeared ? fraction : 0)
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(trained)")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
                Text(goal == 0 ? "天" : "/ \(goal) 天")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 112, height: 112)
        .animation(.snappy, value: trained)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: ringLabel))
    }

    private var weekStrip: some View {
        HStack(spacing: 6) {
            ForEach(week, id: \.self) { day in
                let done = logs[day] != nil
                let isToday = day == TrendDates.today
                VStack(spacing: 8) {
                    Text(Weekday.shortName(Calendar.current.component(.weekday, from: day)))
                        .font(.caption.weight(isToday ? .bold : .medium))
                        .foregroundStyle(isToday ? .primary : .secondary)
                    ZStack {
                        Circle().fill(done ? Theme.accent : Color(.secondarySystemBackground))
                        if isToday && !done { Circle().strokeBorder(Theme.accent, lineWidth: 2) }
                        if done {
                            Image(systemName: "checkmark")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(Theme.onAccent)
                        }
                    }
                    .frame(height: 38)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: day.formatted(Date.FormatStyle.chinese.weekday(.wide)) + (done ? "，已训练" : "，未训练")))
            }
        }
    }
}

// MARK: - 可以滑动查看每一天的图表
struct TrendChart: View {
    let metric: TrendMetric
    let range: Int
    let data: [DayValue]
    @Binding var selectedDate: Date?
    let emptyText: String
    let onConnect: (() -> Void)?

    private var hasData: Bool { data.contains { ($0.value ?? 0) > 0 } }
    private var selected: DayValue? {
        guard let selectedDate else { return nil }
        return data.first { Calendar.current.isDate($0.day, inSameDayAs: selectedDate) }
    }

    private var caption: String {
        guard let selected else { return "\(metric.title) · 最近 \(range) 天" }
        return selected.day.formatted(Date.FormatStyle.chinese.month().day().weekday(.wide))
    }

    private var number: String {
        let value = selected == nil ? metric.summarize(data) : selected?.value
        return value.map(metric.format) ?? "–"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if hasData {
                VStack(alignment: .leading, spacing: 4) {
                    Text(caption)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(number)
                            .font(.system(size: 56, weight: .bold, design: .rounded))
                            .contentTransition(.numericText())
                        Text(metric.unit)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                chart
            } else {
                emptyState
            }
        }
        .animation(.snappy, value: selected?.day)
        .sensoryFeedback(.selection, trigger: selected?.day)
    }

    private var chart: some View {
        Chart(data) { item in
            if let value = item.value {
                BarMark(x: .value("日期", item.day, unit: .day),
                        y: .value(metric.title, value),
                        width: .ratio(range == 7 ? 0.55 : 0.65))
                    .foregroundStyle(Theme.accent.opacity(selected == nil || selected?.day == item.day ? 1 : 0.2))
                    .cornerRadius(range == 7 ? 8 : 3)
            }
        }
        .chartXSelection(value: $selectedDate)
        .chartXScale(domain: chartDomain)
        .chartYAxis(.hidden)
        .chartXAxis {
            if range == 7 {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: Date.FormatStyle.chinese.weekday(.narrow), centered: true)
                }
            } else {
                AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                    AxisValueLabel(format: .dateTime.month(.defaultDigits).day())
                }
            }
        }
        .frame(height: 200)
    }

    // 固定显示完整的 7 / 30 天，中间缺数据也不会缩短
    private var chartDomain: ClosedRange<Date> {
        let first = data.first?.day ?? .now
        let last = data.last?.day ?? .now
        return first...(Calendar.current.date(byAdding: .day, value: 1, to: last) ?? last)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(alignment: .bottom, spacing: 12) {
                ForEach(Array([0.35, 0.6, 0.45, 0.8, 0.55, 0.95, 0.7].enumerated()), id: \.offset) { _, height in
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color(.secondarySystemBackground))
                        .frame(height: 130 * height)
                }
            }
            .frame(height: 130, alignment: .bottom)
            .accessibilityHidden(true)

            Text(emptyText)
                .font(.title3.weight(.semibold))

            if let onConnect {
                Button(action: onConnect) {
                    Text("连接健康数据")
                        .font(.headline)
                        .foregroundStyle(Theme.onAccent)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 14)
                        .background(Theme.accent, in: Capsule())
                }
            }
        }
    }
}

// MARK: - 指标卡
struct MetricCard: View {
    let metric: TrendMetric
    let value: Double?
    let previous: Double?
    let range: Int
    let selected: Bool

    // 和前一个同样长的时间段比
    private var change: String {
        guard let value, let previous, previous > 0 else { return "前 \(range) 天无数据" }
        let percent = Int(((value - previous) / previous * 100).rounded())
        if percent == 0 { return "和前 \(range) 天持平" }
        return "比前 \(range) 天 \(percent > 0 ? "+" : "")\(percent)%"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: metric.icon).font(.footnote.weight(.bold))
                Text(metric.title).font(.subheadline.weight(.semibold))
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value.map(metric.format) ?? "–")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .contentTransition(.numericText())
                    Text(metric.unit).font(.footnote.weight(.semibold)).opacity(0.6)
                }
                Text(change).font(.caption).opacity(0.6)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        .foregroundStyle(selected ? Theme.onAccent : Theme.accent)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(selected ? Theme.accent : Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 24))
        .contentShape(Rectangle())
    }
}

// MARK: - 示例数据：只用来在模拟器里看效果，不会写进训练记录
enum SampleTrends {
    static var logs: [Date: TrainingLog] {
        var result: [Date: TrainingLog] = [:]
        for (index, day) in TrendDates.last(60).enumerated() where [0, 2, 3, 5].contains(index % 7) {
            let sets = 9 + (index * 5) % 11
            result[day] = TrainingLog(sets: sets, volume: Double(sets * (110 + index)))
        }
        return result
    }

    static var health: [DayHealth] {
        TrendDates.last(60).enumerated().map { index, day in
            DayHealth(day: day,
                      sleepHours: 6.3 + Double((index * 7) % 10) * 0.2,
                      hrv: 44 + Double((index * 11) % 17),
                      activeCalories: 380 + Double((index * 37) % 260),
                      workoutMinutes: [0, 2, 3, 5].contains(index % 7) ? 42 + Double((index * 5) % 28) : nil)
        }
    }
}

#Preview {
    TrendsView()
        .modelContainer(for: [Exercise.self, PlanItem.self, SavedMove.self], inMemory: true)
}
