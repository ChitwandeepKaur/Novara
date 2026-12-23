import Foundation

public enum ChallengeEngine {
    public static func save(_ day: ChallengeDay, in challenge: inout Challenge75, now: Date = Date()) throws {
        let values = [day.learningHours, day.steps, day.calories, day.water, day.sleep, day.workoutMinutes].compactMap { $0 }
        guard (1...challenge.duration).contains(day.id), day.id <= challenge.dayNumber(on: now),
              values.allSatisfy({ $0.isFinite && $0 >= 0 }),
              (day.learningHours ?? 0) <= 24, (day.sleep ?? 0) <= 24, (day.workoutMinutes ?? 0) <= 1440,
              (day.leetcodeQuestions ?? 0) >= 0,
              ["", "On Track", "Mostly On Track", "Off Track"].contains(day.nutrition),
              ["", "Green", "Yellow", "Red"].contains(day.rating) else {
            throw QuestEngineError("Use nonnegative values, at most 24 learning or sleep hours, and a day that has already started.")
        }
        challenge.days.removeAll { $0.id == day.id }
        challenge.days.append(day)
    }

    public static func save(_ week: ChallengeWeek, in challenge: inout Challenge75, now: Date = Date()) throws {
        guard (1...challenge.weekCount).contains(week.id), (week.id - 1) * 7 < challenge.dayNumber(on: now),
              [week.weight, week.waist, week.chest, week.arm, week.leg, week.studyHoursOverride].compactMap({ $0 }).allSatisfy({ $0.isFinite && $0 >= 0 }),
              (week.studyHoursOverride ?? 0) <= 168 else {
            throw QuestEngineError("Enter nonnegative measurements for a week that has already started.")
        }
        challenge.weeks.removeAll { $0.id == week.id }
        challenge.weeks.append(week)
    }

    public static func studyHours(for week: Int, in challenge: Challenge75) -> Double {
        guard (1...challenge.weekCount).contains(week) else { return 0 }
        let first = (week - 1) * 7 + 1
        let last = min(challenge.duration, first + 6)
        if let override = challenge.week(week).studyHoursOverride { return override }
        return challenge.days.filter { (first...last).contains($0.id) }
            .compactMap(\.learningHours).reduce(0, +)
    }

    public static func funBudget(for week: Int, in challenge: Challenge75) -> Decimal {
        Decimal(studyHours(for: week, in: challenge)) * Decimal(challenge.studyRewardRate)
    }

    public static func studyHours(for week: Int, in state: AppState, fallback: Challenge75) -> Double {
        guard (1...fallback.weekCount).contains(week) else { return 0 }
        guard fallback.challengeVariant != .hard, let hard = state.challenge(for: .hard) else {
            return studyHours(for: week, in: fallback)
        }
        if let override = fallback.week(week).studyHoursOverride { return override }
        let first = (week - 1) * 7 + 1
        let start = fallback.date(for: first)
        let end = fallback.date(for: min(fallback.duration, first + 6))
        let hardDay = hard.dayNumber(on: start)
        if (1...hard.duration).contains(hardDay), (hardDay - 1) % 7 == 0,
           hard.date(for: min(hard.duration, hardDay + 6)) == end,
           let override = hard.week((hardDay - 1) / 7 + 1).studyHoursOverride { return override }
        let matching = hard.days.filter {
            let date = hard.date(for: $0.id)
            return date >= start && date <= end
        }
        if !matching.isEmpty { return matching.compactMap(\.learningHours).reduce(0, +) }
        return studyHours(for: week, in: fallback)
    }

    public static func average(_ values: [Double?]) -> Double? {
        let present = values.compactMap { $0 }
        return present.isEmpty ? nil : present.reduce(0, +) / Double(present.count)
    }

