import Foundation

public enum AscendText {
    private static let urlPattern = try! NSRegularExpression(pattern: #"\b[a-zA-Z][a-zA-Z0-9+.-]*://[^\s<>]+"#)

    public static func clean(_ text: String) -> String {
        guard text.contains("\u{2014}") else { return text }
        func normalize(_ part: Substring) -> String {
            part.replacingOccurrences(of: "[ \\t]*\u{2014}[ \\t]*", with: ": ", options: .regularExpression)
        }
        let matches = urlPattern.matches(in: text, range: NSRange(text.startIndex..., in: text))
        var result = ""
        var cursor = text.startIndex
        for match in matches {
            guard let range = Range(match.range, in: text) else { continue }
            result += normalize(text[cursor..<range.lowerBound])
            result += text[range]
            cursor = range.upperBound
        }
        return result + normalize(text[cursor...])
    }
}

public struct WeeklyPlanItem: Identifiable, Equatable, Sendable {
    public var id = UUID()
    public var weekday: Int // Monday = 0
    public var title: String
    public var minutes: Int
    public var optional: Bool = false
    public var external: Bool = false
    public var included = true
    public var notes = ""
}

public struct WeeklyPlanImport: Sendable {
    public var items: [WeeklyPlanItem] = []
    public var warnings: [String] = []
}

public struct ImportedWeeklyPlan: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var weekStart: Date
    public var sourceName: String
    public var taskIDs: [UUID]
    public var importedAt: Date
}

public struct RecurringTask: Identifiable, Codable, Equatable, Sendable {
    public var id = UUID()
    public var title = ""
    public var minutes = 30
    public var weekdays: Set<Int> = Set(0..<7)
    public var outsideCore = false
    public var startsOn = Calendar.current.startOfDay(for: Date())
}

public struct SchedulingPreferences: Codable, Equatable, Sendable {
    public var startHour = 9
    public var startMinute = 0
    public var focusHours = 6.0
    public var breakMinutes = 10
    public var useImportedBudget = true

    public init(startHour: Int = 9, startMinute: Int = 0, focusHours: Double = 6,
                breakMinutes: Int = 10, useImportedBudget: Bool = true) {
        self.startHour = startHour
        self.startMinute = startMinute
        self.focusHours = focusHours
        self.breakMinutes = breakMinutes
        self.useImportedBudget = useImportedBudget
    }
}
