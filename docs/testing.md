# Testing Since

The app and WidgetKit extension use Swift 6 with complete concurrency checking and Apple frameworks only. Press **⌘U** in Xcode with the **Since** scheme selected. The Swift Testing suite covers ordering, edits, persistence, rolling windows, limit warnings and independent timers.

## Local storage

The app writes tasks and their histories atomically to Application Support with complete file protection. It waits for the app to be active and protected data to be available, then retries temporary read failures. If loading still fails, use **Try Again** or bring Since back to the foreground. Until loading succeeds, Since blocks edits and leaves scheduled alerts alone.

## Symbol catalog

[Symbols.txt](../Since/Symbols.txt) lists symbol names from the installed Apple symbol catalog for iOS 27, excluding restricted entries and aliases. iOS renders the artwork. The test suite checks each name with `UIImage(systemName:)`. Custom colors are stored as sRGB components and carried into Live Activities.

## Device checks

Enable both alerts and Live Activity for a task with short, different intervals. Log it, lock the phone, and check both deadlines. Log a second task with Live Activity enabled and confirm both task names and countdowns appear in one activity. Undo the second log and verify the first task remains. Verify notifications and the Dynamic Island. Edit the completion to one hour ago and confirm that expired countdowns disappear and pending alerts are canceled.

The compact Dynamic Island shows the primary countdown for a single task or the soonest countdown across multiple tasks. When the last timer expires, Since ends the Live Activity. While the app is suspended, iOS may leave the activity visible with its countdowns hidden until a refresh or the next launch. Local notifications work independently.
