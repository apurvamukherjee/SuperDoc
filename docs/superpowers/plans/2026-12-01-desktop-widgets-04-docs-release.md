# Desktop Widgets Part 4: Docs and Release Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Document the 64 desktop widgets and the iPhone health Shortcut, update the README and release notes for 1.2, and build the 1.2.0 release.

**Architecture:** Docs only, plus three small code changes:
- Settings → Appearance → Health links to the Shortcut guide.
- `scripts/release.sh` unregisters its intermediate app copy, so `superdock://` links stop reaching a copy that can't launch.
- New README pictures, rendered by the existing `-renderGallery`.

Publishing is the last task. It happens only after the owner has finished the UI checks and says go.

**Tech Stack:** Markdown, SwiftUI (one `Link`), bash, `sips`, `gh`.

**Spec:** `docs/superpowers/specs/2026-12-01-desktop-widgets-design.md` (§6.2, §10). Builds on Parts 1–3 and their results in `docs/superpowers/desktop-widgets-full-plan.md` §1.4–§1.6.

## Where this plan differs from the spec, and why

| Spec / outline | This plan | Why |
|---|---|---|
| The Shortcut builds a **Dictionary** and saves it | It fills a **Text** action with the JSON, inserting variables, and saves that | The Dictionary action can store numbers from variables as text, and its array fields are awkward to fill. With a Text template, what gets saved is exactly what's typed. The file format is unchanged |
| "61 new desktop widgets" in the release notes | "61 more desktop widgets, 64 in all" | 1.1 already shipped 3 |
| Bump `MARKETING_VERSION` | Left at `0.1.0` in `project.yml` | `release.sh` passes `MARKETING_VERSION=<version>` on the command line, which overrides it |
| — | `release.sh` runs `lsregister -u` on `build/release/…/SuperDock.app` | Parts 1–3 each had to do this by hand (full plan §1.5). Putting it in the script fixes it for every release |

## Global Constraints

- Everything in Part 3's Global Constraints still applies: never commit, comments say *why*, lint ≤ 140, `/usr/bin/log`, and no `rm -rf` in commands.
- **Publishing is outward-facing:** creating the GitHub release, pushing, and updating the tap repo each need the owner's explicit go-ahead in the session. The owner must also have run the UI checks in full plan §1.4, §1.5 and §1.6 first.
- **Privacy:** docs and pictures contain no real names, contacts, calendar events, device names or health data. Use the samples the gallery already draws.
- **Doc style** (match `README.md` and `docs/ai-data-sources.md`):
  - plain sentences, sentence-case headings, UI paths written as **Settings → Appearance**;
  - no marketing words ("seamless", "powerful");
  - tables for lists of facts.
- **Counts:**
  - 64 desktop widgets: 3 from 1.1, 35 ports and 26 new.
  - The bar still has 57 widgets. Don't change the bar's count.

---

### Task 1: `docs/desktop-widgets.md`

**Files:**
- Create: `docs/desktop-widgets.md`

**Interfaces:** none. Later tasks link to `docs/desktop-widgets.md` and its anchors `#every-widget`, `#permissions`, `#privacy` and `#troubleshooting`.

- [ ] **Step 1: Write the file** with exactly this content:

````markdown
# Desktop widgets

SuperDock has 64 macOS desktop widgets. Most are the bar's own tiles; 26 exist only on the desktop. To add one, right-click the desktop → **Edit Widgets** → search "SuperDock". To change one, right-click it → **Edit "…"** to pick its theme and settings.

You can use the widgets with the bar, or on their own: untick **Show Bar** in the menu bar, or pick **Desktop widgets only** when SuperDock first opens. With the bar off, SuperDock needs no Accessibility access and uses almost no CPU.

## How they get their data

A widget runs in its own sandboxed process. It reads and writes one folder, `~/Library/Application Support/SuperDock/Widgets/`, and can reach the internet. It finds its data in one of three ways:

| Kind | What happens | With SuperDock closed |
|---|---|---|
| **On its own** | The widget reads the clock, the Mac, the shared folder or the internet itself. Taps (Water +1, a habit, a mood) are written to the shared folder. | Works |
| **From SuperDock** | SuperDock reads what the sandbox can't (CPU, Now Playing, your calendar, Git, open ports) and writes it to the shared folder. Buttons ask SuperDock to act. | Shows **Open SuperDock** |
| **Imported** | SuperDock copies something in: your iPhone's health export, or downsized photos. | Shows what was last imported, with its time |

When a widget's data is old, for example a fetch failed because you're offline, it keeps the last good value and shows its time in amber ("as of 9:41").

