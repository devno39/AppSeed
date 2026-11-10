# Pattern: Widgets that survive StandBy and the tinted Home Screen

## Problem

A widget renders in more places than the Home Screen you test on. StandBy, the tinted Home
Screen and the clear Home Screen all **drop the container background** — and they do it
differently:

| Surface | Container background | Rendering mode |
|---|---|---|
| Home Screen (default) | shown | `.fullColor` |
| StandBy (day) | dropped | `.fullColor` |
| Tinted / clear Home Screen | dropped | `.accented` |
| Lock Screen / StandBy night | dropped | `.vibrant` |

Anything placed in `containerBackground(for: .widget)` is gone on three of the four. A photo or
drawing put there as "the background" leaves an empty widget in StandBy. And in accented mode
iOS paints images by their alpha: an opaque photo becomes one flat tinted slab.

## Mechanism

1. **Detect StandBy-day from the environment, not a flag:**
   `!showsWidgetContainerBackground && widgetRenderingMode == .fullColor` (`\.isStandByDay`).
2. **Backgrounds go through one modifier** that sets the container background *and*, in
   StandBy-day only, draws the same view behind the content. Accented modes get no copy — the
   system wants its own tint there.
3. **Real content is content.** Lay images in the view tree, clipped to
   `ContainerRelativeShape` (concentric with the system corner), and mark them
   `.widgetAccentedRenderingMode(.desaturated)` so they still read when tinted.
4. **A filled image lies about its size** — wrap it in `Color.clear.overlay { image }` so the
   clear view owns the frame.
5. Hide 8–9 pt lines under `isStandByDay`; StandBy is read from across a room.

## Traps nearby

- `Text(date, style: .time)` does **not** tick in a widget. A visible clock needs one timeline
  entry per minute (`WidgetTimeline.minutes`), a few hours deep.
- The Lock Screen is vibrant monochrome: hierarchy from opacity and weight only, no
  `WidgetColors` (`LockWidgetKit.swift`).

## Where it lives

`AppSeedWidgets/WidgetHelpers.swift` (`widgetBackground { }`, `widgetImage`, `isStandByDay`,
`WidgetTimeline`), `AppSeedWidgets/LockWidgetKit.swift`, rules in `AppSeedWidgets/README.md`.
Test each widget in all four rows of the table above. The simulator covers the tinted and clear
Home Screens and the Lock Screen; StandBy needs a device on a charger (CoupleOS faked it in debug
builds by forcing `isStandByDay` and a black container background).
