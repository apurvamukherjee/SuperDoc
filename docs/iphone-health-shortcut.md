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
