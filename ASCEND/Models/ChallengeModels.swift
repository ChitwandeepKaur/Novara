import Foundation

public struct ChallengeDay: Identifiable, Codable, Equatable, Sendable {
    public var id: Int
    public var learningHours: Double?
    public var steps: Double?
    public var movement: Bool?
    public var calories: Double?
    public var nutrition = ""
    public var treatMeal: Bool?
    public var water: Double?
    public var sleep: Double?
    public var rating = ""
    public var notes = ""
    public var workoutMinutes: Double?
    public var leetcodeQuestions: Int?
    public init(id: Int) { self.id = id }
    public var goalsCompleted: Int? { goalsCompleted(for: .hard, goals: .legacy) }
    public func goalsCompleted(for variant: Challenge75Variant, goals: ChallengeGoals) -> Int? {
        switch variant {
        case .workout:
            return workoutMinutes.map { $0 >= goals.workoutMinutes ? 1 : 0 }
        case .dsa:
            return leetcodeQuestions.map { $0 >= goals.practiceQuestions ? 1 : 0 }
        case .hard:
            let metrics = ChallengeMetric.dailyGoals
            guard metrics.contains(where: { $0.value(self) != nil }) else { return nil }
            return metrics.filter { ($0.value(self) ?? -1) >= $0.target(in: goals) }.count
        }
    }
    public var completion: Double? { completion(for: .hard, goals: .legacy) }
    public func completion(for variant: Challenge75Variant, goals: ChallengeGoals) -> Double? {
        goalsCompleted(for: variant, goals: goals).map { Double($0) / (variant == .hard ? 5 : 1) }
    }
}

public struct ChallengeWeek: Identifiable, Codable, Equatable, Sendable {
    public var id: Int
    public var weight: Double?
    public var waist: Double?
    public var chest: Double?
    public var arm: Double?
    public var leg: Double?
    public var gymProgress = ""
    public var reflection = ""
    public var wentWell = ""
    public var improve = ""
    public var studyHoursOverride: Double?
    public var studyHoursReviewed: Bool?
    public init(id: Int) { self.id = id }
}

public struct ChallengeGoals: Codable, Equatable, Sendable {
    public var learningHours = 1.0
    public var steps = 7000.0
    public var movementMinutes = 30.0
    public var waterLitres = 2.0
    public var sleepHours = 7.0
    public var workoutMinutes = 30.0
    public var practiceQuestions = 3

    public init() {}

    static var legacy: Self {
        var goals = Self()
        goals.learningHours = 8
        return goals
    }

    var isValid: Bool {
        (0.25...24).contains(learningHours) && (1...100_000).contains(steps) &&
        (1...1440).contains(movementMinutes) && (0.1...20).contains(waterLitres) &&
        (0.25...24).contains(sleepHours) && (1...1440).contains(workoutMinutes) &&
        (1...100).contains(practiceQuestions)
    }
}

public struct Challenge75: Codable, Equatable, Sendable {
    public var rewardID: UUID? = UUID()
    public var variant: Challenge75Variant? = nil
    public var startDate: Date
    public var days: [ChallengeDay] = []
    public var weeks: [ChallengeWeek] = []
    public private(set) var configuredDuration: Int?
    public private(set) var configuredGoals: ChallengeGoals?
    public private(set) var configuredCheckInWeekday: Int?
    public private(set) var configuredStudyRewardRate: Double?

    public init(startDate: Date = Date(), variant: Challenge75Variant = .hard) {
        self.startDate = Calendar.current.startOfDay(for: startDate)
        self.variant = variant
        self.configuredGoals = ChallengeGoals()
        self.configuredCheckInWeekday = 0
        self.configuredStudyRewardRate = 0
    }

