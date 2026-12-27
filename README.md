<p align="center">
  <img src="Since/Assets.xcassets/AppIcon.appiconset/Icon.png" width="112" alt="Since app icon">
</p>

<h1 align="center">Since</h1>

<p align="center">An iPhone app that shows how long it’s been since you last did something.</p>

Did I water the fern yesterday or the day before? How long ago did I walk the dog? Was that my second cup of coffee or my third? Tap once in Since to log what you did. The task list shows the last time you did each thing, and History keeps every entry.

| Tasks | Timer settings | History |
| :---: | :---: | :---: |
| [![Elapsed times for recent tasks, a coffee countdown and an overdue fridge cleaning](docs/screenshots/tasks.png)](docs/screenshots/tasks.png) | [![Coffee settings with a three-hour minimum interval and a limit of three cups in 24 hours](docs/screenshots/editor.png)](docs/screenshots/editor.png) | [![Coffee and dog walks in reverse chronological order, grouped by recency](docs/screenshots/history.png)](docs/screenshots/history.png) |

*Screenshots use fictional tasks and entries. Select an image to see it full size.*

## Tracking a task

1. **Tap + in the toolbar.** Name the task and optionally add an emoji or a symbol in a color you choose. Leave the switches off to track elapsed time alone.
2. **Tap + beside the task** each time you do it. The task moves to the top of **Today**. Tap **Undo** within five seconds if you logged it by mistake. You can also touch and hold the Since icon on the Home Screen to log a recent task.
3. **Tap the task** to see its history. If you forgot to log something, choose **Log Past Completion** and enter the original time. Tap **Edit** to change the task or its timers.
4. **Open History** to see entries across all tasks, newest first. Tap a timestamp to correct it or swipe an entry to delete it. Since recalculates reminders and countdowns when the log changes.

To track another plant on the same schedule, touch and hold the first task and choose **Duplicate Task**. The copy keeps the icon and settings and starts with an empty history.

### Setting a frequency

If you want to clean the fridge once a week, turn on **Frequency** and choose **Every week**. A week after your last cleaning, the elapsed time turns red. Log the next cleaning and the week starts over, even if you were a few days late.

Choose days, weeks, months or years. **Remind me once** sends a single silent notification when the interval passes. Tasks stay neutral until you log them for the first time.

### Reading the timers

Say you want to wait three hours between coffees and have at most three in 24 hours. Set **Minimum interval** to three hours and **24-hour limit** to three. After your third cup, the countdown runs until both rules are satisfied. Each cup drops out of the count exactly 24 hours after you logged it, even across midnight.

Since asks for confirmation if you log early or go over the limit. **Ready** means your timing rules are satisfied. You can also name an **Additional timer** that starts with each completion and runs independently.

Turn on **Notifications** for an alert when each timer ends. Tasks with **Live Activity** enabled share one activity on the Lock Screen and in the Dynamic Island. The Lock Screen shows the two tasks with the soonest deadlines and a count of any others.

## Keeping your log private

Since works offline and saves tasks and history in a protected file on your iPhone. There’s no account, server or cloud sync. Notifications are local. If you enable Live Activity, task names and countdowns can appear on your Lock Screen.

## Run it locally

Open [Since.xcodeproj](Since.xcodeproj) in Xcode 27, select the **Since** scheme and run on an iPhone simulator with iOS 27. Press **⌘U** to run the tests.

For your own device build, select your signing team and use your own bundle identifiers for the app and Live Activity extension. See the [testing guide](docs/testing.md) for storage behavior, symbol validation and on-device checks for notifications and Live Activities.
