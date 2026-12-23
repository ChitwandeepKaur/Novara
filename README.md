# Novara

Novara is an offline-first iOS planner that turns long-term goals into daily work. It pairs a focus timer and challenge logs with character XP, skill trees, and a world that changes as you make progress.

## Features

- **Quests and milestones.** Build a main quest by hand or start from editable on-device templates. Track subquests, prerequisites, side habits, and smaller goals.
- **Daily planning.** Generate a timeline from your priorities and focus budget. Review proposed schedule changes, import tasks from text, Markdown, or text-based PDFs, and create recurring tasks by weekday.
- **Focus sessions.** Start, pause, and resume a timer, link sessions to tasks, and review the day’s progress.
- **Challenges.** Set your own start date, duration, and targets for Daily Balance, Workout, and Coding Practice. Review daily logs, weekly check-ins, streaks, and charts.
- **Progression.** Earn XP, unlock cosmetics and six original elemental themes, and develop skills and world regions through linked milestones.
- **Local ownership.** Export and restore JSON backups. Optionally sync progress to your own Supabase project.

## Screenshots

Simulator screenshots have yet to be added. To explore the planner with fictional data, choose **Daily Plan → Weekly plan → Load fictional demo week** and assign it to a week.

## Technical stack

| Area | Technology |
| --- | --- |
| Platform | Swift, SwiftUI, iOS 17+ |
| Interface | SwiftUI Canvas, SF Symbols, Swift Charts |
| Import and reminders | PDFKit, Uniform Type Identifiers, UserNotifications |
| State and persistence | Combine, Codable, atomic JSON writes with local recovery copies |
| Optional sync | URLSession, Keychain, Supabase Auth and Postgres with row-level security |
| Verification | Standalone Swift unit test runner, Xcode simulator builds |

## Architecture

```text
ASCEND/
  App/                   Entry point, onboarding routing, and lifecycle
  Views/                 Quests, daily planning, challenges, progression, settings
  DesignSystem/          Reusable components and programmatic elemental artwork
  Models/                Codable app state models
  Services/Engines/      Scheduling, quests, focus sessions, challenge scoring, XP
  Services/AI/           On-device planning templates and refinement
  Services/Persistence/  Local app state, backup, migration, and recovery
  Services/Cloud/        Optional account and progress synchronization
ASCENDTests/             Core and persistence tests
Backend/                 Supabase schema for a user-owned project
Artifacts/               Fictional sample plan
Scripts/                 Test and build commands
```

See [Architecture](ARCHITECTURE.md) and [Challenge tracking](CHALLENGE_TRACKER.md) for implementation details.

## Installation

1. Install Xcode with an iOS simulator runtime.
2. Open `ASCEND.xcodeproj`, select the **ASCEND** scheme and an iOS simulator, and choose **Product → Run**.
3. Finish onboarding, then create your own tasks or load the [fictional demo week](Artifacts/Demo-Study-Week.md).

The portfolio bundle identifier is `dev.novara.portfolio`. The app opens without Supabase credentials. See [Setup](SETUP.md) for physical-device signing, configuration, and optional cloud sync.

## Testing

From the project directory on macOS with Xcode installed:

```sh
bash Scripts/run_tests.sh
bash Scripts/build_ios_app.sh
```

The first command compiles and runs the standalone core test suite. The second builds the app for the generic iOS Simulator destination with signing disabled. Both write their output under `.build/`. Set `DEVELOPER_DIR` if Xcode is installed at a different path. The tests use synthetic data and do not require a Supabase account.

## Engineering decisions

- **Keep planning on device.** Rule-based templates and a deterministic scheduler make the core loop usable offline. The scheduler considers prerequisites, priority, category allocation, and available time. Replanning produces a proposal for review.
- **Give each recurring occurrence its own identity.** The scheduler materializes a task on each matching calendar date. Completion and focus history stay tied to that occurrence when a template changes.
- **Persist recovery-friendly snapshots.** Atomic writes and a previous good copy support recovery from interrupted or damaged saves. Decoders supply defaults for older backups, and XP transaction keys keep repeat events from paying twice.
- **Make cloud synchronization opt-in.** Fresh installs have no bundled cloud configuration. Sync uses version checks and asks which copy to keep if both sides changed.
