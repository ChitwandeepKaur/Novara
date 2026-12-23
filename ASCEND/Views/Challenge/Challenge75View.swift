import SwiftUI
import Charts

struct Challenge75View: View {
    @ObservedObject var store: AppDataStore
    @State private var configurationDraft: Challenge75?
    @State private var page = "Dashboard"
    @State private var selectedVariant: Challenge75Variant = .hard
    @State private var selectedDay = 1
    @State private var selectedWeek = 1
    @State private var editingDay: ChallengeDay?
    @State private var editingWeek: ChallengeWeek?
    @Environment(\.scenePhase) private var scenePhase
    private let pages = ["Dashboard", "Daily", "Weekly", "Trends"]

    var body: some View {
        NavigationStack {
            ZStack {
                AscendTheme.backgroundDark.ignoresSafeArea()
                ParticleFieldView(particleCount: 18)
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Picker("Challenge variant", selection: $selectedVariant) {
                            ForEach(Challenge75Variant.allCases) { variant in Text(variant.title).tag(variant) }
                        }.pickerStyle(.menu)
                        if let challenge = store.state.challenge(for: selectedVariant) {
                            Picker("Challenge section", selection: $page) {
                                ForEach(pages, id: \.self) { Text($0) }
                            }.pickerStyle(.segmented)
                            switch page {
                            case "Daily": daily(challenge)
                            case "Weekly": weekly(challenge)
                            case "Trends": ChallengeTrendsView(challenge: challenge)
                            default: dashboard(challenge)
                            }
                        } else {
                            setup
                        }
                        Text("Consistency over perfection: one off day never restarts the challenge.")
                            .font(.footnote).foregroundColor(AscendTheme.textSecondary)

                    }
                    .padding().padding(.bottom, 85)
                }
            }
            .navigationTitle("Challenges")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { selectToday(); promptForCheckIn() }
            .onChange(of: page) { _, _ in promptForCheckIn() }
            .onChange(of: selectedVariant) { _, _ in selectToday(); promptForCheckIn() }
            .onChange(of: scenePhase) { _, phase in if phase == .active { selectToday() } }
            .sheet(isPresented: Binding(
                get: { configurationDraft != nil },
                set: { if !$0 { configurationDraft = nil } }
            ), onDismiss: { selectToday() }) {
                if let configurationDraft {
                    ChallengeSettingsEditor(store: store, challenge: configurationDraft)
                }
            }
            .toolbar {
                if let challenge = store.state.challenge(for: selectedVariant) {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Settings", systemImage: "gearshape") { configurationDraft = challenge }
                    }
                }
            }
            .sheet(item: $editingDay) { ChallengeDayEditor(store: store, entry: $0, variant: selectedVariant) }
            .sheet(item: $editingWeek) { ChallengeWeekEditor(store: store, entry: $0, variant: selectedVariant) }
        }
    }

    private func selectToday() {
        var updated = store.state
        if ChallengeEngine.reconcileRewards(in: &updated) > 0 { store.state = updated }
        guard let challenge = store.state.challenge(for: selectedVariant) else { return }
        selectedDay = min(challenge.duration, max(1, challenge.dayNumber()))
        selectedWeek = (selectedDay - 1) / 7 + 1
    }

    private func promptForCheckIn() {
        guard let challenge = store.state.challenge(for: selectedVariant) else { return }
        let weekday = Calendar.current.component(.weekday, from: Date())
        guard weekday == challenge.checkInWeekday else { return }
        let day = challenge.dayNumber()
        guard (1...challenge.duration).contains(day) else { return }
        let weekNumber = (day - 1) / 7 + 1
        guard challenge.week(weekNumber).studyHoursReviewed != true else { return }
        selectedWeek = weekNumber
        editingWeek = challenge.week(weekNumber)
    }

    private var setup: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                ElementalEmblem().frame(height: 100)
                Text(selectedVariant.title).font(.system(size: 28, design: .serif))
                Text(setupDescription)
                    .font(.subheadline).foregroundColor(AscendTheme.textSecondary)
                GlowingButton(title: "Configure challenge", icon: "slider.horizontal.3") {
                    configurationDraft = Challenge75(variant: selectedVariant)
                }
            }.foregroundColor(AscendTheme.textPrimary)
        }
    }

    private var setupDescription: String {
        switch selectedVariant {
        case .hard: return "Track learning, steps, movement, hydration, and sleep with daily targets and weekly check-ins."
        case .workout: return "Choose a daily target for exercise minutes."
        case .dsa: return "Choose how many coding questions to practice each day."
        }
    }

    private func dashboard(_ challenge: Challenge75) -> some View {
        let day = min(challenge.duration, max(0, challenge.dayNumber()))
        let logged = Set(challenge.days.filter {
            $0.id >= 1 && $0.id <= day && challenge.countsAsComplete($0)
        }.map(\.id)).count
        return VStack(alignment: .leading, spacing: 18) {
            GlassCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("\(challenge.challengeVariant.title): Day \(day) of \(challenge.duration)").font(.system(size: 25, design: .serif))
                    Text("\(challenge.startDate.formatted(date: .abbreviated, time: .omitted)) – \(challenge.date(for: challenge.duration).formatted(date: .abbreviated, time: .omitted))").font(.caption)
                    Text("\(logged) days completed • \(challenge.duration - logged) remaining • \(Int(Double(logged) / Double(challenge.duration) * 100))%")
                    ProgressView(value: Double(logged), total: Double(challenge.duration)).tint(AscendTheme.electricBlue)
                    Text(selectedVariant == .hard ? "A day counts as complete when you give it a Green, Yellow, or Red rating." : "A day counts as complete when you meet its daily goal.").font(.caption)
                }.foregroundColor(AscendTheme.textPrimary)
            }
            ChallengeDailyPanel(store: store, variant: selectedVariant)
            ChallengeXPCard(store: store, variant: selectedVariant)
            if selectedVariant == .hard {
                SectionHeader(title: "Overall performance", icon: "chart.bar")
                ChallengeSummaryRows(days: challenge.days, goals: challenge.goals)
                SectionHeader(title: "Current / longest streak", icon: "flame")
                GlassCard {
                    VStack(spacing: 12) {
                        ForEach(ChallengeMetric.allCases) { metric in
                            let streak = ChallengeEngine.streak(metric, in: challenge, through: day)
                            stat(metric.title, "\(streak.current) / \(streak.longest)")
                        }
                    }
                }
                SectionHeader(title: "Personal bests", icon: "trophy")
                GlassCard {
                    VStack(spacing: 12) {
                        stat("Highest learning hours", number(challenge.days.compactMap { $0.learningHours }.max()))
                        stat("Highest step count", number(challenge.days.compactMap { $0.steps }.max()))
                        ForEach([ChallengeMetric.learning, .steps, .movement, .green]) { metric in
                            stat("Longest \(metric.title.lowercased()) streak", "\(ChallengeEngine.streak(metric, in: challenge, through: day).longest)")
                        }
                    }
                }
                SectionHeader(title: "Recent trends", subtitle: "Last 7 calendar days vs previous 7", icon: "arrow.up.right")
                GlassCard {
                    VStack(spacing: 12) {
                        ForEach([ChallengeMetric.learning, .steps, .water, .sleep]) { metric in
                            let change = ChallengeEngine.trend(metric, in: challenge, day: day)
                            stat(metric.title, day < 14 ? "Need 14 days" : change.map { "\($0 >= 0 ? "↑" : "↓") \(number(abs($0)))" } ?? "No data")
                        }
                    }
                }
                SectionHeader(title: "Milestones", subtitle: "Calendar milestones, as in the tracker", icon: "flag")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 90))], spacing: 10) {
                    ForEach(ChallengeEngine.milestones(for: challenge), id: \.self) { milestone in
                        Label("Day \(milestone)", systemImage: day >= milestone ? "checkmark.seal.fill" : "seal")
                            .font(.caption).foregroundColor(day >= milestone ? AscendTheme.metallicGold : AscendTheme.textSecondary)
                            .padding(10).background(AscendTheme.cardBackground, in: RoundedRectangle(cornerRadius: 12))
                    }
                }
            } else {
                let completed = logged
                SectionHeader(title: "Daily goal streak", icon: "flame")
                stat("Days the target was met", "\(completed) / \(challenge.duration)")
            }
        }
    }

    private func daily(_ challenge: Challenge75) -> some View {
        let entry = challenge.entry(selectedDay)
        return VStack(alignment: .leading, spacing: 16) {
            Picker("Day", selection: $selectedDay) {
                ForEach(1...challenge.duration, id: \.self) { day in
                    Text("Day \(day) • \(challenge.date(for: day).formatted(date: .abbreviated, time: .omitted))").tag(day)
                }
            }
            Text("Week \((selectedDay - 1) / 7 + 1)").foregroundColor(AscendTheme.textSecondary)
            ChallengeGoalRows(entry: entry, challenge: challenge)
            Text("Character XP earned for this day: \(ChallengeEngine.earnedXP(in: store.state, day: selectedDay, variant: selectedVariant))")
                .font(.subheadline).foregroundColor(AscendTheme.metallicGold)
            GlassCard {
                VStack(spacing: 12) {
                    stat("Calories (optional)", number(entry.calories))
                    stat("Nutrition", entry.nutrition.isEmpty ? "Not logged" : entry.nutrition)
                    stat("Treat meal", entry.treatMeal.map { $0 ? "Yes" : "No" } ?? "Not logged")
                    stat("Overall day rating", entry.rating.isEmpty ? "Not rated" : entry.rating)
                    stat("Daily goals completed", challenge.goalsCompleted(entry).map { "\($0)/\(selectedVariant == .hard ? 5 : 1)" } ?? "Not logged")
                    if !entry.notes.isEmpty { Text(entry.notes).frame(maxWidth: .infinity, alignment: .leading) }
                }.foregroundColor(AscendTheme.textPrimary)
            }
            if selectedDay <= challenge.dayNumber() {
                GlowingButton(title: "Log / edit day", icon: "square.and.pencil") { editingDay = entry }
            } else {
                Text("This day hasn't started yet.").foregroundColor(AscendTheme.textSecondary)
            }
        }
    }

    private func weekly(_ challenge: Challenge75) -> some View {
        let week = challenge.week(selectedWeek)
        let first = (selectedWeek - 1) * 7 + 1
        let last = min(challenge.duration, first + 6)
        return VStack(alignment: .leading, spacing: 16) {
            Picker("Week", selection: $selectedWeek) {
                ForEach(1...challenge.weekCount, id: \.self) { Text("Week \($0)").tag($0) }
            }
            Text("\(challenge.date(for: first).formatted(date: .abbreviated, time: .omitted)) – \(challenge.date(for: last).formatted(date: .abbreviated, time: .omitted))")
                .font(.caption).foregroundColor(AscendTheme.textSecondary)
            if selectedVariant == .hard { ChallengeSummaryRows(days: challenge.days.filter { (first...last).contains($0.id) }, goals: challenge.goals) }
            weeklyStudyAllowance(week, number: selectedWeek, challenge: challenge)
            GlassCard {
                VStack(spacing: 12) {
                    stat("Weight (kg)", number(week.weight))
                    stat("Waist (in)", number(week.waist))
                    stat("Chest (in)", number(week.chest))
                    stat("Arm (in)", number(week.arm))
                    stat("Leg (in)", number(week.leg))
                    reflection("Gym progress / personal bests", week.gymProgress)
                    reflection("Weekly reflection", week.reflection)
                    reflection("What went well", week.wentWell)
                    reflection("What needs improvement", week.improve)
                }
            }
            if first <= challenge.dayNumber() {
                GlowingButton(title: "Weekly check-in", icon: "square.and.pencil") { editingWeek = week }
            }
        }
    }

    private func weeklyStudyAllowance(_ week: ChallengeWeek, number weekNumber: Int, challenge: Challenge75) -> some View {
        let hours = ChallengeEngine.studyHours(for: weekNumber, in: store.state, fallback: challenge)
        let budget = Decimal(hours) * Decimal(challenge.studyRewardRate)
        return GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                Label("Weekly study total", systemImage: "clock")
                    .font(.headline).foregroundColor(AscendTheme.metallicGold)
                Text("\(number(hours)) study hours")
                if challenge.studyRewardRate > 0 {
                    Text("Study reward: \(budget.formatted(.number.precision(.fractionLength(0...2))))")
                }
                Text(week.studyHoursReviewed == true ? "Weekly study total reviewed." : "Calculated from daily logs. Review or enter your total in Weekly check-in.")
                    .font(.caption).foregroundColor(AscendTheme.textSecondary)
            }.frame(maxWidth: .infinity, alignment: .leading)
                .foregroundColor(AscendTheme.textPrimary)
        }
    }

    private func reflection(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundColor(AscendTheme.cyberCyan)
            Text(value.isEmpty ? "Not logged" : value).font(.subheadline).foregroundColor(AscendTheme.textSecondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

private func number(_ value: Double?) -> String {
    value.map { $0.formatted(.number.precision(.fractionLength(0...2))) } ?? "Not logged"
}

private func stat(_ title: String, _ value: String) -> some View {
    HStack(alignment: .firstTextBaseline) {
        Text(title).foregroundColor(AscendTheme.textSecondary)
        Spacer(minLength: 12)
        Text(value).foregroundColor(AscendTheme.textPrimary).multilineTextAlignment(.trailing)
    }.font(.subheadline)
}

private struct ChallengeSummaryRows: View {
    let days: [ChallengeDay]
    let goals: ChallengeGoals
    var body: some View {
        GlassCard {
            VStack(spacing: 12) {
                ForEach(ChallengeEngine.summary(days, goals: goals), id: \.0) { item in stat(item.0, number(item.1)) }
            }
        }
    }
}

struct ChallengeDailyPanel: View {
    @ObservedObject var store: AppDataStore
    var variant: Challenge75Variant = .hard
    @State private var editing: ChallengeDay?
    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { timeline in
            let today = timeline.date
            if let challenge = store.state.challenge(for: variant), (1...challenge.duration).contains(challenge.dayNumber(on: today)) {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Challenge goals", subtitle: "Day \(challenge.dayNumber(on: today)) • Shared with your challenge tracker", icon: "calendar.badge.checkmark")
                    ChallengeGoalRows(entry: challenge.entry(challenge.dayNumber(on: today)), challenge: challenge)
                    Button {
                        editing = challenge.entry(challenge.dayNumber(on: Date()))
                    } label: {
                        Label("Log goals, nutrition, calories & reflection", systemImage: "square.and.pencil")
                            .font(.subheadline).foregroundColor(AscendTheme.cyberCyan)
                    }
                    Text("Record actual totals here. Learning and movement can include work you already do for your Main Quest.")
                        .font(.caption).foregroundColor(AscendTheme.textSecondary)
                }
            }
        }
        .sheet(item: $editing) { ChallengeDayEditor(store: store, entry: $0, variant: variant) }
    }
}

