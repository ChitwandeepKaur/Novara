import Foundation

public struct WeeklyPlanEngineTests {
    public static func runAll() -> [String: Bool] {
        ["oneTaskPerHeading": parsing(),
         "datedImportsAndDuplicateProtection": imports(),
         "demoImportsIntoChosenWeekWithoutDuplicates": demo(),
         "onlySelectedDayIsScheduled": scheduling(),
         "weeklyBackupAndLegacyTasks": persistence(),
         "displayPunctuationMigration": copyMigration(),
         "recurrenceHonorsWeekdaysAndKeepsIndependentCompletion": recurringActivities(),
         "recurringEditsAndDeletionPreserveRecordedWork": recurringEdits(),
         "importsReuseMatchingRecurringOccurrence": linkedTopics(),
         "savedSchedulingPreferencesAffectTimeline": schedulingPreferences()]
    }
    private static let monday = Calendar.current.date(from: DateComponents(year: 2030, month: 1, day: 7))!

    private static func parsing() -> Bool {
        let text = """
        # Monday, January 7
        - [ ] **Python \u{2014} Collections and mutability (60 min)**
          - [ ] Nested practice (10 min)
        - [ ] DSA: Hashmaps (120 min core; 45\u{2013}90 min optional)
        ## Tuesday
        CLI: Setup (1.5 hours)
        ### Sunday
        Weekly review (30 minutes)
        """
        let result = WeeklyPlanEngine.parse(text)
        return result.items.count == 4 && result.items.map { $0.weekday } == [0,0,1,6] &&
            result.items.map { $0.minutes } == [60,120,90,30] && !result.items[1].optional && result.items[1].notes.contains("45-90") &&
            result.items[0].title == "Python: Collections and mutability" &&
            WeeklyPlanEngine.parse("Python (60 min)").items.isEmpty &&
            WeeklyPlanEngine.parse("Monday\nPython (900 min)").items.isEmpty &&
            WeeklyPlanEngine.parse("Monday\nDSA (120 min + optional)").items.first?.optional == false
    }
    private static func imports() -> Bool {
        var state = AppState()
        let existing = DailyQuest(name: "Existing main task")
        state.dailyQuests = [existing]
        let parsed = WeeklyPlanEngine.parse("Monday\nPython (60 min)\nTuesday\nDesign (90 min)")
        do {
            let added = try WeeklyPlanEngine.importItems(parsed.items, weekOf: monday, source: "Week 1", in: &state)
            let duplicate = try WeeklyPlanEngine.importItems(parsed.items, weekOf: monday, source: "Week 1 again", in: &state)
            let tuesday = Calendar.current.date(byAdding: .day, value: 1, to: monday)!
            return added == 2 && duplicate == 0 && state.dailyQuests.contains(existing) && state.weeklyPlans.count == 1 &&
                WeeklyPlanEngine.tasks(on: monday, in: state).filter { $0.nonNegotiableKey == nil }.map { $0.name } == ["Existing main task", "Python"] &&
                WeeklyPlanEngine.tasks(on: tuesday, in: state).filter { $0.nonNegotiableKey == nil }.map { $0.name } == ["Existing main task", "Design"]
        } catch { return false }
    }
    private static func demo() -> Bool {
        var state = AppState()
        guard state.dailyQuests.isEmpty && state.recurringTasks.isEmpty else { return false }
        let sample = WeeklyPlanEngine.parse(WeeklyPlanEngine.demoText)
        do {
            let count = try WeeklyPlanEngine.importItems(sample.items, weekOf: monday, source: "Demo", in: &state)
            let repeated = try WeeklyPlanEngine.importItems(sample.items, weekOf: monday, source: "Demo", in: &state)
            return sample.warnings.isEmpty && count == 10 && repeated == 0 && state.weeklyPlans.count == 1 &&
                state.weeklyPlans.first?.weekStart == monday && state.dailyQuests.contains { $0.isOptional == true } &&
                Set(state.dailyQuests.compactMap(\.plannedDate)).count == 7
        } catch { return false }
    }
    private static func scheduling() -> Bool {
        var state = AppState()
        let parsed = WeeklyPlanEngine.parse("Monday\nPython (60 min)\nTuesday\nDesign (90 min core; 45 min optional)")
        do {
            try WeeklyPlanEngine.importItems(parsed.items, weekOf: monday, source: "Test", in: &state)
            let tuesday = Calendar.current.date(byAdding: .day, value: 1, to: monday)!
            let mondayPlan = PlanningEngine.shared.generateSuggestedPlan(for: monday, availableHours: 8, in: state)
            let tuesdayPlan = PlanningEngine.shared.generateSuggestedPlan(for: tuesday, availableHours: 8, in: state)
            let mondayNames = mondayPlan.slots.filter { !$0.isBreak }.map { $0.title }
            let tuesdayNames = tuesdayPlan.slots.filter { !$0.isBreak }.map { $0.title }
            return mondayNames.contains("Python") && !mondayNames.contains("Design") &&
                tuesdayNames.contains("Design") && !tuesdayNames.contains("Python")
        } catch { return false }
    }
    private static func persistence() -> Bool {
        var state = AppState(recurringTasks: [rule()])
        WeeklyPlanEngine.ensureRecurringTasks(forWeek: monday, in: &state)
        do {
            let data = try JSONEncoder().encode(state)
            let restored = try JSONDecoder().decode(AppState.self, from: data)
            guard restored.weeklyPlans == state.weeklyPlans, restored.dailyQuests == state.dailyQuests, restored.recurringTasks == state.recurringTasks else { return false }
            var legacy = try JSONSerialization.jsonObject(with: data) as! [String: Any]
            legacy.removeValue(forKey: "weeklyPlans")
            legacy.removeValue(forKey: "recurringTasks")
            legacy.removeValue(forKey: "schedulingPreferences")
            var tasks = legacy["dailyQuests"] as! [[String: Any]]
            for index in tasks.indices {
                tasks[index].removeValue(forKey: "plannedDate")
                tasks[index].removeValue(forKey: "weeklyPlanID")
                tasks[index].removeValue(forKey: "isOptional")
            }
            legacy["dailyQuests"] = tasks
            let old = try JSONDecoder().decode(AppState.self, from: JSONSerialization.data(withJSONObject: legacy))
            return old.weeklyPlans.isEmpty && old.recurringTasks.isEmpty && old.schedulingPreferences == .init() && old.dailyQuests.allSatisfy { $0.plannedDate == nil && $0.isOptional == nil }
        } catch { return false }
    }
    private static func copyMigration() -> Bool {
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("weekly_copy_\(UUID()).json")
        let store = AppDataStore(customFileURL: url)
        store.state.dailyQuests.append(DailyQuest(name: "Python \u{2014} Collections"))
        guard store.state.dailyQuests[0].name == "Python: Collections" else { return false }
        store.saveImmediately()
        let restored = AppDataStore(customFileURL: url)
        try? FileManager.default.removeItem(at: url)
        let exampleURL = "https://example.test/topic\u{2014}one"
        return restored.state.dailyQuests[0].name == "Python: Collections" &&
            AscendText.clean("Notes \u{2014} " + exampleURL) == "Notes: " + exampleURL
    }
}

