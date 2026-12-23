import SwiftUI
import UniformTypeIdentifiers

public struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: AppDataStore
    
    @State private var recurringDraft: RecurringTask?
    @State private var showingOnlineServices = false
    @State private var showingExportSheet = false
    @State private var exportedJSONString = ""
    @State private var showingBackupFile = false
    @State private var showingBackupExport = false
    @State private var showingRestoreConfirmation = false
    @State private var showingImportAlert = false
    @State private var importInputString = ""
    @State private var showingResetConfirmation = false
    @State private var statusMessage: String?
    
    public var body: some View {
        NavigationStack {
            ZStack {
                AscendTheme.backgroundDark.ignoresSafeArea()
                
                Form {
                    Section {
                        ElementalRealmBanner(name: store.state.avatar.name)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                        themeProgress
                        ForEach(ElementalPalette.allCases) { palette in
                            Button {
                                store.state.selectedFairy = palette
                                HapticService.shared.triggerImpact(.light)
                            } label: {
                                HStack(spacing: 14) {
                                    Image(systemName: palette.symbol)
                                        .font(.system(size: 19, weight: .light))
                                        .foregroundColor(Color(hex: palette.accent))
                                        .frame(width: 38, height: 38)
                                        .background(Circle().fill(Color(hex: palette.accent).opacity(0.12)))
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(palette.name).font(.system(.body, design: .serif))
                                            .foregroundColor(AscendTheme.textPrimary)
                                        Text(palette.element).font(.caption).foregroundColor(AscendTheme.textSecondary)
                                        Text(palette.designDetails)
                                            .font(.caption2).foregroundColor(AscendTheme.textSecondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Text(palette.isUnlocked(totalXP: store.state.avatar.totalCumulativeXP)
                                             ? (palette == .mosslight ? "Starting theme" : "Unlocked at \(palette.requiredXP.formatted()) XP")
                                             : "Unlock at \(palette.requiredXP.formatted()) XP")
                                            .font(.caption2).foregroundColor(AscendTheme.textSecondary)
                                    }
                                    Spacer()
                                    HStack(spacing: 4) {
                                        Circle().fill(Color(hex: palette.accent)).frame(width: 9, height: 9)
                                        Circle().fill(Color(hex: palette.secondary)).frame(width: 9, height: 9)
                                    }
                                    Image(systemName: !palette.isUnlocked(totalXP: store.state.avatar.totalCumulativeXP) ? "lock.fill" : (store.state.selectedFairy == palette ? "checkmark.circle.fill" : "circle"))
                                        .foregroundColor(ElementalAppearance.shared.selected == palette ? Color(hex: palette.accent) : AscendTheme.textTertiary)
                                }
                                .padding(.vertical, 3)
                                .contentShape(Rectangle())
                            }
                            .disabled(!palette.isUnlocked(totalXP: store.state.avatar.totalCumulativeXP))
                            .opacity(palette.isUnlocked(totalXP: store.state.avatar.totalCumulativeXP) ? 1 : 0.55)
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(palette.name), \(palette.element)")
                            .accessibilityAddTraits(ElementalAppearance.shared.selected == palette ? [.isSelected] : [])
                        }
                    } header: {
                        Text("Elemental themes")
                    } footer: {
                        Text("Start with Mosslight. Every 10,000 lifetime XP unlocks and equips the next theme. You can switch to any unlocked theme in Settings.")
                    }
                    .listRowBackground(AscendTheme.cardBackground)

                    Section("Scheduling") {
                        DatePicker("Schedule start", selection: scheduleStart, displayedComponents: .hourAndMinute)
                        Stepper(value: $store.state.schedulingPreferences.focusHours, in: 1...14, step: 0.5) {
                            Text("Default focus budget: \(store.state.schedulingPreferences.focusHours, specifier: "%.1f") hours")
                        }
                        Stepper("Break after long blocks: \(store.state.schedulingPreferences.breakMinutes) min",
                                value: $store.state.schedulingPreferences.breakMinutes, in: 0...60, step: 5)
                        Toggle("Size focus budget from imported tasks", isOn: $store.state.schedulingPreferences.useImportedBudget)
                    }.listRowBackground(AscendTheme.cardBackground)

                    Section("Recurring tasks") {
                        ForEach(store.state.recurringTasks) { rule in
                            Button {
                                recurringDraft = rule
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(rule.title)
                                    let days = rule.weekdays.sorted().compactMap {
                                        WeeklyPlanEngine.weekdays.indices.contains($0) ? WeeklyPlanEngine.weekdays[$0] : nil
                                    }
                                    Text("\(days.joined(separator: ", ")) · \(rule.minutes) min")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        Button("Add recurring task", systemImage: "plus") { recurringDraft = RecurringTask() }
                    }.listRowBackground(AscendTheme.cardBackground)

                    Section("Connections") {
                        Button("Cloud sync and free planning", systemImage: "network") { showingOnlineServices = true }
                    }.listRowBackground(AscendTheme.cardBackground)

                    Section("Backups and saved progress") {
                        if let error = store.storageError {
                            Text(error).font(.footnote).foregroundStyle(AscendTheme.energeticCoral)
                            Button(store.recoveryRequired ? "Retry opening save" : "Retry save") {
                                if store.recoveryRequired { store.retryRecovery() } else { store.saveImmediately() }
                            }
                        }
                        if let date = store.lastSavedAt {
                            Text("Last saved: \(date.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption).foregroundStyle(AscendTheme.textSecondary)
                        }
                        Text("Novara keeps your progress and a previous good copy on this device. Export a JSON backup to Files for a separate copy. Configure optional cloud sync in Cloud sync.")
                            .font(.footnote).foregroundStyle(AscendTheme.textSecondary)
                        Button("Save JSON backup to Files", systemImage: "square.and.arrow.up") {
                            if let json = store.exportJSON() { exportedJSONString = json; showingBackupExport = true }
                        }.disabled(store.recoveryRequired)
                        Button("Restore JSON backup from Files", systemImage: "square.and.arrow.down") {
                            showingBackupFile = true
                        }
                        if let message = statusMessage {
                            Text(message).font(.footnote).foregroundStyle(AscendTheme.textSecondary)
                        }
                        Button {
                            exportData()
                        } label: {
                            HStack {
                                Image(systemName: "square.and.arrow.up.fill")
                                    .foregroundColor(AscendTheme.electricBlue)
                                Text("Export All Data (JSON)")
                                    .foregroundColor(AscendTheme.textPrimary)
                            }
                        }.disabled(store.recoveryRequired)
                        
                        Button {
                            showingImportAlert = true
                        } label: {
                            HStack {
                                Image(systemName: "square.and.arrow.down.fill")
                                    .foregroundColor(AscendTheme.cyberCyan)
                                Text("Import / Restore Data")
                                    .foregroundColor(AscendTheme.textPrimary)
                            }
                        }
                        
                        Button(role: .destructive) {
                            showingResetConfirmation = true
                        } label: {
                            HStack {
                                Image(systemName: "trash.fill")
                                    .foregroundColor(.red)
                                Text("Reset All Progress")
                                    .foregroundColor(.red)
                            }
                        }
                    }
                    .listRowBackground(AscendTheme.cardBackground)
                    
                    Section("Focus reminders and feedback") {
                        Text("Allow notifications for a reminder when a focus session ends, including while your phone is locked. The timer still tracks time if reminders are off.")
                            .font(.footnote).foregroundStyle(AscendTheme.textSecondary)
                        Button("Open notification settings", systemImage: "bell.badge") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        HStack {
                            Image(systemName: "hand.tap.fill")
                                .foregroundColor(AscendTheme.cyberCyan)
                            Text("Haptic Feedback")
                                .foregroundColor(AscendTheme.textPrimary)
                            Spacer()
                            Text("Enabled")
                                .font(.system(size: 13))
                                .foregroundColor(AscendTheme.textSecondary)
                        }
                    }
                    .listRowBackground(AscendTheme.cardBackground)
                    
                    Section("About Novara") {
                        HStack {
                            Text("Version")
                            Spacer()
                            Text("1.0.0 (Native iOS 17+)")
                                .foregroundColor(AscendTheme.textSecondary)
                        }
                        
                        HStack {
                            Text("Storage")
                            Spacer()
                            Text("Local saves and JSON backups")
                                .foregroundColor(AscendTheme.textSecondary)
                        }
                        
                        HStack {
                            Text("Philosophy")
                            Spacer()
                            Text("Offline-First • Anti-Guilt")
                                .foregroundColor(AscendTheme.textSecondary)
                        }
                    }
                    .listRowBackground(AscendTheme.cardBackground)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundColor(AscendTheme.electricBlue)
                }
            }
            .alert("Import Data", isPresented: $showingImportAlert) {
                TextField("Paste JSON backup here", text: $importInputString)
                Button("Restore", role: .none) {
                    performImport()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Restoring from backup will replace your current local state.")
            }
            .alert("Confirm Reset", isPresented: $showingResetConfirmation) {
                Button("Wipe Everything", role: .destructive) {
                    if store.resetAllData() { dismiss() }
                    else { statusMessage = store.storageError }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will permanently delete all local quests, XP, avatar unlocks, and world progress.")
            }
            .sheet(item: $recurringDraft) { rule in
                RecurringTaskEditor(store: store, draft: rule)
            }
            .sheet(isPresented: $showingOnlineServices) { OnlineServicesSheet(store: store) }
            .fileExporter(isPresented: $showingBackupExport,
                          document: NovaraBackupDocument(text: exportedJSONString),
                          contentType: .json, defaultFilename: "Novara-Backup-\(Date().formatted(.iso8601.year().month().day()))") { result in
                switch result {
                case .success: statusMessage = "Backup exported. Keep this file somewhere separate from the app."
                case .failure(let error): statusMessage = "Backup export failed: \(error.localizedDescription)"
                }
            }
            .fileImporter(isPresented: $showingBackupFile, allowedContentTypes: [.json]) { result in
                do {
                    let url = try result.get()
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    guard (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) <= 20_000_000 else {
                        statusMessage = "This backup is too large to open. Choose a Novara JSON backup under 20 MB."
                        return
                    }
                    importInputString = try String(contentsOf: url, encoding: .utf8)
                    showingRestoreConfirmation = true
                } catch { statusMessage = "Could not open backup: \(error.localizedDescription)" }
            }
            .alert("Restore this backup?", isPresented: $showingRestoreConfirmation) {
                Button("Restore backup", role: .destructive) { performImport() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This replaces your current progress with the selected backup. Novara will preserve the previous save separately.")
            }
            .sheet(isPresented: $showingExportSheet) {
                ShareSheet(items: [exportedJSONString])
            }
        }
    }
    
    private var scheduleStart: Binding<Date> {
        Binding {
            let preferences = store.state.schedulingPreferences
            return Calendar.current.date(bySettingHour: preferences.startHour, minute: preferences.startMinute,
                                         second: 0, of: Date()) ?? Date()
        } set: { date in
            let time = Calendar.current.dateComponents([.hour, .minute], from: date)
            store.state.schedulingPreferences.startHour = time.hour ?? 9
            store.state.schedulingPreferences.startMinute = time.minute ?? 0
        }
    }

    private var themeProgress: some View {
        let totalXP = store.state.avatar.totalCumulativeXP
        let highest = ElementalPalette.highestUnlocked(totalXP: totalXP)
        let next = ElementalPalette.nextUnlock(totalXP: totalXP)
        return VStack(alignment: .leading, spacing: 8) {
            Text("\((store.state.selectedFairy ?? .mosslight).name)")
                .font(.system(.title3, design: .serif))
            Text("\(totalXP.formatted()) lifetime XP")
                .font(.caption).foregroundColor(AscendTheme.textSecondary)
            if let next {
                ProgressView(value: Double(max(0, totalXP - highest.requiredXP)), total: 10_000)
                    .tint(AscendTheme.electricBlue)
                Text("\((next.requiredXP - totalXP).formatted()) XP to unlock \(next.name)")
                    .font(.caption).foregroundColor(AscendTheme.textSecondary)
            } else {
                Label("All six fairies unlocked", systemImage: "sparkles")
                    .font(.caption).foregroundColor(AscendTheme.metallicGold)
            }
        }.padding(.vertical, 8)
    }

    private func exportData() {
        if let json = store.exportJSON() {
            exportedJSONString = json
            showingExportSheet = true
            HapticService.shared.triggerNotification(.success)
        }
    }
    
    private func performImport() {
        let result = store.importJSON(importInputString)
        switch result {
        case .success:
            HapticService.shared.triggerNotification(.success)
            dismiss()
        case .failure(let error):
            statusMessage = "Restore failed: \(error.localizedDescription)"
            HapticService.shared.triggerNotification(.error)
        }
    }
}

public struct ShareSheet: UIViewControllerRepresentable {
    public let items: [Any]
    
    public func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    
    public func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

public struct NovaraBackupDocument: FileDocument {
    public static var readableContentTypes: [UTType] { [.json] }
    public var text: String
    public init(text: String) { self.text = text }
    public init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              let text = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.text = text
    }
    public func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

private struct RecurringTaskEditor: View {
    @ObservedObject var store: AppDataStore
    @State var draft: RecurringTask
    @Environment(\.dismiss) private var dismiss
    @State private var error: String?
    @State private var confirmingDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Task") {
                    TextField("Title", text: $draft.title)
                    DatePicker("First eligible date", selection: $draft.startsOn, displayedComponents: .date)
                    Stepper("Duration: \(draft.minutes) min", value: $draft.minutes, in: 5...720, step: 5)
                    Toggle("Outside core focus budget", isOn: $draft.outsideCore)
                }
                Section("Repeat on") {
                    ForEach(WeeklyPlanEngine.weekdays.indices, id: \.self) { day in
                        Toggle(WeeklyPlanEngine.weekdays[day], isOn: Binding(
                            get: { draft.weekdays.contains(day) },
                            set: { enabled in
                                if enabled { draft.weekdays.insert(day) } else { draft.weekdays.remove(day) }
                            }
                        ))
                    }
                }
                if store.state.recurringTasks.contains(where: { $0.id == draft.id }) {
                    Button("Delete recurring task", role: .destructive) { confirmingDelete = true }
                }
            }
            .navigationTitle("Recurring task")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            var updated = store.state
                            try WeeklyPlanEngine.saveRecurringTask(draft, in: &updated)
                            store.state = updated
                            dismiss()
                        } catch { self.error = error.localizedDescription }
                    }
                }
            }
            .confirmationDialog("Stop repeating this task?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete recurring task", role: .destructive) {
                    var updated = store.state
                    WeeklyPlanEngine.deleteRecurringTask(draft.id, in: &updated)
                    store.state = updated
                    dismiss()
                }
            } message: {
                Text("Past tasks and recorded work are kept.")
            }
            .alert("Check your recurring task", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
        }
    }
}