private struct ChallengeGoalRows: View {
    let entry: ChallengeDay
    let challenge: Challenge75
    private var variant: Challenge75Variant { challenge.challengeVariant }
    var body: some View {
        GlassCard {
            VStack(spacing: 14) {
                if variant == .workout {
                    Label("Workout / exercise: \(number(entry.workoutMinutes)) minutes (goal \(number(challenge.goals.workoutMinutes)))", systemImage: challenge.goalsCompleted(entry) == 1 ? "checkmark.circle.fill" : "circle")
                        .foregroundColor(AscendTheme.textPrimary)
                } else if variant == .dsa {
                    Label("Coding questions: \(entry.leetcodeQuestions.map(String.init) ?? "Not logged") (goal \(challenge.goals.practiceQuestions))", systemImage: challenge.goalsCompleted(entry) == 1 ? "checkmark.circle.fill" : "circle")
                        .foregroundColor(AscendTheme.textPrimary)
                } else {
                ForEach(ChallengeMetric.dailyGoals) { metric in
                    HStack {
                        let value = metric.value(entry)
                        let target = metric.target(in: challenge.goals)
                        Image(systemName: (value ?? -1) >= target ? "checkmark.circle.fill" : "circle")
                            .foregroundColor((value ?? -1) >= target ? AscendTheme.emeraldRecovery : AscendTheme.textTertiary)
                            .accessibilityLabel((value ?? -1) >= target ? "Completed" : "Pending")
                        Text("\(metric.title) · goal \(number(target))").foregroundColor(AscendTheme.textPrimary)
                        Spacer()
                        Text(number(value))
                            .foregroundColor(AscendTheme.cyberCyan)
                    }.font(.subheadline)
                }
                }
            }
        }
    }
}