    /// Spreadsheet denominators ignore empty cells; explicit zero and No remain recorded values.
    public static func summary(_ days: [ChallengeDay], goals: ChallengeGoals? = nil) -> [(String, Double?)] {
        let nutrition = days.filter { !$0.nutrition.isEmpty }
        let goals = goals ?? .legacy
        let movement = days.compactMap { ChallengeMetric.movement.value($0) }.map { $0 >= goals.movementMinutes }
        return [
            ("Average learning hours", average(days.map { $0.learningHours })),
            ("Average daily steps", average(days.map { $0.steps })),
            ("Average calories", average(days.map { $0.calories })),
            ("Average water (L)", average(days.map { $0.water })),
            ("Average sleep (hrs)", average(days.map { $0.sleep })),
            ("Nutrition consistency %", nutrition.isEmpty ? nil : Double(nutrition.filter { ["On Track", "Mostly On Track"].contains($0.nutrition) }.count) / Double(nutrition.count) * 100),
            ("Movement completion %", movement.isEmpty ? nil : Double(movement.filter { $0 }.count) / Double(movement.count) * 100),
            ("Goal completion %", average(days.map { $0.completion(for: .hard, goals: goals) }).map { $0 * 100 }),
            ("Movement days", Double(movement.filter { $0 }.count)),
            ("Treat meals", Double(days.filter { $0.treatMeal == true }.count)),
            ("Green days", Double(days.filter { $0.rating == "Green" }.count)),
            ("Yellow days", Double(days.filter { $0.rating == "Yellow" }.count)),
            ("Red days", Double(days.filter { $0.rating == "Red" }.count))
        ]
    }

    /// Matches the Sheet's streak helpers: a blank day breaks the following streak,
    /// while Current shows the last explicitly logged result for that metric.
    public static func streak(_ metric: ChallengeMetric, in challenge: Challenge75, through day: Int) -> (current: Int, longest: Int) {
        guard day > 0 else { return (0, 0) }
        var running = 0, current = 0, longest = 0
        for number in 1...min(challenge.duration, day) {
            guard let value = metric.value(challenge.entry(number)) else { running = 0; continue }
            running = value >= metric.target(in: challenge.goals) ? running + 1 : 0
            current = running
            longest = max(longest, running)
        }
        return (current, longest)
    }

    public static func rollingAverage(_ metric: ChallengeMetric, in challenge: Challenge75, day: Int) -> Double? {
        guard (1...challenge.duration).contains(day) else { return nil }
        return average((max(1, day - 6)...day).map { metric.value(challenge.entry($0)) })
    }

    public static func trend(_ metric: ChallengeMetric, in challenge: Challenge75, day: Int) -> Double? {
        let end = min(day, challenge.duration)
        guard end >= 14 else { return nil }
        guard let recent = average((end-6...end).map({ metric.value(challenge.entry($0)) })),
              let previous = average((end-13...end-7).map({ metric.value(challenge.entry($0)) })) else { return nil }
        return recent - previous
    }
}

// MARK: - Character XP rewards
extension ChallengeEngine {
    public static let goalXP = 10
    public static let fullDayBonusXP = 15
    public static let reflectionXP = 10
    public static let weeklyReflectionXP = 50
    public static func milestones(for challenge: Challenge75) -> [Int] {
        [7, 14, 21, 30, 45, 60, 75].filter { $0 < challenge.duration } + [challenge.duration]
    }

    /// Old backups without a reward ID use one stable namespace, so restoring them
    /// cannot manufacture a fresh set of rewards.
    public static func rewardPrefix(for challenge: Challenge75) -> String {
        let variantPrefix = challenge.challengeVariant == .hard ? "" : "\(challenge.challengeVariant.rawValue)_"
        return "challenge75_\(variantPrefix)\(challenge.rewardID?.uuidString ?? "legacy")_"
    }

    public static func earnedXP(in state: AppState, day: Int? = nil, variant: Challenge75Variant = .hard) -> Int {
        guard let challenge = state.challenge(for: variant) else { return 0 }
        let prefix = rewardPrefix(for: challenge) + (day.map { "day_\($0)_" } ?? "")
        return state.xpTransactions.filter { $0.achievementKey?.hasPrefix(prefix) == true }.reduce(0) { $0 + $1.amount }
    }

