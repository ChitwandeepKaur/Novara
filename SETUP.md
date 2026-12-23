# Install and configure Novara

## Run on an iOS simulator

1. Install Xcode and an iOS simulator runtime. Novara targets iOS 17 and later.
2. Open `ASCEND.xcodeproj` and select the shared **ASCEND** scheme and an iPhone or iPad simulator.
3. Choose **Product → Run**. Finish onboarding with any display name and goal.

The portfolio build uses `dev.novara.portfolio`. Simulator builds need no signing team. For a physical device, choose your own team in the ASCEND target’s **Signing & Capabilities** and use a bundle identifier available to your team. Keep your team ID and signing files local.

## Try the demo offline

- In **Daily Plan → Weekly plan**, choose a week, select **Load fictional demo week**, review the headings, and add them. The demo is also available as [Markdown](Artifacts/Demo-Study-Week.md).
- In **Settings → Recurring tasks**, choose **Add recurring task** and set its title, first eligible date, duration, and weekdays. Choose whether it uses the core focus budget.
- In **Settings → Scheduling**, set the start time, default focus budget, and break length. The Daily Plan stepper lets you adjust the budget before generating a schedule.
- In **Challenges**, select a tracker and choose **Configure challenge**. Set the date, duration, and targets. Use the settings button to edit an existing challenge. After logging a day or week, its start date is fixed to preserve the meaning of saved entries.

Local planning, focus timing, challenges, progression, and JSON backups work without an account or network connection.

## Optional Supabase sync

1. Create a Supabase project you own. Open that project’s SQL Editor and run [Backend/supabase.sql](Backend/supabase.sql).
2. Enable email/password authentication in the project. Configure email confirmation for the account flow you want.
3. Open **Settings → Cloud sync and free planning**. Enter your project’s HTTPS URL and its publishable or legacy `anon` key, then select **Save project settings**. Keep service-role and secret keys out of the app.
4. Create an account or sign in. If email confirmation is required, confirm the email before signing in. Enable **Automatically sync progress** when ready.

Sync stores the app’s saved state, which can include challenge measurements and notes, in an authenticated row for that account. Row-level security restricts access to the row owner. The app stores its cloud session in Keychain. Use a separate test project and fictional data when evaluating sync.

## Local backups

In **Settings → Backups and saved progress**, export a JSON backup to Files or restore a previously exported file. Review the contents before sharing an export, since it can contain the data you entered into the app.