struct ChallengeDayEditor: View {
    @ObservedObject var store: AppDataStore
    @Environment(\.dismiss) private var dismiss
    @State var entry: ChallengeDay
    var variant: Challenge75Variant = .hard
    @State private var error: String?
    private var goals: ChallengeGoals { store.state.challenge(for: variant)?.goals ?? .init() }
    private var movementMinutes: Binding<Double?> {
        Binding(get: { ChallengeMetric.movement.value(entry) }, set: {
            entry.workoutMinutes = $0
            entry.movement = nil
        })
    }
    var body: some View {
        NavigationStack {
            Form {
                if variant == .workout {
                    Section("Daily workout goal") {
                        numeric("Workout minutes (goal \(number(goals.workoutMinutes)))", $entry.workoutMinutes)
                    }
                } else if variant == .dsa {
                    Section("Daily DSA goal") {
                        Stepper("Coding questions: \(entry.leetcodeQuestions ?? 0)", value: Binding(get: { entry.leetcodeQuestions ?? 0 }, set: { entry.leetcodeQuestions = $0 }), in: 0...100)
                        Text("Daily target: \(goals.practiceQuestions) questions.").font(.caption)
                    }
                } else { Section("Five daily goals") {
                    numeric("Learning hours (goal \(number(goals.learningHours)))", $entry.learningHours)
                    numeric("Steps (goal \(number(goals.steps)))", $entry.steps)
                    numeric("Movement minutes (goal \(number(goals.movementMinutes)))", movementMinutes)
                    numeric("Water litres (goal \(number(goals.waterLitres)))", $entry.water)
                    numeric("Sleep hours (goal \(number(goals.sleepHours)))", $entry.sleep)
                } }
                if variant == .hard && (loggedMinutes(.career) > 0 || loggedMinutes(.fitness) > 0) {
                    Section("Reuse your logged focus sessions") {
                        if loggedMinutes(.career) > 0 {
                            Button("Use logged career focus time (\(number(Double(loggedMinutes(.career)) / 60)) hrs)") {
                                entry.learningHours = min(24, Double(loggedMinutes(.career)) / 60)
                            }
                        }
                        if loggedMinutes(.fitness) > 0 {
                            Button("Use logged fitness focus time for movement") {
                                movementMinutes.wrappedValue = Double(min(1440, loggedMinutes(.fitness)))
                            }
                        }
                        Text("Uses sessions linked to Career or Fitness tasks on this date. Focused minutes are not awarded again; newly met challenge goals can earn their one-time bonuses.").font(.caption)
                    }
                }
                Section("Nutrition & optional calories") {
                    numeric("Calories (optional)", $entry.calories)
                    Picker("Nutrition status", selection: $entry.nutrition) {
                        ForEach(["", "On Track", "Mostly On Track", "Off Track"], id: \.self) {
                            Text($0.isEmpty ? "Not logged" : $0).tag($0)
                        }
                    }
                    choice("Treat meal", $entry.treatMeal)
                }
                Section("Daily reflection") {
                    Picker("Overall day rating", selection: $entry.rating) {
                        ForEach(["", "Green", "Yellow", "Red"], id: \.self) {
                            Text($0.isEmpty ? "Not rated" : $0).tag($0)
                        }
                    }
                    TextField("Notes", text: $entry.notes, axis: .vertical).lineLimit(3...8)
                }
                Section {
                    Text("Goals completed: \(entry.goalsCompleted(for: variant, goals: goals).map { "\($0)/\(variant == .hard ? 5 : 1)" } ?? "Not logged")")
                    Text(variant == .hard ? "Earn 10 character XP per goal, 15 extra for all five, and 10 XP for a daily rating." : "Earn 10 character XP for the daily target and 10 XP for a daily rating.")
                        .font(.caption)
                    Text("Blank values are excluded from averages; zero and No count as recorded values. Ratings are your choice and never reset the challenge.")
                        .font(.caption)
                }
            }
            .navigationTitle("Day \(entry.id)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            var updated = store.state
                            try ChallengeEngine.saveDay(entry, in: &updated, variant: variant)
                            store.state = updated
                            store.saveImmediately()
                            dismiss()
                        } catch { self.error = error.localizedDescription }
                    }
                }
            }
            .alert("Check your entry", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
        }
    }
    private func loggedMinutes(_ category: QuestCategory) -> Int {
        guard let challenge = store.state.challenge(for: variant) else { return 0 }
        let date = challenge.date(for: entry.id)
        let questIDs = Set(store.state.dailyQuests.filter { $0.category == category }.map { $0.id })
        return store.state.focusSessions.filter { session in
            Calendar.current.isDate(session.startTime, inSameDayAs: date) && session.dailyQuestId.map { questIDs.contains($0) } == true
        }.reduce(0) { $0 + $1.durationMinutes }
    }

}

