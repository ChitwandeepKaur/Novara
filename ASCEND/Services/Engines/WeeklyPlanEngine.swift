import Foundation

public enum WeeklyPlanEngine {
    public static let weekdays = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    public static let demoText = """
    ## Monday
    - Set up a field journal (30 min)
    - Sketch a map of an imaginary park (45 min)

    ## Tuesday
    - Read an introduction to cloud formations (35 min)
    - Practice describing the sky in five sentences (20 min)

    ## Wednesday
    - Draw three fictional leaf silhouettes (40 min)

    ## Thursday
    - Build a simple observation table (35 min)
    - Try an extra sketch (20 min optional)

    ## Friday
    - Compare two sample journal entries (30 min)

    ## Saturday
    - Draft a one-page guide to the imaginary park (60 min)

    ## Sunday
    - Review the journal and choose a topic for next week (25 min)
    """

    public static func monday(containing date: Date, calendar: Calendar = .current) -> Date {
        let offset = (calendar.component(.weekday, from: date) + 5) % 7
        return calendar.date(byAdding: .day, value: -offset, to: calendar.startOfDay(for: date))!
    }

    public static func parse(_ text: String) -> WeeklyPlanImport {
        var result = WeeklyPlanImport()
        var weekday: Int?
        let dayPattern = try! NSRegularExpression(pattern: "(?i)^(?:#{1,6}\\s*)?(?:day\\s+\\d+\\s*[:.-]\\s*)?(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\\b")
        let timePattern = try! NSRegularExpression(pattern: "(?i)([0-9]+(?:\\.[0-9]+)?)(?:\\s*-\\s*([0-9]+(?:\\.[0-9]+)?))?\\s*(min(?:ute)?s?|hours?|hrs?)\\b")
        for (index, raw) in text.components(separatedBy: .newlines).enumerated() {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let line = AscendText.clean(trimmed).replacingOccurrences(of: "\u{2013}", with: "-")
                .replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "")
            let range = NSRange(line.startIndex..., in: line)
            if let match = dayPattern.firstMatch(in: line, range: range), let dayRange = Range(match.range(at: 1), in: line) {
                weekday = weekdays.firstIndex { $0.lowercased() == line[dayRange].lowercased() }
                continue
            }
            // Nested practice checklists stay out of the main task list.
            if raw.hasPrefix("  ") || raw.hasPrefix("\t") { continue }
            let hasListMarker = line.range(of: "^(?:[-*]\\s+|\\d+[.)]\\s+)", options: .regularExpression) != nil
            guard let day = weekday else {
                if hasListMarker { result.warnings.append("Line \(index + 1): add a weekday heading before this task.") }
                continue
            }
            var title = line.replacingOccurrences(of: "^(?:[-*]\\s*(?:\\[[ xX]\\]\\s*)?|\\d+[.)]\\s*)", with: "", options: .regularExpression)
            title = title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { continue }

            var duration = 60
            var optional = false
            var external = false
            var notes = "Duration not specified. 60-minute estimate; adjust as needed."
            if let open = title.lastIndex(of: "("), title.hasSuffix(")") {
                let timing = String(title[title.index(after: open)..<title.index(before: title.endIndex)])
                let matches = timePattern.matches(in: timing, range: NSRange(timing.startIndex..., in: timing))
                if let match = matches.first {
                    guard let valueRange = Range(match.range(at: 1), in: timing),
                          let unitRange = Range(match.range(at: 3), in: timing),
                          let value = Double(timing[valueRange]) else { continue }
                    let unit = timing[unitRange].lowercased()
                    let minutes = (value * (unit.hasPrefix("h") ? 60 : 1)).rounded()
                    guard (5...720).contains(minutes) else {
                        result.warnings.append("Line \(index + 1): duration must be 5 to 720 minutes.")
                        continue
                    }
                    duration = Int(minutes)
                    let following = String(timing[Range(match.range, in: timing)!.upperBound...])
                    let clause = following.components(separatedBy: ";").first ?? following
                    optional = clause.lowercased().contains("optional") && !clause.lowercased().contains("core") && !clause.lowercased().contains("+ optional")
                    external = timing.lowercased().contains("outside")
                    notes = timing
                    title = String(title[..<open]).trimmingCharacters(in: .whitespacesAndNewlines)
                } else if !hasListMarker {
                    continue
                }
            } else if !hasListMarker {
                continue
            }
            guard !title.isEmpty else { continue }
            result.items.append(WeeklyPlanItem(weekday: day, title: title, minutes: duration,
                                               optional: optional, external: external, notes: notes))
        }
        if result.items.isEmpty { result.warnings.append("No task headings found. Use weekday headings followed by task list items. Durations are optional.") }
        return result
    }

    @discardableResult
    public static func importItems(_ items: [WeeklyPlanItem], weekOf date: Date, source: String,
                                   planID: UUID = UUID(), in state: inout AppState) throws -> Int {
        let selected = items.filter { $0.included }
        guard !selected.isEmpty, selected.allSatisfy({ (0...6).contains($0.weekday) && (5...720).contains($0.minutes) && !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            throw QuestEngineError("Choose at least one task with a title, a day, and a duration of 5 to 720 minutes.")
        }
        let start = monday(containing: date)
        ensureRecurringTasks(forWeek: start, in: &state)
        var ids: [UUID] = []
        var insertedCount = 0
        for item in selected {
            let planned = Calendar.current.date(byAdding: .day, value: item.weekday, to: start)!
            let title = AscendText.clean(item.title.trimmingCharacters(in: .whitespacesAndNewlines))
            let nextDay = Calendar.current.date(byAdding: .day, value: 1, to: planned)!
            let taskForDay = state.dailyQuests.firstIndex { quest in
                quest.status != .archived && quest.plannedDate.map {
                    Calendar.current.isDate($0, inSameDayAs: planned)
                } == true && AscendText.clean(quest.name).caseInsensitiveCompare(title) == .orderedSame
            }
            if let index = taskForDay {
                // A matching heading can add context to an occurrence without changing its template.
                if state.dailyQuests[index].nonNegotiableKey != nil,
                   state.dailyQuests[index].status == .notStarted,
                   state.dailyQuests[index].weeklyPlanID == nil {
                    state.dailyQuests[index].description = AscendText.clean(item.notes)
                    state.dailyQuests[index].weeklyPlanID = planID
                    ids.append(state.dailyQuests[index].id)
                }
                continue
            }
            let task = DailyQuest(name: title, description: AscendText.clean(item.notes),
                                  mainQuestId: QuestEngine.shared.activeMainQuest(in: state)?.id,
                                  category: .career, priority: item.optional ? .low : .high,
                                  estimatedDurationMinutes: item.minutes, deadline: nextDay.addingTimeInterval(-1),
                                  xpReward: item.minutes, plannedDate: planned, weeklyPlanID: planID,
                                  isOptional: item.optional, isExternalCommitment: item.external)
            state.dailyQuests.append(task)
            ids.append(task.id)
            insertedCount += 1
        }
        if !ids.isEmpty {
            state.weeklyPlans.append(ImportedWeeklyPlan(id: planID, weekStart: start, sourceName: AscendText.clean(source), taskIDs: ids, importedAt: Date()))
        }
        return insertedCount
    }

    public static func tasks(on date: Date, in state: AppState) -> [DailyQuest] {
        state.dailyQuests.filter { quest in
            quest.status != .archived && (quest.plannedDate.map { Calendar.current.isDate($0, inSameDayAs: date) } ?? true)
        }
    }
}

