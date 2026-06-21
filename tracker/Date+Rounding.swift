import Foundation

extension Date {
    /// Rounds to the nearest 5 minutes (e.g. for picker snapping).
    func roundedToNearestFiveMinutes() -> Date {
        let step: TimeInterval = 5 * 60
        let t = timeIntervalSinceReferenceDate
        return Date(timeIntervalSinceReferenceDate: (t / step).rounded() * step)
    }
}