private func numeric(_ title: String, _ value: Binding<Double?>) -> some View {
    HStack {
        Text(title)
        Spacer()
        TextField("Not logged", value: value, format: .number)
            .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
            .frame(maxWidth: 100).accessibilityLabel(title)
    }
}

private func choice(_ title: String, _ value: Binding<Bool?>) -> some View {
    Picker(title, selection: Binding<String>(
        get: { value.wrappedValue.map { $0 ? "Yes" : "No" } ?? "" },
        set: { value.wrappedValue = $0.isEmpty ? nil : $0 == "Yes" }
    )) {
        Text("Not logged").tag("")
        Text("Yes").tag("Yes")
        Text("No").tag("No")
    }
}

struct ChallengeWeekEditor: View {
    @ObservedObject var store: AppDataStore
    @Environment(\.dismiss) private var dismiss
    @State var entry: ChallengeWeek
    var variant: Challenge75Variant = .hard
    @State private var error: String?
    var body: some View {
        NavigationStack {
            Form {
                if variant == .hard { Section("Body measurements") {
                    numeric("Weight (kg)", $entry.weight)
                    numeric("Waist (in)", $entry.waist)
                    numeric("Chest (in)", $entry.chest)
                    numeric("Arm (in)", $entry.arm)
                    numeric("Leg (in)", $entry.leg)
                } }
                Section("Weekly reflection") {
                    TextField("Gym progress / personal bests", text: $entry.gymProgress, axis: .vertical)
                    TextField("Weekly reflection", text: $entry.reflection, axis: .vertical)
                    TextField("What went well", text: $entry.wentWell, axis: .vertical)
                    TextField("What needs improvement", text: $entry.improve, axis: .vertical)
                }
                Section("Study hours") {
                    let selected = store.state.challenge(for: variant)
                    let logged = selected.map { ChallengeEngine.studyHours(for: entry.id, in: store.state, fallback: $0) } ?? 0
                    Text("Daily learning-hour logs total \(logged.formatted(.number.precision(.fractionLength(0...2)))) hours this week.")
                    numeric("Your final study hours (optional override)", $entry.studyHoursOverride)
                    Text("Leave the override blank to use daily logs. Saving confirms the weekly total.").font(.caption)
                }
                Section { Text("Weekly averages, movement days, treat meals, ratings, and goal completion are calculated from your daily logs.").font(.caption) }
            }
            .navigationTitle("Week \(entry.id) check-in")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            var updated = store.state
                            entry.studyHoursReviewed = true
                            try ChallengeEngine.saveWeek(entry, in: &updated, variant: variant)
                            store.state = updated
                            store.saveImmediately()
                            dismiss()
                        } catch { self.error = error.localizedDescription }
                    }
                }
            }
            .alert("Check your entry", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
        }
    }
}