extension WeeklyPlanEngine {
    /// Materialize one dated occurrence per template and day, preserving existing records.
    public static func ensureRecurringTasks(forWeek date: Date, in state: inout AppState,
                                            calendar: Calendar = .current) {
        let start = monday(containing: date, calendar: calendar)
        for offset in weekdays.indices {
            guard let planned = calendar.date(byAdding: .day, value: offset, to: start),
                  let nextDay = calendar.date(byAdding: .day, value: 1, to: planned) else { continue }
            let dated = state.dailyQuests.filter {
                $0.plannedDate.map { calendar.isDate($0, inSameDayAs: planned) } == true
            }
            for rule in state.recurringTasks where rule.weekdays.contains(offset) &&
                planned >= calendar.startOfDay(for: rule.startsOn) {
                let key = rule.id.uuidString
                guard !dated.contains(where: { $0.nonNegotiableKey == key }) else { continue }
                let title = AscendText.clean(rule.title)
                if let index = state.dailyQuests.firstIndex(where: { task in
                    task.status == .notStarted && task.completedAt == nil && task.miniQuestId == nil &&
                        task.nonNegotiableKey == nil && task.name.caseInsensitiveCompare(title) == .orderedSame &&
                        task.plannedDate.map { calendar.isDate($0, inSameDayAs: planned) } == true
                }) {
                    state.dailyQuests[index].nonNegotiableKey = key
                    apply(rule, to: &state.dailyQuests[index])
                } else {
                    state.dailyQuests.append(DailyQuest(name: title, category: .career, priority: .critical,
                        estimatedDurationMinutes: rule.minutes, deadline: nextDay.addingTimeInterval(-1),
                        xpReward: rule.minutes, plannedDate: planned, isExternalCommitment: rule.outsideCore,
                        nonNegotiableKey: key))
                }
            }
        }
    }