    public static func saveDay(_ day: ChallengeDay, in state: inout AppState, variant: Challenge75Variant = .hard, now: Date = Date()) throws {
        guard var challenge = state.challenge(for: variant) else { throw QuestEngineError("Add a challenge first.") }
        try save(day, in: &challenge, now: now)
        state.setChallenge(challenge, for: variant)
        reconcileRewards(in: &state, now: now)
    }

    public static func saveWeek(_ week: ChallengeWeek, in state: inout AppState, variant: Challenge75Variant = .hard, now: Date = Date()) throws {
        guard var challenge = state.challenge(for: variant) else { throw QuestEngineError("Add a challenge first.") }
        try save(week, in: &challenge, now: now)
        state.setChallenge(challenge, for: variant)
        reconcileRewards(in: &state, now: now)
    }

    /// Reconciles existing logs too, granting only missing rewards through the shared
    /// XP engine. These are achievement bonuses, not another award of focused minutes.
    @discardableResult
    public static func reconcileRewards(in state: inout AppState, now: Date = Date()) -> Int {
        let challenges = state.all75DayChallenges
        guard !challenges.isEmpty else { return 0 }
        let previousXP = state.avatar.totalCumulativeXP
        for challenge in challenges {
            let prefix = rewardPrefix(for: challenge)
            let through = min(challenge.duration, challenge.dayNumber(on: now))
            guard through >= 1 else { continue }
            for day in challenge.days where (1...through).contains(day.id) {
                if challenge.challengeVariant == .hard {
                    for metric in ChallengeMetric.dailyGoals where (metric.value(day) ?? -1) >= metric.target(in: challenge.goals) {
                        XPEngine.shared.awardAchievementXP(amount: goalXP,
                            achievementKey: prefix + "day_\(day.id)_\(metric.rawValue)",
                            title: "Challenge • Day \(day.id): \(metric.title)", in: &state)
                    }
                    if challenge.goalsCompleted(day) == 5 {
                        XPEngine.shared.awardAchievementXP(amount: fullDayBonusXP,
                            achievementKey: prefix + "day_\(day.id)_all_goals",
                            title: "Challenge • Day \(day.id): all five goals", in: &state)
                    }
                } else {
                    let completed = challenge.goalsCompleted(day) == 1
                    if completed {
                        let title = challenge.challengeVariant == .workout ? "Workout goal" : "Coding practice goal"
                        XPEngine.shared.awardAchievementXP(amount: goalXP,
                            achievementKey: prefix + "day_\(day.id)_goal",
                            title: "Challenge • Day \(day.id): \(title)", in: &state)
                    }
                }
                if ["Green", "Yellow", "Red"].contains(day.rating) {
                    XPEngine.shared.awardAchievementXP(amount: reflectionXP,
                        achievementKey: prefix + "day_\(day.id)_reflection",
                        title: "Challenge • Day \(day.id): daily reflection", in: &state)
                }
            }
            for week in challenge.weeks where (1...challenge.weekCount).contains(week.id) && (week.id - 1) * 7 < through {
                let hasReflection = [week.gymProgress, week.reflection, week.wentWell, week.improve].contains {
                    !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                }
                if hasReflection {
                    XPEngine.shared.awardAchievementXP(amount: weeklyReflectionXP,
                        achievementKey: prefix + "week_\(week.id)_reflection",
                        title: "Challenge • Week \(week.id): reflection", in: &state)
                }
            }
            let ratedDays = Set(challenge.days.filter {
                (1...through).contains($0.id) && ["Green", "Yellow", "Red"].contains($0.rating)
            }.map { $0.id }).count
            for milestone in milestones(for: challenge) where ratedDays >= milestone {
                XPEngine.shared.awardAchievementXP(amount: milestone == challenge.duration ? 500 : 100,
                    achievementKey: prefix + "milestone_\(milestone)",
                    title: "Challenge • \(milestone) rated days completed", in: &state)
            }
        }
        return state.avatar.totalCumulativeXP - previousXP
    }
}