private struct ChallengeTrendsView: View {
    let challenge: Challenge75
    @State private var bodyMetric = "Weight (kg)"
    private var end: Int { min(challenge.duration, max(1, challenge.dayNumber())) }
    private let bodyMetrics = ["Weight (kg)", "Waist (in)", "Chest (in)", "Arm (in)", "Leg (in)"]
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            SectionHeader(title: "Progress & trends", subtitle: "Daily totals, 7-day averages, and targets", icon: "chart.xyaxis.line")
            if challenge.challengeVariant == .hard {
                ForEach([ChallengeMetric.learning, .steps, .movement, .water, .sleep]) { metric in
                    ChallengeMetricChart(challenge: challenge, metric: metric, end: end)
                }
            }
            GlassCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Daily goal completion").font(.headline).foregroundColor(AscendTheme.textPrimary)
                    Chart(challenge.days.sorted { $0.id < $1.id }) { day in
                        if let completion = challenge.completion(day) {
                            BarMark(x: .value("Day", day.id), y: .value("Completion %", completion * 100))
                                .foregroundStyle(AscendTheme.electricBlue)
                        }
                    }.chartYScale(domain: 0...100).chartXScale(domain: 1...max(2, challenge.duration))
                        .chartXAxisLabel("Challenge day").frame(height: 170)
                    if challenge.days.allSatisfy({ challenge.completion($0) == nil }) { Text("Log daily goals to see this chart.").font(.caption) }
                }
            }
            GlassCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Daily rating breakdown").font(.headline).foregroundColor(AscendTheme.textPrimary)
                    Chart(["Green", "Yellow", "Red"], id: \.self) { rating in
                        BarMark(x: .value("Rating", rating), y: .value("Days", challenge.days.filter { $0.rating == rating }.count))
                            .foregroundStyle(rating == "Green" ? AscendTheme.emeraldRecovery : rating == "Yellow" ? AscendTheme.metallicGold : AscendTheme.energeticCoral)
                    }.frame(height: 150)
                }
            }
            GlassCard {
                let count = Set(challenge.days.filter { (1...end).contains($0.id) && challenge.countsAsComplete($0) }.map(\.id)).count
                VStack(alignment: .leading, spacing: 12) {
                    Text("Challenge completion").font(.headline).foregroundColor(AscendTheme.textPrimary)
                    Chart {
                        SectorMark(angle: .value("Completed", count), innerRadius: .ratio(0.7))
                            .foregroundStyle(AscendTheme.electricBlue)
                        SectorMark(angle: .value("Remaining", challenge.duration - count), innerRadius: .ratio(0.7))
                            .foregroundStyle(AscendTheme.deepViolet.opacity(0.25))
                    }.frame(height: 160)
                    Text("\(count) days completed • \(challenge.duration - count) remaining").font(.caption)
                }
            }
            GlassCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Weekly body measurement trend").font(.headline).foregroundColor(AscendTheme.textPrimary)
                    Picker("Measurement", selection: $bodyMetric) { ForEach(bodyMetrics, id: \.self) { Text($0).tag($0) } }
                    Chart(challenge.weeks.sorted { $0.id < $1.id }) { week in
                        if let value = bodyValue(week) {
                            LineMark(x: .value("Week", week.id), y: .value(bodyMetric, value))
                                .foregroundStyle(AscendTheme.electricBlue).symbol(.circle)
                        }
                    }.chartXScale(domain: 1...max(2, challenge.weekCount)).chartXAxisLabel("Challenge week").frame(height: 180)
                    if challenge.weeks.allSatisfy({ bodyValue($0) == nil }) { Text("Add a weekly check-in to see measurements here.").font(.caption) }
                }
            }
        }.foregroundColor(AscendTheme.textSecondary)
    }
    private func bodyValue(_ week: ChallengeWeek) -> Double? {
        switch bodyMetric {
        case "Weight (kg)": return week.weight
        case "Waist (in)": return week.waist
        case "Chest (in)": return week.chest
        case "Arm (in)": return week.arm
        default: return week.leg
        }
    }
}