extension WeeklyPlanEngineTests {
    private static func rule() -> RecurringTask {
        RecurringTask(title: "Practice sketching", minutes: 35, weekdays: [0, 2],
                      outsideCore: true, startsOn: monday)
    }

    private static func recurringActivities() -> Bool {
        var state = AppState(recurringTasks: [rule()])
        let previous = Calendar.current.date(byAdding: .day, value: -7, to: monday)!
        WeeklyPlanEngine.ensureRecurringTasks(forWeek: previous, in: &state)
        guard state.dailyQuests.isEmpty else { return false }
        WeeklyPlanEngine.ensureRecurringTasks(forWeek: monday, in: &state)
        WeeklyPlanEngine.ensureRecurringTasks(forWeek: monday, in: &state)
        guard state.dailyQuests.count == 2 else { return false }
        state.dailyQuests[0].status = .completed
        state.dailyQuests[0].completedAt = monday
        let next = Calendar.current.date(byAdding: .day, value: 7, to: monday)!
        WeeklyPlanEngine.ensureRecurringTasks(forWeek: next, in: &state)
        let tuesday = Calendar.current.date(byAdding: .day, value: 1, to: monday)!
        let plan = PlanningEngine.shared.generateSuggestedPlan(for: next, in: state)
        return state.dailyQuests.count == 4 && state.dailyQuests[0].status == .completed &&
            WeeklyPlanEngine.tasks(on: tuesday, in: state).isEmpty &&
            WeeklyPlanEngine.tasks(on: next, in: state).allSatisfy { $0.status == .notStarted } &&
            plan.slots.first?.durationMinutes == 35 && plan.slots.first?.notes == "Outside core focus budget"
    }

