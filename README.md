# FoldTracker

FoldTracker is an iPhone-only iOS 27 SwiftUI app that logs foldable hinge opens, hinge closes, and device unlocks. Events are stored with SwiftData, surfaced in the app and in Home Screen / Lock Screen widgets, and can be exported as JSON or CSV.

The hinge automations require **iPhone Duo** running **iOS 27.2 or later**. Other iPhones can still log events from the app and the FoldTracker Shortcuts actions.

## Requirements

- Xcode 27
- iOS 27 SDK
- iPhone simulator or device (iPhone only)

## Open and run

```bash
cd FoldTracker
xcodegen generate
open FoldTracker.xcodeproj
```

Select the **FoldTracker** scheme and an iPhone simulator, then run.

From the command line:

```bash
xcodegen generate
xcodebuild -scheme FoldTracker -destination 'platform=iOS Simulator,name=iPhone 27.2' -configuration Debug build
xcodebuild -scheme FoldTracker -destination 'platform=iOS Simulator,name=iPhone 27.2' test
```

Launch with sample history:

```bash
xcrun simctl launch booted com.foldtracker.app -seedSampleData
```

## What the app stores

Each SwiftData `FoldEvent` has:

- `type`: `hingeOpen`, `hingeClose`, or `deviceUnlock`
- `timestamp`

The app, App Intents, and widget share the store through the App Group `group.com.foldtracker.app`.

## Open durations

Log **Open** and then **Close** in Today or with Shortcuts. FoldTracker subtracts the two event timestamps, even if the app was closed or the date changed in between. Simply folding or unfolding the phone does not create an event unless you set up an automation.

- Today shows the most recent session completed today. Charts groups completed sessions by the day of the Open. An unmatched event counts toward daily totals and appears in History without a duration.
- Repeating the same hinge event has no effect, even across Unlock events. If existing history contains repeated Opens, the first Open pairs with the next Close. A missed Close can therefore make a later duration longer than the actual time open.
- When a hinge reading is available, FoldTracker accepts Open only while partially or fully open, and Close only while closed. Without a reading, including when running in the background, it uses the event you supply. Use separate Opened and Closed triggers so the logged direction is correct.

## App Intents

These actions are available in Shortcuts after FoldTracker is installed.

| Action | Event |
| --- | --- |
| **Log Hinge Open** | `hingeOpen` |
| **Log Hinge Close** | `hingeClose` |
| **Log Unlock** | `deviceUnlock` |

Siri phrases:

- “Log hinge open in FoldTracker”
- “Log hinge close in FoldTracker”
- “Log unlock in FoldTracker”

## Shortcuts setup

iOS 27 builds automations inside shortcuts. Create one shortcut per trigger. FoldTracker must already be installed so its actions appear in the editor.

Apple’s current Shortcuts editor path is:

1. Open the **Shortcuts** app.
2. Tap the **plus (+)** button.
3. Tap **Edit**.
4. Add the FoldTracker action first, then attach the automation trigger.

You can also attach a trigger later: open the shortcut, tap **Edit**, then **Automation**.

Turn on silent running after the shortcut works:

1. Open the shortcut.
2. Tap **Edit**.
3. Tap the info button.
4. Tap **Privacy**.
5. Turn on **Allow Running When Locked**.

Until that switch is on, iOS asks before the automation runs.

### Opened trigger (Log Hinge Open)

Use this on iPhone Duo with iOS 27.2 or later. The trigger is listed by Apple as **“When my iPhone is opened or closed”** and appears in the editor as **Opened or Closed** under **Display**.

1. Install and open FoldTracker once so its actions are registered.
2. Open **Shortcuts**.
3. Tap **+**.
4. Tap **Edit**.
5. In the search field, type `Log Hinge Open` and add **Log Hinge Open** from FoldTracker.
6. Tap **Automation**.
7. Under **Display**, tap **Opened or Closed**.
8. Set the trigger to **Opened** so it reads as running when iPhone is opened.
9. Open the shortcut, tap **Edit**, tap the info button, tap **Privacy**, and turn on **Allow Running When Locked**.
10. Leave the editor. The shortcut saves automatically.
11. Unfold the iPhone Duo and confirm Today’s **Open** count increases.

