## SuperDock {VERSION}

A free, native companion for your Mac's Dock, or your desktop: live widgets, your AI usage limits (Claude Code, Codex), a coding-agents board, window switching, clipboard history and more. No accounts, no analytics.

**Requires macOS 14 Sonoma or later.** Runs natively on both Apple silicon and Intel Macs.

### Install

1. Download **SuperDock-{VERSION}.dmg** below and open it.
2. Drag **SuperDock** into **Applications**.
3. Open SuperDock from Applications. The welcome window walks you through choosing where the bar goes, allowing Accessibility (needed to attach the bar to the Dock), and picking your first widgets.

Or with Homebrew: `brew install --cask apurvamukherjee/tap/superdock`

### What's new in 1.3.2

- **Coding Agents widget, redesigned.** Flat rows in a code-style font. Each session shows its project, then the tool, session name and where it runs (for example `claude · superdock-a9 · VS Code`), so two sessions in one project are easy to tell apart. A session waiting on you shows why (such as `permission`) and a **NEEDS YOU** tag. Working sessions show a timer that counts up every second, and a ring that sweeps around once a minute.
- **New Large size** for Coding Agents, with up to seven sessions.
- **Fixed:** the Coding Agents widget could take up to 10 minutes to show a session finishing or going idle. It now updates within a minute of any change.

### What's new in 1.3.1

- **Fixed:** with an auto-hiding Dock, the bar still dipped or slid away with the Dock when you moved onto it. On macOS 26 the Dock floats a little above the screen edge, which 1.3 mistook for the Dock still being out. The bar now stays put while the pointer is on it, between it and the Dock, or below the Dock, and slides away once the pointer leaves. It also no longer gets stuck just off the screen edge.

### What's new in 1.3

- **Click a widget to open its app.** Clocks and dates open Calendar, weather opens Weather, CPU and memory open Activity Monitor, Battery and Wi-Fi open their Settings pane, Stack, Git Status and Photo Frame open their folder. Buttons inside widgets work as before.
- **Settings per widget, in Edit Widget.** Right-click a widget → Edit:
  - Weather, 7-Day, Sunrise & Sunset, Feels Like and Air Quality: **City** (type to search) and **°C/°F**, so you can have one widget per city.
  - Steps: your own **daily goal**.
  - Git Status: which **repository**. Add several in Settings → Appearance.
  - Photo Frame: which **folder**. Add several in Settings → Appearance.
  - Favorite Contacts: which **people**.
  
  Left empty, each uses what's set in SuperDock Settings.
  
  **If you placed one of these widgets before 1.3, it shows gray placeholder bars after updating.** macOS can't carry its old settings over to the new options. Right-click it → **Remove Widget**, then add it again from Edit Widgets. This only has to be done once.
- **Fixed:** with an auto-hiding Dock, moving the pointer from the Dock up to the bar made the bar slide away with the Dock. It now stays while the pointer is on its way to it or over it, and leaves once the pointer moves away.

### What's new in 1.2.3

- **Fixed:** after updating SuperDock, its desktop widgets could stay black, in Edit Widgets and on the desktop. Updates now take effect at once. If you're on 1.2.1 or 1.2.2 and your widgets are black, installing 1.2.3 fixes them.

### What's new in 1.2.2

- **Fixed:** the Coding Agents widget no longer logs a SwiftUI fault ("ID type is not Encodable") every time it redraws.

### What's new in 1.2.1

- **Homebrew works.** `brew install --cask apurvamukherjee/tap/superdock` installs SuperDock and clears the first-launch block for you, and `brew upgrade` picks up new versions.
- **Uninstalling puts your Dock back.** If SuperDock was replacing the Dock and had crashed, `brew uninstall` now restores your Dock settings instead of leaving the Dock hidden.
- The app and widgets are the same as 1.2.

### What's new in 1.2