    /// Update unstarted occurrences from today forward. Completed and active work stays in history.
    public static func saveRecurringTask(_ rule: RecurringTask, in state: inout AppState,
                                         now: Date = Date()) throws {
        var rule = rule
        rule.title = AscendText.clean(rule.title.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !rule.title.isEmpty, (5...720).contains(rule.minutes), !rule.weekdays.isEmpty,
              rule.weekdays.isSubset(of: Set(weekdays.indices)),
              !state.recurringTasks.contains(where: {
                  $0.id != rule.id && $0.title.caseInsensitiveCompare(rule.title) == .orderedSame
              }) else {
            throw QuestEngineError("Enter a unique title, a duration of 5 to 720 minutes, and at least one weekday.")
        }
        state.recurringTasks.removeAll { $0.id == rule.id }
        state.recurringTasks.append(rule)
        updateOccurrences(for: rule.id, with: rule, in: &state, now: now)
    }

    public static func deleteRecurringTask(_ id: UUID, in state: inout AppState, now: Date = Date()) {
        state.recurringTasks.removeAll { $0.id == id }
        updateOccurrences(for: id, with: nil, in: &state, now: now)
    }

    private static func apply(_ rule: RecurringTask, to task: inout DailyQuest) {
        task.name = rule.title
        task.estimatedDurationMinutes = rule.minutes
        task.xpReward = rule.minutes
        task.isExternalCommitment = rule.outsideCore
        task.isOptional = false
        task.priority = .critical
    }

    private static func updateOccurrences(for id: UUID, with rule: RecurringTask?, in state: inout AppState, now: Date) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let recordedWork = Set(state.focusSessions.compactMap(\.dailyQuestId) + state.xpTransactions.compactMap(\.sourceQuestId))
        var changed = Set<UUID>()
        var removed = Set<UUID>()
        for index in state.dailyQuests.indices {
            let task = state.dailyQuests[index]
            guard task.nonNegotiableKey == id.uuidString, task.status == .notStarted, task.completedAt == nil,
                  !recordedWork.contains(task.id), state.activeFocusSession?.dailyQuestId != task.id,
                  let date = task.plannedDate, date >= today else { continue }
            changed.insert(task.id)
            let offset = (calendar.component(.weekday, from: date) + 5) % 7
            if let rule, calendar.startOfDay(for: date) >= calendar.startOfDay(for: rule.startsOn),
               rule.weekdays.contains(offset) {
                apply(rule, to: &state.dailyQuests[index])
            } else if task.weeklyPlanID != nil {
                state.dailyQuests[index].nonNegotiableKey = nil
            } else {
                removed.insert(task.id)
            }
        }
        state.dailyQuests.removeAll { removed.contains($0.id) }
        state.dailyPlan.slots.removeAll { $0.dailyQuestId.map { changed.contains($0) } == true }
        if state.dailyPlan.pendingReplanProposal?.proposedSlots.contains(where: {
            $0.dailyQuestId.map { changed.contains($0) } == true
        }) == true {
            state.dailyPlan.pendingReplanProposal = nil
        }
    }
}
