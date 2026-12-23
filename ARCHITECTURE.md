# Novara architecture

## State and lifecycle

`ASCENDApp` opens `ContentView`, which routes to onboarding, the main tabs, or the recovery screen. Feature views observe `AppDataStore`, a Combine `ObservableObject` that owns the persisted `AppState`. Codable models hold quest, planning, challenge, progression, and preference data.

The store normalizes display text and reconciles the current elemental theme before scheduling a debounced save. It uses atomic writes and a previous good local copy. Recovery preserves the original file and can block automatic saves until a readable copy is available. Settings can import or export JSON snapshots.

## Daily scheduling

`WeeklyPlanEngine` parses weekday headings and task durations into editable import items. Dates are assigned only when a user selects a week. The engine also creates dated occurrences from recurring task templates. It retains completed or recorded work when a template changes.

`PlanningEngine` builds time slots from dated and undated tasks. It filters unmet prerequisites and optional tasks, budgets focus minutes, and appends outside-budget commitments after core work. Start time, focus budget, and break length come from saved preferences or the current plan controls. A replan proposal waits for user approval.

`FocusSessionEngine` persists active timer state as timestamps and elapsed time. A timer can resume across launches, and the app reconciles an expired session against that saved state.

## Progression

`QuestEngine` validates dependencies and coordinates quest transitions. `XPEngine` records effort, achievement, and completion transactions. Stable reward keys prevent repeat awards. Skill, world, and future-self engines update progression from tracked work. SwiftUI Canvas draws the elemental emblems and world artwork.

`ChallengeEngine` scores entries against the saved challenge configuration. Duration determines valid days and weeks, and existing saves missing configuration use compatible defaults. A challenge’s reward namespace is stable across configuration edits.

## Optional sync

`CloudSyncService` starts with empty project settings. A configured, authenticated, and enabled client can exchange snapshots with the `novara_saves` table in a user-owned Supabase project. The schema restricts reads and writes to the authenticated row owner. Session tokens live in Keychain. Version checks detect concurrent changes, and divergent local and remote edits require a user choice.

The [core tests](ASCENDTests/) run on macOS and exercise the engines, persistence, and the cloud decision and request-building logic with synthetic fixtures.
