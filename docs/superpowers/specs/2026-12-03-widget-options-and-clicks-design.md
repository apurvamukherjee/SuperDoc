# Per-widget options, widget clicks, and the bar's hover hold

Date: 2026-12-03 · Status: approved in chat (owner: "research on this feature and do it")

## 1. Clicking a widget opens what it's about

A macOS widget can only open its own app, so every widget links to `superdock://tap?kind=<kind>`, and SuperDock opens the target from one table in the app (`WidgetTaps`). A kind missing from the table, or a target app that isn't installed, opens SuperDock. Buttons inside a widget keep their own actions.

| Opens | Widgets |
|---|---|
| Calendar | Clock, Analog Clock, Date, Week Number, Month Calendar, Year Progress, Up Next, Agenda, Birthdays, Countdown |
| Clock | World Clock, Time Zones |
| Weather | Weather, 7-Day, Sunrise & Sunset, Feels Like/Wind/UV/Rain, Air Quality, Moon |
| Reminders | Reminders |
| Activity Monitor | CPU, Memory, Network, Thermal, Uptime, Local Ports |
| Disk Utility | Disk |
| System Settings | Battery (Battery), Wi-Fi (Wi-Fi), Device Batteries (Bluetooth), App Time Today (Screen Time) |
| Music | Now Playing |
| Stocks | Rates, Stocks & Crypto |
| Shortcuts | Shortcuts |
| Contacts | Favorite Contacts |
| Photos folder in Finder | Photo Frame (the widget's folder) |
| Repository in Finder | Git Status (the widget's repository) |
| Stack folder | Stack |
| SuperDock's editor | Quick Note, To-Do, Top 3 Today (unchanged) |
| SuperDock | everything else (timers, toys, AI, health, habits, headlines, quote, quick actions, app launcher) |

Paths in a link are opened only if they are in SuperDock's own lists (stack, Git repositories, photo folders), as `open?path=` already requires.

## 2. Options in Edit Widget

| Widget | New options | Default when unset |
|---|---|---|
| Weather, 7-Day, Sunrise & Sunset, Feels Like…, Air Quality | **City** (type to search, Open-Meteo geocoding) and **Units** (°C/°F) | the city and unit in Settings |
| Steps | **Daily goal** | the goal in Settings |
| Git Status | **Repository**, picked from the repositories added in Settings | the first one |
| Photo Frame | **Folder**, picked from the folders added in Settings | the first one |
| Favorite Contacts | **People**, picked from the favorites in Settings | all of them |

Edit Widget can't browse for a folder or search Contacts (the extension has no Contacts access), so Settings still adds repositories, folders and favorites; each widget then picks among them.

Data changes:
- `DesktopWidgetPrefs`: `gitRepositories: [String]` and `photoFolders: [String]` replace the single values; an older file's single value becomes a one-item list.
- `git.json` holds a status per repository; `photos.json` a set of copies per folder (20 each).
- The weather cache keeps a report per city and unit instead of only the last one.

## 3. The bar stays while the pointer is on its way to it

With an auto-hiding Dock, moving from the Dock to the bar crosses the gap between them; macOS starts hiding the Dock there and the bar followed it, so the pointer never reached the bar and the existing hover hold never started. The bar now also holds while the pointer is inside the box spanning the Dock's last shown frame and the bar, and a 10 Hz check (only while holding this way) releases it once the pointer leaves.

## 4. Testing

Unit tests: the `tap` link round trip and rejection of unknown input; the prefs migration; the city entity's id round trip; the hold-zone decision. Manual: Edit Widget shows the new options; clicking each group opens its target.
