# Pattern: Wide and foldable screens (iPhone Duo)

## Problem

A portrait-only phone app has always got away with pinning content to `superview`: on
every iPhone the safe area's sides are the screen's sides. A foldable breaks that in
three ways at once:

- **The sides are no longer free.** The outer screen keeps a system strip on the right
  (~84 pt: clock, indicators, bar buttons, a vertical tab bar), and it is there in split
  view too. Content pinned to `superview` runs under it.
- **The width is no longer a phone's.** The inner screen is ~1000 pt wide; a split-view
  window can be ~300 pt. A card stretched edge to edge at 1000 pt looks broken, and a
  layout that assumed ≥ 375 pt clips at 300.
- **The size changes while the screen is up.** Fold, unfold, turning the inner screen
  (it ignores a portrait lock) and split view all resize a live screen. Anything sized
  once — a page width, a grid column, a frame captured for a transition — is now wrong.

The tempting fix, a device or size check with a "wide" branch, multiplies every screen
by the number of branches and still misses the sizes nobody tested.

## Rules

1. **Background to the edge, content inside the safe area.** Colours, images and
   wallpapers fill the window; text, cards, grids and buttons stay inside
   `safeAreaLayoutGuide`. The system moves its own bars into the strip — do not
   customise them. Table views do this on their own (`insetsContentViewsToSafeArea`);
   flow layouts do not, so set `sectionInsetReference = .fromSafeArea`.
2. **One value, constraint priorities — no size branches.** Content sits in a column
   at most `CGFloat.maxContentWidth` (500 pt) wide, centred on the whole screen and only
   pulled left when it would touch the strip. That is a single set of constraints,
   `UIView.addContentColumn(maxWidth:)`:

   ```swift
   column.snp.makeConstraints {
       $0.top.bottom.equalToSuperview()
       $0.leading.greaterThanOrEqualTo(safeAreaLayoutGuide)   // required
       $0.trailing.lessThanOrEqualTo(safeAreaLayoutGuide)     // required
       $0.width.equalTo(safeAreaLayoutGuide).priority(760)    // as wide as allowed…
       $0.width.lessThanOrEqualTo(maxWidth)                   // …up to the cap
       $0.centerX.equalToSuperview().priority(.high)          // centred unless the strip forbids it
   }
   ```

   The width (760) outranks the centring (750), so when both cannot hold the column
   keeps its width and gives up the centre. On a normal iPhone nothing changes.
3. **Cards stay phone-sized; their number grows.** A wide screen shows more items, not
   bigger ones. `UICollectionView.gridItemWidth(spacing:phoneColumns:)` keeps the
   phone's column count and adds columns once an item would outgrow its size on the
   widest phone (`CGFloat.widestPhoneWidth`, 440 pt). A pane is never narrower than
   `CGFloat.narrowestPhoneWidth` (375 pt) — the screen it was designed on.
4. **Text is never clipped.** When space runs out, decorative imagery shrinks first;
   vertical scrolling is the last resort.
5. **Paging scrolls edge to edge.** Horizontal pages scroll at full window width; the
   side margin comes from the non-scrolling container, not from each cell's safe area.
6. **Showcase screens centre on the whole screen.** Splash, launch and login — static,
   visual, one bottom button — are centred on the window; nothing tappable goes under
   the strip. Every other screen follows rules 1–3.
7. **Every size can change at any moment.** Recompute on resize, never cache by device.

## What in the seed already follows this

| Piece | What it handles |
|---|---|
| `UIView.addContentColumn(maxWidth:)` | Rule 2's column, returned as a `UILayoutGuide` to pin content to |
| `CGFloat.maxContentWidth` / `widestPhoneWidth` / `narrowestPhoneWidth` / `scrollBottomInset` | The only numbers the rules need; `scrollBottomInset` is the gap between a tab's last card and the tab bar |
| `UICollectionView.gridItemWidth(spacing:phoneColumns:)` | Rule 3's column count, from the safe width |
| `ResizingFlowLayout` | The stock flow layout keeps the item sizes it already has after a resize; this one asks the delegate again (`invalidateFlowLayoutDelegateMetrics`) |
| `ZoomTransitionDelegate(currentSourceFrame:)` | A fold while a zoomed screen is up moves the source; the dismiss re-measures it and lays the destination out for the window as it is now |
| `SceneDelegate.setToWindow` | The root swap runs inside `performWithoutAnimation`: inside the cross-dissolve the new root's first layout otherwise animates in from a zero frame (it grows from the top-left corner) |
| `KeyboardDoneAccessory` | Starts at width 0 (the system sizes accessories) and pins its button to the safe area — `UIScreen.main.bounds` is the wrong screen on a foldable |
| `ConfettiView` | Autoresizes with the window |
| `CropImageView` | Resets the zoom before re-laying out on a resize; a frame set under the old zoom's transform comes out scaled |
| `BaseViewController` keyboard | `keyboardWillShow`/`Hide` always fire; `adjustsScrollForKeyboard = false` only skips the scroll inset, so a screen that follows the keyboard itself still hears of it |

## Traps

- `UIScreen.main.bounds` describes a screen, not your window. Use the view's own bounds
  or `view.window`.
- Split view puts the strip on the right of a ~300 pt window; do not assume "narrow
  means no strip".
- Do not assume a fixed right strip either: on the inner screen the safe area changes
  side with orientation.
- A frame captured at present time (a transition source, a carousel page width) is
  stale after a fold. Measure again when you need it.
- The fold line is reported as a system region, but verify its API in Xcode before
  relying on it. Keeping content in a centred column already keeps a two-column grid's
  gutter on the fold.

## Testing

No CLI build can fold a screen — run from Xcode on the foldable simulator and walk this
list on every screen you change:

| Layout | Look for |
|---|---|
| Outer screen | 84 pt strip on the right; nothing tappable under it |
| Inner, open | ~1000 pt, regular width: cards phone-sized, more columns |
| Inner, half folded | Nothing tappable on the fold |
| Fold ↔ unfold with the screen up | Content re-lays out; scroll position kept |
| Turn the inner screen | Same as above; the strip changes side |
| Split view (~300 pt) | Nothing clipped; the strip is still there |
| A normal iPhone | Unchanged |
| Largest text size | Text not clipped; scrolling only as a last resort |