## Every widget

S, M and L are the small, medium and large sizes.

### AI

| Widget | Sizes | Data | Closed |
|---|---|---|---|
| AI Limits | S M | Claude Code's limits file and Codex's session logs | Works |
| Coding Agents | S M | Claude Code and Codex session files | Works |

### Time

| Widget | Sizes | Data | Closed |
|---|---|---|---|
| Date | S M | Clock | Works |
| Clock | S M | Clock; pick a city in Edit | Works |
| World Clock | S M | Clock | Works |
| Analog Clock | S | Clock | Works |
| Progress | S M | Day, week, month or year, picked in Edit | Works |
| Week Number | S | Clock | Works |
| Moon Phase | S M | Calculated | Works |
| Month Calendar | M | Clock | Works |
| Countdown | S | The name and date you set in Edit | Works |
| Time-Zone Planner | M | Up to three cities picked in Edit; working hours 9:00–18:00 | Works |

### Focus

| Widget | Sizes | Data | Closed |
|---|---|---|---|
| Pomodoro | S | Shared folder; focus length in Edit | Works. The alert at the end comes from SuperDock, so it needs SuperDock running |
| Timer | S | Shared folder; minutes in Edit | Works. Alert as for Pomodoro |
| Stopwatch | S M | Shared folder | Works |
| Water | S M | Shared folder; daily goal in Edit. Medium shows the week | Works |
| Quick Note | M | Shared folder; edit the text in SuperDock | Works |
| To-Do | M | Shared folder | Works |
| Top 3 Today | S M | Shared folder; set the three from the menu bar → **Top 3 Today…** | Works |
| Focus Stats | S M | Finished Pomodoros | Works |
| Habits | M | Up to four habits named in Edit; tap to tick today | Works |
| Mood | S M | Tap a face for today; medium shows the week | Works |
| Break Reminder | S | Interval and kind (stretch, eye rest, walk) in Edit | Works. The alert comes from SuperDock |
| App Time Today | M | SuperDock counts a minute for the app in front, pausing when you're idle or locked | Open SuperDock |
| Shortcuts Launcher | S M | Up to six of your Shortcuts, picked in Edit | Open SuperDock |

### Calendar and people