private struct ChallengeMetricChart: View {
    let challenge: Challenge75
    let metric: ChallengeMetric
    let end: Int
    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(metric.title).font(.headline).foregroundColor(AscendTheme.textPrimary)
                Chart {
                    ForEach(1...end, id: \.self) { day in
                        if let value = metric.value(challenge.entry(day)) {
                            LineMark(x: .value("Day", day), y: .value("Value", value), series: .value("Series", "Daily"))
                                .foregroundStyle(by: .value("Series", "Daily")).symbol(.circle)
                        }
                        if let rolling = ChallengeEngine.rollingAverage(metric, in: challenge, day: day) {
                            LineMark(x: .value("Day", day), y: .value("Value", rolling), series: .value("Series", "7-day average"))
                                .foregroundStyle(by: .value("Series", "7-day average"))
                        }
                    }
                    RuleMark(y: .value("Target", metric.target(in: challenge.goals)))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [5, 4])).foregroundStyle(AscendTheme.metallicGold)
                }
                .chartForegroundStyleScale(["Daily": AscendTheme.electricBlue, "7-day average": AscendTheme.deepViolet])
                .chartXScale(domain: 1...max(7, end)).chartXAxisLabel("Challenge day")
                .frame(height: 185)
                Text("Dashed line: target \(number(metric.target(in: challenge.goals))). Blank entries are excluded from rolling averages.")
                    .font(.caption).foregroundColor(AscendTheme.textSecondary)
            }
        }
    }
}