    private static func recurringEdits() -> Bool {
        var draft = rule()
        var state = AppState(recurringTasks: [draft])
        WeeklyPlanEngine.ensureRecurringTasks(forWeek: monday, in: &state)
        guard let first = state.dailyQuests.first else { return false }
        state.focusSessions = [FocusSession(dailyQuestId: first.id, questTitle: first.name,
                                            startTime: monday, durationMinutes: 5)]
        draft.title = "Practice in ink"
        draft.weekdays = [0, 4]
        do {
            try WeeklyPlanEngine.saveRecurringTask(draft, in: &state, now: monday)
            WeeklyPlanEngine.ensureRecurringTasks(forWeek: monday, in: &state)
            let names = state.dailyQuests.map(\.name)
            guard names == [first.name, draft.title] else { return false }
            WeeklyPlanEngine.deleteRecurringTask(draft.id, in: &state, now: monday)
            WeeklyPlanEngine.ensureRecurringTasks(forWeek: monday, in: &state)
            return state.recurringTasks.isEmpty && state.dailyQuests == [first] && state.focusSessions.count == 1
        } catch { return false }
    }

    private static func linkedTopics() -> Bool {
        var state = AppState(recurringTasks: [rule()])
        let items = WeeklyPlanEngine.parse("Monday\nPractice sketching (20 min)").items
        do {
            let added = try WeeklyPlanEngine.importItems(items, weekOf: monday, source: "Test", in: &state)
            let repeated = try WeeklyPlanEngine.importItems(items, weekOf: monday, source: "Repeated", in: &state)
            let tasks = WeeklyPlanEngine.tasks(on: monday, in: state)
            return added == 0 && repeated == 0 && state.dailyQuests.count == 2 && state.weeklyPlans.count == 1 &&
                tasks.count == 1 && tasks.first?.estimatedDurationMinutes == 35 && tasks.first?.description == "20 min"
        } catch { return false }
    }

    private static func schedulingPreferences() -> Bool {
        var state = AppState(schedulingPreferences: .init(startHour: 14, startMinute: 30, focusHours: 3, breakMinutes: 15))
        state.dailyQuests = [DailyQuest(name: "Draft guide", estimatedDurationMinutes: 60)]
        let plan = PlanningEngine.shared.generateSuggestedPlan(for: monday, in: state)
        guard let start = plan.slots.first?.startTime else { return false }
        let time = Calendar.current.dateComponents([.hour, .minute], from: start)
        guard let encoded = try? JSONEncoder().encode(state),
              let decoded = try? JSONDecoder().decode(AppState.self, from: encoded) else { return false }
        return time.hour == 14 && time.minute == 30 && plan.availableWorkingHours == 3 &&
            plan.slots.last?.isBreak == true && plan.slots.last?.durationMinutes == 15 &&
            decoded.schedulingPreferences == state.schedulingPreferences
    }
}