### Closed trigger (Log Hinge Close)

1. Open **Shortcuts**.
2. Tap **+**.
3. Tap **Edit**.
4. Search for `Log Hinge Close` and add **Log Hinge Close** from FoldTracker.
5. Tap **Automation**.
6. Under **Display**, tap **Opened or Closed**.
7. Change **Opened** to **Closed** so the shortcut runs when iPhone is closed.
8. Open the shortcut, tap **Edit**, tap the info button, tap **Privacy**, and turn on **Allow Running When Locked**.
9. Leave the editor.
10. Fold the iPhone Duo shut and confirm Today’s **Close** count increases.

Do not use **Opened or Closed** (either direction) for logging. That option would fire the same action on both fold and unfold. Keep Open and Close as two shortcuts.

### Unlock trigger (Log Unlock)

iOS 27 Shortcuts does **not** include a “When my iPhone is unlocked” automation. Apple’s iOS 27 / 27.2 / 27.3 Shortcuts notes list Notifications, Keyboard, Screenshot, and the iPhone Duo **Opened or Closed** trigger. They do not list an unlock trigger. The Simulator runtime strings match that: there is no unlock automation label to select.

Use this exact setup for the **Log Unlock** action, then pick the closest available trigger if you want it to run automatically.

**Create the Log Unlock shortcut**

1. Install and open FoldTracker once.
2. Open **Shortcuts**.
3. Tap **+**.
4. Tap **Edit**.
5. Search for `Log Unlock` and add **Log Unlock** from FoldTracker.
6. Leave the editor. You can run this shortcut from the Shortcuts library, Siri (“Log unlock in FoldTracker”), or a widget.

**Attach an automation (optional)**

Because there is no unlock trigger, attach one of these documented iOS 27 triggers if it matches how you pick up the phone:

1. Open the **Log Unlock** shortcut.
2. Tap **Edit**.
3. Tap **Automation**.
4. Choose one trigger:
   - **App** → choose an app you open right after unlocking → **Is Opened**
   - **Charger** → **Is Disconnected**
   - **NFC** → scan a tag
5. Tap **Edit**, tap the info button, tap **Privacy**, and turn on **Allow Running When Locked** if that trigger offers it.
6. Leave the editor.

Those automations record an unlock only when their own trigger fires. They are not a substitute for a system unlock event.

## Widgets

Add **FoldTracker** from the widget gallery:

- Home Screen: small and medium
- Lock Screen: circular, rectangular, and inline

Widgets read the shared App Group store and refresh after each logged event. The Home Screen widgets show the last logged hinge event, which may differ from the current phone position.

## Daily goals and notifications

In **Settings**, set a daily goal for opens, closes, and unlocks. Goal alerts require both **Daily goal alerts** in FoldTracker and iOS notification permission. If permission is pending, tap **Request permission** and allow notifications. If blocked, tap **Open iOS Settings**. If the main Settings screen opens, choose **Apps → FoldTracker → Notifications**, then turn on **Allow Notifications**. Turning off goal alerts in FoldTracker leaves your iOS permission unchanged. FoldTracker posts a local notification the first time a count meets that day’s goal.

## Export

Log at least one event to enable export and sharing. **Settings → Export** writes every event to JSON or CSV, either through the file exporter or the share sheet.

JSON fields: `id`, `type`, `timestamp` (ISO-8601).  
CSV columns: `id,type,timestamp`.

## Project layout

- `FoldTracker/` — SwiftUI app, App Intents, charts, export, notifications
- `FoldTrackerWidget/` — WidgetKit extension for Home Screen and Lock Screen
- `Shared/` — SwiftData model, analytics, App Group persistence
- `FoldTrackerTests/` — pairing, counts, goals, and export tests