private struct ChallengeXPCard: View {
    @ObservedObject var store: AppDataStore
    var variant: Challenge75Variant = .hard
    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                Label("\(ChallengeEngine.earnedXP(in: store.state, variant: variant)) Character XP earned", systemImage: "sparkles")
                    .font(.headline).foregroundColor(AscendTheme.metallicGold)
                Text(variant == .hard ? "\(ChallengeEngine.goalXP) XP per daily goal, \(ChallengeEngine.fullDayBonusXP) bonus for all five, \(ChallengeEngine.reflectionXP) for a daily rating, and \(ChallengeEngine.weeklyReflectionXP) for a weekly reflection." : "\(ChallengeEngine.goalXP) XP for meeting the daily goal, \(ChallengeEngine.reflectionXP) for a daily rating, and \(ChallengeEngine.weeklyReflectionXP) for a weekly reflection.")
                Text("Rated-day milestones award 100 XP, with 500 XP for the final milestone.")
                Text("Rewards increase your character's XP, level, and level-based cosmetic unlocks. Each reward is earned once. Editing or missing a day never removes XP.")
            }.font(.subheadline).foregroundColor(AscendTheme.textSecondary)
        }
    }
}

private struct ChallengeSettingsEditor: View {
    @ObservedObject var store: AppDataStore
    @Environment(\.dismiss) private var dismiss
    let challenge: Challenge75
    @State private var startDate: Date
    @State private var duration: Int
    @State private var goals: ChallengeGoals
    @State private var checkInWeekday: Int
    @State private var studyRewardRate: Double
    @State private var error: String?

