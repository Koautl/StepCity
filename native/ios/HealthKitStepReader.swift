import Foundation
import HealthKit

enum HealthKitStepError: Error {
    case healthDataUnavailable
    case stepTypeUnavailable
    case missingStatistics
}

/// Native service used by the future Godot iOS plugin.
/// It reads one aggregate value and does not expose individual samples to the game.
@available(iOS 15.0, *)
final class HealthKitStepReader {
    private let store = HKHealthStore()

    var isAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    func requestReadPermission() async throws {
        guard isAvailable else {
            throw HealthKitStepError.healthDataUnavailable
        }
        guard let stepType = HKObjectType.quantityType(forIdentifier: .stepCount) else {
            throw HealthKitStepError.stepTypeUnavailable
        }

        // HealthKit intentionally does not disclose whether read access to an
        // individual type was denied. A successful request means the sheet ran.
        try await store.requestAuthorization(toShare: [], read: [stepType])
    }

    func dailySteps(
        on day: Date,
        calendar inputCalendar: Calendar = .autoupdatingCurrent
    ) async throws -> Int {
        guard isAvailable else {
            throw HealthKitStepError.healthDataUnavailable
        }
        guard let stepType = HKObjectType.quantityType(forIdentifier: .stepCount) else {
            throw HealthKitStepError.stepTypeUnavailable
        }

        var calendar = inputCalendar
        calendar.timeZone = inputCalendar.timeZone
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else {
            throw HealthKitStepError.missingStatistics
        }

        let predicate = HKQuery.predicateForSamples(
            withStart: start,
            end: end,
            options: [.strictStartDate, .strictEndDate]
        )

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: stepType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, statistics, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let count = statistics?
                    .sumQuantity()?
                    .doubleValue(for: HKUnit.count()) ?? 0
                continuation.resume(returning: max(0, Int(count.rounded(.down))))
            }
            self.store.execute(query)
        }
    }
}