- **64 desktop widgets.** Every bar tile now comes as a desktop widget, plus 26 new ones made for the desktop: Up Next (with a Join button for Zoom, Meet and Teams), Agenda, Reminders, Birthdays, Countdown, a Time-Zone Planner, Habits, Mood, Top 3 Today, Focus Stats, Break Reminder, App Time Today, Shortcuts, Favorite Contacts, Headlines, Currency, Air Quality, Quote of the Day, Stocks & Crypto, a Photo Frame, Device Batteries, and Steps, Sleep, Heart Rate, Activity and Weight from your iPhone. Right-click the desktop → **Edit Widgets** → search "SuperDock".
- **Desktop widgets only.** Don't want the bar? Untick **Show Bar** in the menu bar, or pick **Desktop widgets only** when SuperDock first opens. No Accessibility prompt, almost no CPU.
- **Many widgets work with SuperDock closed:** clocks, timers, Water, To-Do, Habits, weather, headlines, rates and more. The rest say **Open SuperDock**. [Which is which](https://github.com/apurvamukherjee/SuperDoc/blob/main/docs/desktop-widgets.md).
- **Health from your iPhone** through a Shortcut you set up once ([guide](https://github.com/apurvamukherjee/SuperDoc/blob/main/docs/iphone-health-shortcut.md)). Nothing leaves your iCloud Drive and your Mac.
- Calendars, Reminders and Contacts are asked for only when you place a widget that needs them, with an explanation first.
- Stocks need a free Finnhub key (**Settings → Appearance → Stocks**); crypto works without one.
- **Fixed:** if SuperDock crashed while replacing the Dock, the Dock could stay hidden. It now comes back at the next launch.

### What's new in 1.1

- **Desktop widgets.** AI Limits, Coding Agents and Date now live on your desktop too, small and medium, drawn by the same tiles as the bar. Right-click the desktop → **Edit Widgets** → search "SuperDock".
- **Your own widget themes.** Pick Automatic, Dark, Light or Paper per widget, or make your own from a picture or a color/gradient in **Settings → Appearance**, with light or dark text and a dim slider for busy photos. Pictures and colors show when Widget style is Full-color (System Settings → Desktop & Dock).
- **Always current.** The widgets read your limits and sessions themselves, so they work even when SuperDock isn't running. While it is, the agents widget updates within a minute when an agent needs you.
- The widgets are sandboxed and can only read the AI status files and SuperDock's own folder.

### What's new in 1.0

SuperDock 1.0 is a complete redesign. Every tile, panel and window is rebuilt on one design system, so the bar finally looks like one product.

- **A new look for every widget.** All 57 widgets share one tile kit with four sizes, and scale with your Dock from tiny to huge. Beside a side Dock the bar turns vertical.
- **Four bar styles:** Liquid Glass, Frosted, Solid and the new cream-and-ink **Paper**, each in light and dark. Reduce Transparency is respected.
- **AI Limits and Coding Agents, redrawn.** Rings and fuel-gauge bars with an 80 % mark, and an agents board where "needs input" can't be missed.
- **Meet Limo,** SuperDock's mascot. Limo pops out of the bar when an agent finishes or needs you, when an app freezes, or when a limit is close. Choose Lively, Calm or Hidden in Settings.
- **New onboarding:** four short steps with a live preview of where the bar will sit.
- **New Settings window** with a sidebar and a widget gallery: live previews, size pills and your bar as a strip you can reorder.
- **Drag to reorder** tiles on the bar, and a native right-click menu for sizes.
- **Redesigned panels:** clipboard history, Copy Peek, the notch shelf, the ⌥Tab switcher, Dock previews, a new ⌃⌥1–9 HUD, and Launchpad.
- **Now Playing works with any player:** YouTube Music, Chrome and Safari tabs, Podcasts, Apple Music, Spotify and more, with artwork and progress.
- Plugin lists now show counts (points, votes) for Hacker News, Lobsters and DEV.

Your layout, profiles and settings carry over from 0.1.

Source code: MIT licensed. Report problems in [Issues](https://github.com/apurvamukherjee/SuperDoc/issues).
