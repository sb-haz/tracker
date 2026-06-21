import Foundation
import SwiftUI

enum TimeEntryParser {
    /// Parses strings like "500" (5pm), "530" (5:30pm), "1430" (2:30pm), "5pm", "9am".
    /// Returns (hour in 24h, minute) or nil.
    static func parse(_ string: String) -> (hour: Int, minute: Int)? {
        let raw = string.trimmingCharacters(in: .whitespaces).lowercased()
        guard !raw.isEmpty else { return nil }
        let digits = raw.filter(\.isNumber)
        let hasP = raw.contains("p")
        let hasA = raw.contains("a") && !raw.contains("pm")
        let defaultPM: Bool = {
            if hasA || hasP { return hasP }
            if digits.count <= 2 { return true }
            if digits.count == 4, let h = Int(digits.prefix(2)), (1...12).contains(h) { return true }
            return false
        }()
        let isPM = defaultPM

        if digits.isEmpty { return nil }

        switch digits.count {
        case 1:
            guard let h = Int(digits), (1...9).contains(h) else { return nil }
            let hour24 = isPM ? (h == 12 ? 12 : h + 12) : (h == 12 ? 0 : h)
            return (hour24, 0)
        case 2:
            guard let h = Int(digits), (1...12).contains(h) else { return nil }
            let hour24 = isPM ? (h == 12 ? 12 : h + 12) : (h == 12 ? 0 : h)
            return (hour24, 0)
        case 3:
            let h = Int(digits.prefix(1))!
            let m = Int(digits.suffix(2))!
            guard (1...9).contains(h), (0...59).contains(m) else { return nil }
            let hour24 = isPM ? (h == 12 ? 12 : h + 12) : (h == 12 ? 0 : h)
            return (hour24, m)
        case 4:
            let h = Int(digits.prefix(2))!
            let m = Int(digits.suffix(2))!
            guard (0...59).contains(m) else { return nil }
            if (13...23).contains(h) || h == 0 {
                return (h, m)
            }
            if (1...12).contains(h) {
                let hour24 = isPM ? (h == 12 ? 12 : h + 12) : (h == 12 ? 0 : h)
                return (hour24, m)
            }
            return nil
        default:
            return nil
        }
    }

    /// Apply parsed time to a date (same calendar day, new time). Rounds minute to nearest 5.
    static func apply(parsed: (hour: Int, minute: Int), to base: Date) -> Date {
        let cal = Calendar.current
        let start = cal.startOfDay(for: base)
        let minute = (parsed.minute / 5) * 5
        return cal.date(bySettingHour: parsed.hour, minute: minute, second: 0, of: start) ?? base
    }

    static func formatTime(_ d: Date) -> String {
        let cal = Calendar.current
        let h = cal.component(.hour, from: d)
        let m = cal.component(.minute, from: d)
        return String(format: "%d:%02d", h, m)
    }
}

/// Reusable section: DatePicker + "Or type time" field (e.g. 500, 5pm, 1430).
struct DateTimeSection: View {
    @Binding var date: Date
    @State private var timeString = ""

    var body: some View {
        Section {
            DatePicker("Date & Time", selection: $date)
                .onChange(of: date) { _, newValue in
                    date = newValue.roundedToNearestFiveMinutes()
                }
            HStack {
                Text("Or type time")
                Spacer()
                TextField("e.g. 500, 5pm, 1430", text: $timeString)
                    .keyboardType(.numbersAndPunctuation)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 160)
                    .onSubmit {
                        if let parsed = TimeEntryParser.parse(timeString) {
                            date = TimeEntryParser.apply(parsed: parsed, to: date)
                            date = date.roundedToNearestFiveMinutes()
                            timeString = TimeEntryParser.formatTime(date)
                        }
                    }
            }
        }
        .onAppear {
            timeString = TimeEntryParser.formatTime(date)
        }
        .onChange(of: date) { _, newValue in
            timeString = TimeEntryParser.formatTime(newValue)
        }
    }
}