    init(store: AppDataStore, challenge: Challenge75) {
        self.store = store
        self.challenge = challenge
        _startDate = State(initialValue: challenge.startDate)
        _duration = State(initialValue: challenge.duration)
        _goals = State(initialValue: challenge.goals)
        _checkInWeekday = State(initialValue: challenge.checkInWeekday)
        _studyRewardRate = State(initialValue: challenge.studyRewardRate)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Schedule") {
                    DatePicker("Start date", selection: $startDate, displayedComponents: .date)
                        .disabled(!challenge.days.isEmpty || !challenge.weeks.isEmpty)
                    Stepper("Duration: \(duration) days", value: $duration, in: challenge.minimumDuration...365)
                    Picker("Weekly check-in prompt", selection: $checkInWeekday) {
                        Text("Off").tag(0)
                        ForEach(Array(Calendar.current.weekdaySymbols.enumerated()), id: \.offset) { index, name in
                            Text(name).tag(index + 1)
                        }
                    }
                }
                Section("Daily targets") {
                    switch challenge.challengeVariant {
                    case .hard:
                        goalField("Learning hours (0.25 to 24)", $goals.learningHours)
                        goalField("Steps (1 to 100,000)", $goals.steps)
                        goalField("Movement minutes (1 to 1,440)", $goals.movementMinutes)
                        goalField("Water litres (0.1 to 20)", $goals.waterLitres)
                        goalField("Sleep hours (0.25 to 24)", $goals.sleepHours)
                    case .workout:
                        goalField("Workout minutes (1 to 1,440)", $goals.workoutMinutes)
                    case .dsa:
                        Stepper("Coding questions: \(goals.practiceQuestions)", value: $goals.practiceQuestions, in: 1...100)
                    }
                }
                Section("Optional study reward") {
                    goalField("Reward per study hour (0 to 1,000)", $studyRewardRate)
                    Text("Set the rate to zero to hide the study reward.").font(.caption)
                }
            }
            .navigationTitle("Challenge settings")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } }
            }
            .alert("Check challenge settings", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
        }
    }

    private func goalField(_ title: String, _ value: Binding<Double>) -> some View {
        LabeledContent(title) {
            TextField(title, value: value, format: .number)
                .labelsHidden().keyboardType(.decimalPad).multilineTextAlignment(.trailing)
        }
    }

    private func save() {
        do {
            let variant = challenge.challengeVariant
            var updated = store.state
            var challenge = updated.challenge(for: variant) ?? self.challenge
            try challenge.configure(startDate: startDate, duration: duration, goals: goals,
                                    checkInWeekday: checkInWeekday, studyRewardRate: studyRewardRate)
            updated.setChallenge(challenge, for: variant)
            ChallengeEngine.reconcileRewards(in: &updated)
            store.state = updated
            store.saveImmediately()
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}