These need a permission the first time (see [Permissions](#permissions)).

| Widget | Sizes | Data | Closed |
|---|---|---|---|
| Up Next | S M | Calendars: your next event, with a **Join** button for Zoom, Meet and Teams links | Open SuperDock |
| Agenda | M L | Calendars: today and tomorrow | Open SuperDock |
| Reminders | M L | Reminders: one list or all, picked in Edit; tap to complete | Open SuperDock |
| Birthdays | S M | Contacts: names and birthdays only | Open SuperDock |
| Favorite Contacts | S M | Contacts you pick in **Settings → Appearance → Favorite contacts**; call, FaceTime or message | Open SuperDock |

### Weather and the outdoors

All use the city set in **Settings → Appearance**, from Open-Meteo, no key needed.

| Widget | Sizes | Data | Closed |
|---|---|---|---|
| Weather | S M | Open-Meteo, at most every 30 min | Works |
| 7-Day Forecast | M | Open-Meteo | Works |
| Sunrise & Sunset | S M | Open-Meteo | Works |
| Feels Like / Wind / UV / Rain | S | Open-Meteo; pick one in Edit | Works |
| Air Quality | S | Open-Meteo air quality (US AQI, plus pollen where it's reported) | Works |

### Information

| Widget | Sizes | Data | Closed |
|---|---|---|---|
| Headlines | M L | Any RSS or Atom feed URL set in Edit (Hacker News by default) | Works |
| Currency Rates | S M | Frankfurter (European Central Bank rates); base and currencies in Edit | Works |
| Stocks & Crypto | S M | CoinGecko for crypto; stocks need a free Finnhub key in **Settings → Appearance → Finnhub** | Works |
| Quote of the Day | S M | 60 public-domain quotes built into SuperDock | Works |

### Health

From your iPhone, through a Shortcut you set up once: see [iPhone health Shortcut](iphone-health-shortcut.md). Sleep and weight can also be typed in **Settings → Appearance → Health**.

| Widget | Sizes | Data | Closed |
|---|---|---|---|
| Steps | S | Today's steps against your goal | Shows the last import |
| Sleep | S M | Last night and the past week | Shows the last import |
| Heart Rate | S | Resting heart rate and its week | Shows the last import |
| Activity | S M | Move, exercise and stand | Shows the last import |
| Weight | S M | Latest weight and the 30-day trend | Shows the last import |

### System

| Widget | Sizes | Data | Closed |
|---|---|---|---|
| Battery | S M | Read by the widget | Works |
| Disk | S M | Read by the widget | Works |
| Uptime | S M | Read by the widget | Works |
| Thermal | S | Read by the widget | Works |
| CPU | S M | SuperDock, the last hour | Open SuperDock |
| Memory | S M | SuperDock | Open SuperDock |
| Network | S M | SuperDock, the last hour | Open SuperDock |
| Device Batteries | S M | SuperDock reads Bluetooth keyboards, mice and AirPods at most every 10 min | Open SuperDock |

### Media, files and controls

| Widget | Sizes | Data | Closed |
|---|---|---|---|
| Now Playing | S M | SuperDock, any player | Open SuperDock |
| Quick Actions | S M | SuperDock runs them; pick actions in Edit | Open SuperDock |
| Wi-Fi | S | SuperDock; tap to turn Wi-Fi on or off | Open SuperDock |
| Folder / Smart Stack | S M | SuperDock: Downloads, Desktop or recent files, picked in Edit | Open SuperDock |
| App Launcher | M | SuperDock: your Dock's apps | Open SuperDock |
| Photo Frame | S M L | Up to 20 photos from a folder set in **Settings → Appearance → Photo Frame**, one an hour | Works with photos already copied |

### Developer and fun

| Widget | Sizes | Data | Closed |
|---|---|---|---|
| Git Status | M | SuperDock reads the repository set in **Settings → Appearance** | Open SuperDock |
| Local Ports | M | SuperDock lists the ports open on this Mac | Open SuperDock |
| UUID | S M | Made in the widget; tap to copy | Works |
| Password Generator | S M | Made in the widget; length in Edit; tap to copy | Works |
| Dice / Coin Flip | S | Made in the widget | Works |
| Magic 8 Ball | S M | Made in the widget | Works |

## Themes

Every widget has a theme in Edit: **Automatic** (follows light and dark mode), **Dark**, **Light**, **Paper**, or your own from **Settings → Appearance → Desktop widget themes** (a picture or a color/gradient, light or dark text, and a dim slider). Pictures and colors show when **Widget style** is **Full-color** in System Settings → Desktop & Dock. In the other styles macOS draws its own background.

## Permissions

SuperDock asks for a permission only when you place a widget that needs it, and explains why before macOS asks.

| Permission | For |
|---|---|
| Calendars | Up Next, Agenda |
| Reminders | Reminders |
| Contacts | Birthdays, Favorite Contacts |
| Notifications | Pomodoro, Timer and Break Reminder alerts |

If you say no, the widget shows **Grant access**. Tap it, or go to **Settings → Appearance → Desktop widget permissions**. If macOS has stopped asking, that button opens the right page of System Settings.

## Privacy

Everything stays on your Mac. What SuperDock writes for the widgets is in `~/Library/Application Support/SuperDock/Widgets/`, one JSON file per area, and you can open any of them:

- **Calendar:** the next 48 hours of events: title, time, location, calendar color and any meeting link. Never the notes.
- **Birthdays:** names, month and day only. No years, no other contact details.
- **Favorite contacts:** only the people you picked, with their phone number and email.
- **App Time Today:** app names and minutes. 30 days are kept.
- **Health:** a copy of what your iPhone's Shortcut exported, plus anything you typed in Settings.
- **The Finnhub key** is stored as plain text in `keys.json`. It's a free, read-only market-data key.

The widgets contact only Open-Meteo, Frankfurter, CoinGecko, Finnhub (if you add a key), and the feed URL you choose for Headlines. They contact them only while a widget that uses them is on your desktop. No analytics.

## Troubleshooting

| Problem | Fix |
|---|---|
| No SuperDock widgets in **Edit Widgets** | Open SuperDock once. For an unsigned build, also run `xattr -dr com.apple.quarantine /Applications/SuperDock.app` and open it again |
| A widget says **Open SuperDock** | It gets its data from SuperDock (see [Every widget](#every-widget)). Open SuperDock; it can run with the bar hidden |
| A time in amber ("as of 9:41") | The last fetch failed, or SuperDock has been closed a while. It updates on its own once it can |
| **Grant access** won't go away | Turn SuperDock on in System Settings → Privacy & Security → Calendars, Reminders or Contacts |
| Health widgets say **No health data** | Set up the [iPhone health Shortcut](iphone-health-shortcut.md), or type sleep and weight in Settings |
| A picture theme shows as grey glass | Set **Widget style** to **Full-color** in System Settings → Desktop & Dock |
````

- [ ] **Step 2: Check the count and the links**

Run:
```bash
grep -cE '^\| (AI Limits|Coding Agents|Date|Clock|World Clock|Analog Clock|Progress|Week Number|Moon Phase|Month Calendar|Countdown|Time-Zone Planner|Pomodoro|Timer|Stopwatch|Water|Quick Note|To-Do|Top 3 Today|Focus Stats|Habits|Mood|Break Reminder|App Time Today|Shortcuts Launcher|Up Next|Agenda|Reminders|Birthdays|Favorite Contacts|Weather|7-Day Forecast|Sunrise & Sunset|Feels Like / Wind / UV / Rain|Air Quality|Headlines|Currency Rates|Stocks & Crypto|Quote of the Day|Steps|Sleep|Heart Rate|Activity|Weight|Battery|Disk|Uptime|Thermal|CPU|Memory|Network|Device Batteries|Now Playing|Quick Actions|Wi-Fi|Folder / Smart Stack|App Launcher|Photo Frame|Git Status|Local Ports|UUID|Password Generator|Dice / Coin Flip|Magic 8 Ball) \|' docs/desktop-widgets.md
grep -cE "^\s+[A-Za-z0-9]+DesktopWidget\(\)$" SuperDockWidgets/SuperDockWidgets.swift
```
Expected: `64` then `64` (doc rows, then widgets registered in the bundle).

- [ ] **Step 3: Check every "Settings → …" path in the doc against the app**

Run: `grep -o 'Settings → [A-Za-z ]*→ [A-Za-z ]*' docs/desktop-widgets.md | sort -u`, then check each against `SuperDock/Settings/PersonalizationSettings.swift:121-127` and the section headers in `DesktopWidgetMoreSettings.swift`. Fix the doc where a name differs. The app's names are the truth.

---

### Task 2: iPhone health Shortcut guide, linked from Settings

**Files:**
- Create: `docs/iphone-health-shortcut.md`
- Modify: `SuperDock/Settings/DesktopWidgetMoreSettings.swift` (the `HealthSection` footer, about line 174)

**Interfaces:**
- Consumes: the format `HealthExport` parses (`SuperDock/DesktopWidgets/HealthFiles.swift:10-35`): ISO 8601 `exportedAt`, `version` 1, and every metric optional. The file must be at `~/Library/Mobile Documents/com~apple~CloudDocs/SuperDock/health.json` (`HealthFeed.source`).

- [ ] **Step 1: Write the guide** with exactly this content:

````markdown
# iPhone health Shortcut

SuperDock's Steps, Sleep, Heart Rate, Activity and Weight widgets show data from your iPhone's Health app. macOS has no Health app, so a Shortcut on your iPhone saves a small file to iCloud Drive, and SuperDock on your Mac picks it up within 15 minutes.

You build the Shortcut once (about 10 minutes), then an automation runs it on its own. Only the numbers below are exported: no samples, sources or locations. The file stays in your iCloud Drive and on your Mac.

**You need:** an iPhone signed in to the same Apple Account as your Mac, with iCloud Drive turned on for both, and SuperDock running on the Mac with a health widget placed.

## 1. Start with steps only

Build this first and check it works on your Mac before adding more.

1. Open **Shortcuts** on your iPhone → **+**. Name the shortcut **SuperDock Health**.
2. Add **Find Health Samples**. Set **Type** to **Steps** and **Start Date** to **is today**.
3. Add **Get Details of Health Sample**, and set it to **Value**.
4. Add **Calculate Statistics**, and set it to **Sum**.
5. Add **Round Number**, set to **Ones place**. Tap the variable it produces and **Rename** it `steps`.
6. Add **Current Date**, then **Format Date**: **Date Format** → **ISO 8601**, and turn on **Include Time**. Rename its result `when`.
7. Add **Text**, and type this, inserting the variables (tap above the keyboard to insert one) where the names are:

   ```
   {"version": 1, "exportedAt": "when", "stepsToday": steps}
   ```

   `when` stays inside its quotes; `steps` has none.
8. Add **Save File**. Turn **Ask Where to Save** off. Tap the folder: choose **iCloud Drive** (not the Shortcuts folder), and type `SuperDock/health.json` as the subpath. Turn **Overwrite If File Exists** on.
9. Tap ▶︎. The first time, allow Shortcuts to read Steps from Health.

On your Mac, `~/Library/Mobile Documents/com~apple~CloudDocs/SuperDock/health.json` should appear within a minute. Place the **Steps** widget; it shows the steps within 15 minutes, and "as of" the time you ran the Shortcut.

## 2. Add the rest

Each metric is optional: anything you leave out simply isn't shown. Before the **Text** action, add these:

| Key | Unit | Shortcut steps |
|---|---|---|
| `activeEnergyKcalToday` | kcal | As steps 2–5, with **Type** **Active Energy** |
| `exerciseMinutesToday` | minutes | As steps 2–5, with **Type** **Exercise Minutes** |
| `standHoursToday` | hours | As steps 2–5, with **Type** **Stand Hours**. If your iPhone doesn't list it, leave it out |
| `restingHeartRateLast7` | bpm, 7 values, oldest first | **Find Health Samples**: **Type** **Resting Heart Rate**, **Start Date** **is in the last 7 days**, **Sort by** **Start Date**, **Order** **Oldest First**. Then **Get Details of Health Sample** → **Value**, then **Combine Text** with **Custom** separator `,` |
| `sleepHoursLast7` | hours a night, oldest first | **Find Health Samples**: **Type** **Sleep**, **Start Date** **is in the last 7 days**, **Group By** **Day**, **Sort by** **Start Date**, **Order** **Oldest First**. Then **Get Details of Health Sample** → **Duration**, convert to hours, round to one decimal, and **Combine Text** with `,` |
| `weightKgLast30` | kg, oldest first | **Find Health Samples**: **Type** **Weight**, **Start Date** **is in the last 30 days**, **Sort by** **Start Date**, **Order** **Oldest First**. Then **Get Details** → **Value**, **Convert Measurement** to **kilograms** if needed, then **Combine Text** with `,` |

Then change the **Text** action to this, inserting the matching variables:

```
{"version": 1, "exportedAt": "when", "stepsToday": steps, "activeEnergyKcalToday": energy,
 "exerciseMinutesToday": exercise, "standHoursToday": stand,
 "sleepHoursLast7": [sleep], "restingHeartRateLast7": [heart], "weightKgLast30": [weight]}
```

Lists go inside `[ ]`; single numbers don't. A finished file looks like this:

```json
{"version": 1, "exportedAt": "2026-12-01T09:00:00+05:30", "stepsToday": 5234, "activeEnergyKcalToday": 420,
 "exerciseMinutesToday": 22, "standHoursToday": 8,
 "sleepHoursLast7": [7.2, 6.8, 7.5, 6.1, 8.0, 7.1, 6.9], "restingHeartRateLast7": [58, 57, 59, 60, 58, 57, 56],
 "weightKgLast30": [71.4, 71.2]}
```

## 3. Run it on its own

1. In **Shortcuts** → **Automation** → **+** → **Time of Day**. Pick a time, for example 7:00, set **Repeat** to **Daily**, and choose **Run Immediately**.
2. Pick **SuperDock Health**.
3. Add more automations for more updates in a day (for example 12:00, 17:00, 21:00), or use **Charger** → **Is Connected**.

## If it doesn't work

| Problem | Fix |
|---|---|
| No file on the Mac | Check that **Save File** points to **iCloud Drive/SuperDock**, not **Shortcuts/SuperDock**. In Finder, open iCloud Drive and look for the **SuperDock** folder |
| SuperDock says "Your iPhone's health export couldn't be read" | Open the file in TextEdit. Common causes: a missing comma or quote in the Text action, or a number written as `7,2`. If your region uses a decimal comma, add **Replace Text** (`,` → `.`) on each number before it's combined |
| The widget shows old numbers | The widget shows when the export was made. Run the Shortcut by hand to check, and look at the automation's settings |
| Sleep shows more than 24 hours | The **Group By** **Day** setting is missing, so every sleep stage was added up separately |
````

- [ ] **Step 2: Check the sample file parses as JSON**

Run:
```bash
awk '/^```json$/{f=1;next} /^```$/{f=0} f' docs/iphone-health-shortcut.md > "$TMPDIR/health-sample.json"
plutil -convert xml1 -o /dev/null "$TMPDIR/health-sample.json" && echo OK
```
Expected: `OK`. `plutil` accepts JSON input and fails on bad JSON.

- [ ] **Step 3: Link the guide from Settings**

In `SuperDock/Settings/DesktopWidgetMoreSettings.swift`, replace the `HealthSection` footer:

```swift
        } footer: {
            Text("Steps, heart rate and activity come from your iPhone: see \"iPhone health shortcut\" in SuperDock's docs.")
                .font(.caption).foregroundStyle(.secondary)
        }
```

with:

```swift
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                Text("Steps, heart rate and activity come from your iPhone, through a Shortcut you set up once.")
                Link("How to set up the iPhone Shortcut", destination: Self.guide)
            }
            .font(.caption).foregroundStyle(.secondary)
        }
```

and add to `HealthSection`, next to `usesPounds`:

```swift
    private static let guide = URL(string: "https://github.com/apurvamukherjee/SuperDoc/blob/main/docs/iphone-health-shortcut.md")
        ?? URL(fileURLWithPath: "/")
```

The `?? URL(fileURLWithPath: "/")` fallback matches `SettingsView.swift:349`.

- [ ] **Step 4: Build and lint**

Run:
```bash
xcodebuild build -project SuperDock.xcodeproj -scheme SuperDock -configuration Debug -derivedDataPath build/dd 2>&1 | grep -E "error:|BUILD (SUCCEEDED|FAILED)"
swiftlint lint --quiet; echo "lint exit $?"
```
Expected: `** BUILD SUCCEEDED **`, `lint exit 0`.

- [ ] **Step 5: Owner builds the Shortcut on an iPhone (manual; needs the owner)**

Follow the guide word for word on a real iPhone. Each Shortcuts label in the guide (for example **Group By**, **Stand Hours**, the Save File subpath) was written from Shortcuts' documented actions, not on a device.
- Fix every step that reads differently on the iPhone, and note the iOS version tested at the end of the guide.
- If **Group By** isn't offered for Sleep, replace the sleep row with a 7-pass **Repeat** that filters each day. If that's too long for the guide, drop `sleepHoursLast7` from the guide and say sleep is typed in Settings.
- Check: the Mac file appears, all five health widgets fill in, and a deliberately broken file (delete one quote) makes SuperDock say "couldn't be read" once.

---

### Task 3: README and pictures

**Files:**
- Modify: `README.md` (§9 Desktop widgets, the Features → "Make it yours" desktop line, Privacy)
- Modify: `docs/ai-data-sources.md:7`
- Create: `docs/images/ui/desktop-widgets-more.jpg`
- Replace: `docs/images/ui/desktop-widgets.jpg`

- [ ] **Step 1: Render the pictures**

Run:
```bash
xcodebuild build -project SuperDock.xcodeproj -scheme SuperDock -configuration Debug -derivedDataPath build/dd -quiet
build/dd/Build/Products/Debug/SuperDock.app/Contents/MacOS/SuperDock -renderGallery build/gallery
ls build/gallery | grep -i desktop
```
Expected: `sheet-desktop.png` (the 1.1 sheet), `sheet-desktop-ports.png` and `sheet-desktop-new.png`.

Then:
```bash
sips -s format jpeg -s formatOptions 80 build/gallery/sheet-desktop-ports.png --out docs/images/ui/desktop-widgets.jpg
sips -s format jpeg -s formatOptions 80 build/gallery/sheet-desktop-new.png --out docs/images/ui/desktop-widgets-more.jpg
ls -l docs/images/ui/desktop-widgets*.jpg
```
Open both pictures and look at them. If a file is over 1.5 MB, re-run with `formatOptions 70`. If a sheet is wider than 3000 px, add `-Z 3000`. Check that no real personal data shows: the samples are made up, but look anyway.

- [ ] **Step 2: Replace README §9.** Replace everything from the `## 9. Desktop widgets` line up to (but not including) `## 10. Design rules` with:

```markdown
## 9. Desktop widgets

64 desktop widgets: the bar's own tiles, plus 26 made for the desktop, among them Up Next with a Join button, Agenda, Reminders, Habits, Mood, Top 3 Today, Headlines, Currency, Stocks & Crypto, Air Quality, Photo Frame and health from your iPhone. Add them from the desktop: right-click → **Edit Widgets** → search "SuperDock". Right-click a placed widget → **Edit** to pick its theme and settings.

You can run SuperDock as **desktop widgets only**: untick **Show Bar** in the menu bar, or pick it when SuperDock first opens. With no bar, there's no Accessibility prompt and almost no CPU use.

Many widgets keep working when SuperDock isn't running: clocks, timers, Water, Habits, weather, headlines, rates, AI Limits and Coding Agents. Those that need SuperDock to read something for them (CPU, Now Playing, your calendar) show **Open SuperDock**. Every widget, its data source and what it does with SuperDock closed: [docs/desktop-widgets.md](docs/desktop-widgets.md).

Themes are **Automatic**, **Dark**, **Light** and **Paper**, plus your own from a picture or a color/gradient in **Settings → Appearance → Desktop widget themes**. Pictures and colors show when **Widget style** is **Full-color** (System Settings → Desktop & Dock).

<img src="docs/images/ui/desktop-widgets.jpg" alt="The bar's tiles as desktop widgets, small and medium, in dark and light" width="100%">

<img src="docs/images/ui/desktop-widgets-more.jpg" alt="The 26 desktop-only widgets, among them calendar, reminders, habits, mood, headlines, markets, health and a photo frame, in dark and light" width="100%">
```

- [ ] **Step 3: Update the "Make it yours" line.** Replace:

```markdown
- **Desktop widgets**: AI Limits, Coding Agents and Date on your desktop, themed with your own pictures and colors
```
with:
```markdown
- **Desktop widgets**: 64 of them, themed with your own pictures and colors, with or without the bar ([list](docs/desktop-widgets.md))
```

- [ ] **Step 4: Update Privacy.** Add these rows to the end of the README's privacy table:

```markdown
| Calendar, reminders and contacts, only for widgets you place | sends calendar, contact or health data anywhere |
| Health numbers your own iPhone Shortcut exports | |
```

Then replace this paragraph:

```markdown
The desktop widgets are sandboxed and can only read the AI status files and SuperDock's own folder, read-only. Each permission is only requested when a feature that needs it is turned on. Screen Recording is only for window previews; Automation is only for Quick Actions and Now Playing cover art.
```
with:
```markdown
The desktop widgets are sandboxed: they can read the AI status files and use SuperDock's own folder, and they go online only for the widgets that fetch something (weather, rates, markets, headlines), only while those are placed. Each permission is only requested when a feature that needs it is turned on: Calendars, Reminders and Contacts only for those widgets, Screen Recording only for window previews, Automation only for Quick Actions and Now Playing cover art. Details: [docs/desktop-widgets.md#privacy](docs/desktop-widgets.md#privacy).
```

- [ ] **Step 5: Fix `docs/ai-data-sources.md:7`.** Replace `…and `~/Library/Application Support/SuperDock/`, read-only (`SuperDockWidgets/SuperDockWidgets.entitlements`).` with `…and, read-write, `~/Library/Application Support/SuperDock/` (`SuperDockWidgets/SuperDockWidgets.entitlements`).` Keep the rest of the line.

- [ ] **Step 6: Check the links**

Run:
```bash
for f in docs/desktop-widgets.md docs/iphone-health-shortcut.md docs/images/ui/desktop-widgets.jpg docs/images/ui/desktop-widgets-more.jpg; do test -f "$f" && echo "ok $f" || echo "MISSING $f"; done
grep -n "57 widgets\|widgets-57" README.md
```
Expected: four `ok` lines. The 57 matches are the bar's count (badge and Features heading). Leave them.

---

### Task 4: 1.2 release notes, `release.sh` cleanup, releasing doc

**Files:**
- Modify: `packaging/release-notes.md` (new "What's new in 1.2" above 1.1)
- Modify: `scripts/release.sh` (after the `ditto` that copies the app into `$DIST`)
- Modify: `docs/releasing.md` ("Each release")

- [ ] **Step 1: Release notes.** In `packaging/release-notes.md`:
  - Change the intro paragraph's first sentence to: `A free, native companion for your Mac's Dock, or your desktop: live widgets, your AI usage limits (Claude Code, Codex), a coding-agents board, window switching, clipboard history and more. No accounts, no analytics.`
  - Insert above `### What's new in 1.1`:

```markdown
### What's new in 1.2

- **64 desktop widgets.** Every bar tile now comes as a desktop widget, plus 26 new ones made for the desktop: Up Next (with a Join button for Zoom, Meet and Teams), Agenda, Reminders, Birthdays, Countdown, a Time-Zone Planner, Habits, Mood, Top 3 Today, Focus Stats, Break Reminder, App Time Today, Shortcuts, Favorite Contacts, Headlines, Currency, Air Quality, Quote of the Day, Stocks & Crypto, a Photo Frame, Device Batteries, and Steps, Sleep, Heart Rate, Activity and Weight from your iPhone. Right-click the desktop → **Edit Widgets** → search "SuperDock".
- **Desktop widgets only.** Don't want the bar? Untick **Show Bar** in the menu bar, or pick **Desktop widgets only** when SuperDock first opens. No Accessibility prompt, almost no CPU.
- **Many widgets work with SuperDock closed:** clocks, timers, Water, To-Do, Habits, weather, headlines, rates and more. The rest say **Open SuperDock**. [Which is which](https://github.com/apurvamukherjee/SuperDoc/blob/main/docs/desktop-widgets.md).
- **Health from your iPhone** through a Shortcut you set up once ([guide](https://github.com/apurvamukherjee/SuperDoc/blob/main/docs/iphone-health-shortcut.md)). Nothing leaves your iCloud Drive and your Mac.
- Calendars, Reminders and Contacts are asked for only when you place a widget that needs them, with an explanation first.
- Stocks need a free Finnhub key (**Settings → Appearance → Finnhub**); crypto works without one.
- **Fixed:** if SuperDock crashed while replacing the Dock, the Dock could stay hidden. It now comes back at the next launch.
```

- [ ] **Step 2: Check the notes render with a version**

Run: `sed "s/{VERSION}/1.2.0/g" packaging/release-notes.md | head -20`
Expected: `## SuperDock 1.2.0`, then the new intro and the 1.2 section.

- [ ] **Step 3: `release.sh` unregisters its intermediate copy.** After the line `ditto "$BUILD/Build/Products/Release/SuperDock.app" "$APP"`, add:

```bash
# The intermediate copy can't launch (Sparkle refuses its signature), but Xcode registered it with LaunchServices, so
# superdock:// links could be routed to it.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
  -u "$BUILD/Build/Products/Release/SuperDock.app"
```

- [ ] **Step 4: `docs/releasing.md`.** In "Each release", after `Afterwards, commit the updated cask, and copy it into the tap repo.`, add:

```markdown
`release.sh` deletes and recreates `build/dist`. For a local test build, move a DMG you want to keep out of `build/dist` first, and revert `packaging/homebrew/superdock.rb` afterwards (`git checkout packaging/homebrew/superdock.rb`), since the test checksum isn't a published one.
```

- [ ] **Step 5: Test build**

Run:
```bash
mv build/dist build/dist-1.1.0
scripts/release.sh 1.2.0-rc1
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -dump | grep -c "build/release/Build/Products/Release/SuperDock.app"
git checkout packaging/homebrew/superdock.rb
mv build/dist build/dist-1.2.0-rc1 && mv build/dist-1.1.0 build/dist
```
Expected: the script ends with `✓ …/SuperDock-1.2.0-rc1.dmg`, and the `grep -c` prints `0`.

Then check what the DMG carries:
```bash
codesign -d --entitlements - build/dist-1.2.0-rc1/SuperDock.app 2>/dev/null | grep -E "calendars|addressbook"
codesign -d --entitlements - build/dist-1.2.0-rc1/SuperDock.app/Contents/PlugIns/SuperDockWidgets.appex 2>/dev/null | grep -E "read-write|network.client"
/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" build/dist-1.2.0-rc1/SuperDock.app/Contents/Info.plist
```
Expected: both personal-information entitlements, both appex entitlements, and `1.2.0-rc1`.

---

### Task 5: Final verification, then the release (owner's go needed)

- [ ] **Step 1: Full tests and lint**

Run:
```bash
xcodebuild test -project SuperDock.xcodeproj -scheme SuperDock -destination 'platform=macOS' -derivedDataPath build/dd 2>&1 | grep -E "error:|✘|Test run with|TEST (SUCCEEDED|FAILED)"
swiftlint lint --quiet; echo "lint exit $?"
```
Expected: `✔ Test run with 158 tests in 43 suites passed`, `** TEST SUCCEEDED **`, `lint exit 0`.

- [ ] **Step 2: Update the records.**
  - `docs/superpowers/plans/2026-12-01-desktop-widgets-00-index.md`: Part 4 row → the file name and "Done YYYY-MM-DD (inline); release pending owner's go".
  - `docs/superpowers/desktop-widgets-full-plan.md`: add `§1.7 Part 4 results` (what changed, the test and lint output, the rc build folder, and whether the iPhone guide was checked on a device), and set "Next action".

- [ ] **Step 3: Stop and hand over.** Report to the owner:
  - The open UI checks: full plan §1.4, §1.5 and §1.6, and Task 2 Step 5 (the guide on an iPhone).
  - That nothing is committed.
  - The release commands below.

  Don't run them until the owner says so.

- [ ] **Step 4: Release (only after the owner's explicit go-ahead in the session, with the UI checks done and the work committed by or for the owner)**

Run:
```bash
mv build/dist build/dist-1.1.0
scripts/release.sh 1.2.0 --publish-unsigned   # or --publish with SIGNING_IDENTITY and NOTARY_PROFILE set
```
Expected: `✓ …/SuperDock-1.2.0.dmg` and a new GitHub release `v1.2.0`.

Then:
  1. `git diff packaging/homebrew/superdock.rb`: version `1.2.0`, a new sha256. The owner commits it ("Point Homebrew cask at the v1.2.0 DMG checksum", as for 1.1.0) and copies it to the tap repo's `Casks/superdock.rb`.
  2. Check the published DMG on this Mac: download it from the release page, open it, drag to Applications, open it once, place a few widgets.
````