    public var challengeVariant: Challenge75Variant { variant ?? .hard }
    public var duration: Int { min(365, max(1, configuredDuration ?? 75)) }
    public var weekCount: Int { (duration + 6) / 7 }
    public var goals: ChallengeGoals {
        guard let configuredGoals, configuredGoals.isValid else { return .legacy }
        return configuredGoals
    }
    public var checkInWeekday: Int { configuredCheckInWeekday ?? 7 }
    public var studyRewardRate: Double {
        let rate = configuredStudyRewardRate ?? 0.1
        return (0...1000).contains(rate) ? rate : 0
    }
    public var minimumDuration: Int {
        let lastDay = days.map(\.id).filter { (1...365).contains($0) }.max() ?? 1
        let lastWeek = weeks.map(\.id).filter { (1...53).contains($0) }.max() ?? 1
        return max(lastDay, (lastWeek - 1) * 7 + 1)
    }

    public mutating func configure(startDate: Date, duration: Int, goals: ChallengeGoals,
                                   checkInWeekday: Int, studyRewardRate: Double) throws {
        let start = Calendar.current.startOfDay(for: startDate)
        guard (minimumDuration...365).contains(duration), goals.isValid, (0...7).contains(checkInWeekday),
              (0...1000).contains(studyRewardRate) else {
            throw QuestEngineError("Choose a duration that includes every saved log and enter goals within the displayed limits.")
        }
        let hasLogs = !days.isEmpty || !weeks.isEmpty
        guard !hasLogs || Calendar.current.isDate(start, inSameDayAs: self.startDate) else {
            throw QuestEngineError("The start date is locked after a log is saved.")
        }
        if !hasLogs { self.startDate = start }
        configuredDuration = duration
        configuredGoals = goals
        configuredCheckInWeekday = checkInWeekday
        configuredStudyRewardRate = studyRewardRate
    }

    public func goalsCompleted(_ day: ChallengeDay) -> Int? {
        day.goalsCompleted(for: challengeVariant, goals: goals)
    }

    public func completion(_ day: ChallengeDay) -> Double? {
        day.completion(for: challengeVariant, goals: goals)
    }

    public func countsAsComplete(_ day: ChallengeDay) -> Bool {
        challengeVariant == .hard ? !day.rating.isEmpty : goalsCompleted(day) == 1
    }
    public func date(for day: Int, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: day - 1, to: calendar.startOfDay(for: startDate))!
    }
    public func dayNumber(on date: Date = Date(), calendar: Calendar = .current) -> Int {
        (calendar.dateComponents([.day], from: calendar.startOfDay(for: startDate), to: calendar.startOfDay(for: date)).day ?? 0) + 1
    }
    public func entry(_ day: Int) -> ChallengeDay { days.first { $0.id == day } ?? ChallengeDay(id: day) }
    public func week(_ week: Int) -> ChallengeWeek { weeks.first { $0.id == week } ?? ChallengeWeek(id: week) }
}

public enum ChallengeMetric: String, CaseIterable, Identifiable {
    case learning, steps, movement, water, sleep, green
    public var id: String { rawValue }
    public static let dailyGoals: [Self] = [.learning, .steps, .movement, .water, .sleep]
    public var title: String {
        switch self {
        case .learning: return "Learning hours"
        case .steps: return "Steps"
        case .movement: return "Movement minutes"
        case .water: return "Water (L)"
        case .sleep: return "Sleep hours"
        case .green: return "Green days"
        }
    }
    public func target(in goals: ChallengeGoals) -> Double {
        switch self {
        case .learning: return goals.learningHours
        case .steps: return goals.steps
        case .water: return goals.waterLitres
        case .sleep: return goals.sleepHours
        case .movement: return goals.movementMinutes
        case .green: return 1
        }
    }
    public func value(_ day: ChallengeDay) -> Double? {
        switch self {
        case .learning: return day.learningHours
        case .steps: return day.steps
        case .water: return day.water
        case .sleep: return day.sleep
        case .movement: return day.workoutMinutes ?? day.movement.map { $0 ? 30 : 0 }
        case .green: return day.rating.isEmpty ? nil : (day.rating == "Green" ? 1 : 0)
        }
    }
}

public enum Challenge75Variant: String, CaseIterable, Codable, Identifiable, Sendable {
    case hard
    case workout
    case dsa

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .hard: return "Daily Balance"
        case .workout: return "Workout"
        case .dsa: return "Coding Practice"
        }
    }
}
