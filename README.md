# Since

A local iPhone task log for iOS 27. Open `Since.xcodeproj` in Xcode 27 and run the Since scheme. The app and WidgetKit extension use Swift 6 with complete concurrency checking and Apple frameworks only.

## Using Since

- Tap **+** in the toolbar to create a task. Under **Icon**, choose **None**, **Emoji**, or **Symbol**. Choose one of 24 preset tints or tap **Custom Color** for a specific shade. The 36 shortcuts include a pill that can be tinted light or dark orange. **Browse Symbols** searches 7,863 SF Symbols by name, including variants like “pill circle”. Leave all switches off for a simple elapsed-time log.
- Tap the **+** on the left of a task to log a completion now. Tap **Undo** in the top banner within five seconds to remove the most recent log and recalculate timers. Swipe the banner up to dismiss it and keep the completion. A new log replaces the previous Undo offer. Tasks with completions appear first, newest first. Tasks with no history follow alphabetically.
- Tap the task row for details, history, and **Log Past Completion**. Tap a timestamp there or in **History** to change the date and time. **One Hour Ago** sets the picker relative to now. Save to apply the correction. Swipe a completion to delete it.
- **Edit** changes a task's name, icon, and timing settings. Deleting the task also removes its history.

## Optional timing

The minimum interval runs from the latest completion. The rolling maximum counts the preceding 86,400 seconds. A completion exactly 24 hours old drops out. When both rules apply, the wait ends when both allow another completion. Since warns at the limit and asks before logging early. These are user-defined reminders. “Ready” means only that the configured rules are satisfied.

The badge shows the countdown, limit, or ready state. Below it, the count shows how many completions fall inside the rolling 24-hour window. Each progress bar fills from the last completion to its deadline. An additional named timer starts at the latest completion independently. Notifications cover both the main wait and the extra timer. With Live Activity enabled, the Lock Screen shows both timers and the compact Dynamic Island shows the primary countdown.

iOS controls Live Activity visibility and duration. While the app is suspended, a finished countdown may remain at zero until the app runs again. A local notification can still fire. No server, cloud sync, or remote pushes are involved.

The app writes tasks and their histories atomically to Application Support with complete file protection. It waits for the app to be active and protected data to be available, then retries temporary read failures. If loading still fails, use **Try Again** or bring Since back to the foreground. Until loading succeeds, Since blocks edits and leaves scheduled alerts alone. The Swift Testing suite covers ordering, edits, persistence, rolling windows, limit warnings, and independent timers.

## Symbol catalog

`Since/Symbols.txt` lists symbol names from the installed Apple symbol catalog for iOS 27, excluding restricted entries and aliases. iOS renders the artwork. The test suite checks each name with `UIImage(systemName:)`. Custom colors are stored as sRGB components and carried into Live Activities.

## Device checks

Enable both alerts and Live Activity for a task with short, different intervals. Log it, lock the phone, and check both deadlines. Verify notifications and the Dynamic Island. Edit the completion to one hour ago and confirm that expired countdowns disappear and pending alerts are canceled.
