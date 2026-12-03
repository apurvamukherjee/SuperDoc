# Desktop widgets

SuperDock has 64 macOS desktop widgets. Most are the bar's own tiles; 26 exist only on the desktop. To add one, right-click the desktop → **Edit Widgets** → search "SuperDock". To change one, right-click it → **Edit "…"** to pick its theme and settings. Clicking a widget opens the app it's about: Calendar for clocks and dates, Weather for weather, Activity Monitor for CPU and memory, the folder for Stack, Git Status and Photo Frame, and SuperDock for the rest.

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
| Favorite Contacts | S M | Contacts you pick in **Settings → Appearance → Favorite contacts**; each widget can show a subset (Edit Widget → People); call, FaceTime or message | Open SuperDock |

### Weather and the outdoors

Each picks its own city and units in Edit Widget (type to search); left empty, it uses the city set in **Settings → Appearance**. From Open-Meteo, no key needed.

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
| Stocks & Crypto | S M | CoinGecko for crypto; stocks need a free Finnhub key in **Settings → Appearance → Stocks** | Works |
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
| Photo Frame | S M L | Up to 20 photos from a folder set in **Settings → Appearance → Photo Frame folder**, one an hour | Works with photos already copied |

### Developer and fun

| Widget | Sizes | Data | Closed |
|---|---|---|---|
| Git Status | M | SuperDock reads the repositories added in **Settings → Appearance**; each widget picks one in Edit Widget | Open SuperDock |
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
