import Foundation
import HealthKit
import Observation

// 今天的一次训练（来自手表）
struct WorkoutInfo: Identifiable {
    let id: UUID
    let minutes: Double
    let calories: Double?
    let averageHeartRate: Double?
}

// 从 HealthKit 读到的数据。nil = 没有数据，或用户没有允许读取
struct HealthSnapshot {
    var sleepHours: Double?         // 昨晚睡眠
    var hrv: Double?                // 最近 24 小时平均 HRV（ms）
    var hrvWeekAverage: Double?     // 最近 7 天平均 HRV（ms）
    var restingHeartRate: Double?   // 最近一次静息心率
    var activeCalories: Double?     // 今天的活动消耗（kcal）
    var workouts: [WorkoutInfo] = []

    var isEmpty: Bool {
        sleepHours == nil && hrv == nil && restingHeartRate == nil
            && activeCalories == nil && workouts.isEmpty
    }
}

@Observable
final class HealthManager {
    enum Status {
        case checking, unavailable, needsPermission, loading, ready, failed
    }

    private(set) var status: Status = .checking
    private(set) var snapshot = HealthSnapshot()

    private let store = HKHealthStore()

    // 只申请读取，不写入
    private let readTypes: Set<HKObjectType> = [
        HKCategoryType(.sleepAnalysis),
        HKQuantityType(.heartRateVariabilitySDNN),
        HKQuantityType(.restingHeartRate),
        HKQuantityType(.heartRate),
        HKQuantityType(.activeEnergyBurned),
        HKObjectType.workoutType()
    ]

    // 打开页面时调用：以前申请过权限就直接读，没申请过就等用户点按钮
    func start() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            status = .unavailable
            return
        }
        do {
            let request = try await store.statusForAuthorizationRequest(toShare: [], read: readTypes)
            if request == .unnecessary {
                await load()
            } else {
                status = .needsPermission
            }
        } catch {
            status = .failed
        }
    }

    // 用户点「连接健康数据」时调用
    func connect() async {
        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
            await load()
        } catch {
            status = .failed
        }
    }

    private func load() async {
        status = .loading
        let now = Date.now
        let today = Calendar.current.startOfDay(for: now)
        let bpm = HKUnit.count().unitDivided(by: .minute())
        let ms = HKUnit.secondUnit(with: .milli)

        do {
            var result = HealthSnapshot()
            result.sleepHours = try await sleepHours(today: today, now: now)
            result.hrv = try await statistics(.heartRateVariabilitySDNN, from: now.addingTimeInterval(-86_400),
                                              to: now, options: .discreteAverage)?
                .averageQuantity()?.doubleValue(for: ms)
            result.hrvWeekAverage = try await statistics(.heartRateVariabilitySDNN, from: now.addingTimeInterval(-7 * 86_400),
                                                         to: now, options: .discreteAverage)?
                .averageQuantity()?.doubleValue(for: ms)
            result.restingHeartRate = try await statistics(.restingHeartRate, from: now.addingTimeInterval(-2 * 86_400),
                                                           to: now, options: .mostRecent)?
                .mostRecentQuantity()?.doubleValue(for: bpm)
            result.activeCalories = try await statistics(.activeEnergyBurned, from: today,
                                                         to: now, options: .cumulativeSum)?
                .sumQuantity()?.doubleValue(for: .kilocalorie())
            result.workouts = try await workouts(from: today, to: now, bpm: bpm)
            snapshot = result
            status = .ready
        } catch {
            status = .failed
        }
    }

    // 平均值 / 总和 / 最近值，都由系统统计，手机和手表重复的记录会自动去重
    private func statistics(_ id: HKQuantityTypeIdentifier, from start: Date, to end: Date,
                            options: HKStatisticsOptions) async throws -> HKStatistics? {
        let range = HKQuery.predicateForSamples(withStart: start, end: end)
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(id), predicate: range),
            options: options)
        do {
            return try await descriptor.result(for: store)
        } catch let error as HKError where error.code == .errorNoData {
            return nil
        }
    }

    // 昨晚睡眠：昨天 18:00 到今天 12:00，只算真正睡着的时间
    private func sleepHours(today: Date, now: Date) async throws -> Double? {
        let start = today.addingTimeInterval(-6 * 3600)
        let end = min(now, today.addingTimeInterval(12 * 3600))
        let range = HKQuery.predicateForSamples(withStart: start, end: end)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: range)],
            sortDescriptors: [SortDescriptor(\.startDate)])
        let asleep = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        let samples = try await descriptor.result(for: store).filter { asleep.contains($0.value) }

        // 多个来源的记录可能重叠，重叠部分只算一次
        var total: TimeInterval = 0
        var coveredUntil = start
        for sample in samples {
            let from = max(sample.startDate, coveredUntil)
            let to = min(sample.endDate, end)
            if to > from {
                total += to.timeIntervalSince(from)
                coveredUntil = to
            }
        }
        return total > 0 ? total / 3600 : nil
    }

    private func workouts(from start: Date, to end: Date, bpm: HKUnit) async throws -> [WorkoutInfo] {
        let range = HKQuery.predicateForSamples(withStart: start, end: end)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.workout(range)],
            sortDescriptors: [SortDescriptor(\.startDate)])
        return try await descriptor.result(for: store).map { workout in
            WorkoutInfo(
                id: workout.uuid,
                minutes: workout.duration / 60,
                calories: workout.statistics(for: HKQuantityType(.activeEnergyBurned))?
                    .sumQuantity()?.doubleValue(for: .kilocalorie()),
                averageHeartRate: workout.statistics(for: HKQuantityType(.heartRate))?
                    .averageQuantity()?.doubleValue(for: bpm))
        }
    }
}
