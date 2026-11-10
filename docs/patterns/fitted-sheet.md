# Pattern: Fitted system sheet

## Problem

A hand-rolled bottom sheet (`overFullScreen` + a dimming view + a pan gesture + keyboard
maths) re-implements what UIKit already does, and gets the edges wrong: interactive dismissal
fights scroll views, the keyboard pushes the card off screen, and `onDismiss` fires zero times
(swipe) or twice (button + animation completion). A system `.medium` / `.large` detent fixes
those but leaves a short sheet half empty.

## Mechanism

Use the system sheet with one **custom detent whose height is the content's**:

```swift
modalPresentationStyle = .pageSheet
presentationController?.delegate = self
sheetPresentationController?.prefersGrabberVisible = true
sheetPresentationController?.detents = [
    .custom(identifier: .fitted) { context in
        height().map { min($0, context.maximumDetentValue) }   // nil = not laid out yet
    }
]
```

- `height()` measures the laid-out content (`systemLayoutSizeFitting`) — it is asked again on
  every invalidation, so it must be cheap and side-effect free.
- When the content changes height (validation message, keyboard), call
  `animateChanges { invalidateDetents() }` — `refitSheet()`.
- Content taller than `maximumDetentValue` is capped, so a form must sit in a scroll view that
  clips.
- **`onDismiss` exactly once:** a `dismiss(animated:completion:)` override reports programmatic
  closes (and passes through when it is only dismissing something presented on top), and
  `presentationControllerDidDismiss` reports swipes. A swipe never goes through the override, so
  the two never both fire.
- `isModalInPresentation = true` when a sheet needs an answer (no swipe-away).

Grabber, dimming, swipe, keyboard avoidance and the iOS 26 glass all come from iOS; routers
just `present(animated: true)`.

## Where it lives

`AppSeed/Extensions/UIViewController+Extension.swift` (`prepareFittedSheet`, `refitSheet`,
`.fitted`), `BottomSheetViewController` / `FormBottomSheetViewController` in `AppSeed/Base`.
See `AppSeed/Base/README.md` → sheets.
