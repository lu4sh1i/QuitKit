# QuitKit

QuitKit is a native macOS menu bar utility for quitting several apps at once. Built with SwiftUI and AppKit, it runs locally with no third-party dependencies.

## Use

Click the checklist in the menu bar. Click any row to change its selection. The blue button sends a normal quit request to every checked app. Apps can prompt to save work or cancel the request. Unchecked apps stay open.

- New apps default to selected when you open the checklist. Apps launched while the checklist is visible start unchecked for that session.
- QuitKit remembers exclusions locally by app identifier. Finder, QuitKit and background processes are omitted.
- The gear menu contains Launch at Login and Force Quit Selected. Force quitting can discard unsaved changes and requires confirmation.
- Right-click or Control-click the menu bar icon and choose **Quit QuitKit** to exit the utility.

## Build

Use macOS 14 or later and recent Xcode Command Line Tools with a Swift compiler. From the source directory, run

```sh
bash build.sh
open QuitKit.app
```

The script builds for the Mac's current architecture and signs the app ad hoc for local use. Build in a local directory outside iCloud Drive if signing fails due to Finder metadata. To enable launch at login, move the app to Applications before launching it. Quit an existing copy before running a new build.

## Verify a change

Open two disposable apps with no unsaved work. Clear the selection, select one test app and verify the button reads **Quit 1 App**. Click it and confirm the other app stays open. Reopen QuitKit to check the saved exclusions. Right-click the menu bar icon and quit QuitKit. The second test app should remain open.

## License

[MIT](LICENSE) © 2026 Pavel Lupu
