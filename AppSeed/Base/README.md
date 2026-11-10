# Base

The framework layer every scene and component builds on. All view controllers,
view models, routers, sheets, and UI primitives descend from here. Full standards
live in the root `CLAUDE.md`.

## Layout

```
Base/
├── MVVM-R/
│   ├── Scenes/          # BaseBuilder, BaseRouter, BaseViewController, BaseViewModel
│   └── BottomSheet/
│       ├── Sheet/       # BottomSheet bases (action sheets)
│       └── Form/        # FormBottomSheet bases (form sheets)
├── Controllers/         # BaseNavigationController, BaseTabbarController
├── Transitions/         # ZoomTransition
├── UI/                  # Base UI components + Form field library
│   └── Map/             # MapKit annotation kit
├── Constants/           # Typealias
└── Localizable/         # Localizable protocol + global Localizable.xcstrings
```

## MVVM-R

### BaseViewController
Generic over `ViewModel` and `Router` (init sets `router?.viewController = self`). Provides
an optional scroll+stack container (`isScrollable`), automatic keyboard handling (sheets
override `adjustsScrollForKeyboard = false`; that skips the scroll inset only, `keyboardWillShow`/`Hide`
still fire), and an init order of `bindViewModel()` → `draw()`.

```swift
final class MyViewController: BaseViewController<MyViewModel, MyRouter> {
    override func prepare() { super.prepare() /* UI */ }
    override func bindViewModel() { super.bindViewModel() /* closures */ }
    override func configureLocalization() { }
    override func configurePalette() { }
}
```

### BaseViewModel
The protocol triple each scene follows — `DataSource` / `ClosureSource` / `FunctionSource`
(Function optional), combined in `{X}ViewModelProtocol`. Services enter as `private let`
protocols; the concrete type is named only in the Builder.

### BaseRouter + Route protocol
A Route protocol declares *how* a scene opens; the implementation lives in an
`extension {X}Route where Self: BaseRouter`. Router classes only adopt Route protocols —
no direct funcs. Prefix by presentation: `showX()` (window root swap), `pushX()` (nav push),
`presentX()` (modal).

### BaseBuilder
The only place concrete services are instantiated. Build order: router → viewModel → viewController → return.

## BottomSheet bases (`MVVM-R/BottomSheet/`)

Two families; every sheet is a full MVVM-R scene (Builder/Router/VC/VM), never inline
except the generic action-sheet shortcut.

- **`Sheet/`** — `BottomSheetViewController<VM, Router>` + `BottomSheetViewModel/Router/Builder`: action sheets (option lists). `BottomSheetBuilder` is used directly for the inline language/theme pickers in Profile.
- **`Form/`** — `FormBottomSheetViewController<VM, Router>` + `FormBottomSheetViewModel/Router/Builder`: form sheets (inputs + save). Save is fire-and-forget — the service call completes even if the sheet dismisses.

Both present on the **system sheet**, as tall as their content: `prepareFittedSheet(delegate:height:)`
(`Extensions/UIViewController+Extension.swift`) sets `.pageSheet` with one `.fitted` custom detent,
so the grabber, the dimming, the swipe and the keyboard all come from iOS. The height is measured
above the bottom safe area (the sheet adds that itself) and capped at the largest detent; a sheet
whose content changes height calls `refitSheet()` — both bases do it from `viewDidLayoutSubviews`.
Routers simply `present(vc, animated: true)`; no `modalPresentationStyle`, no hand-made dim or pan.

- The form sheet's scroll view sits between the title and the save button and clips, so scrolled
  content never runs over the title; the button rides `keyboardLayoutGuide`.
  `placesSaveButtonInContent = true` drops the bottom button for a form that puts its action inside
  the content (the scroll view then ends at the keyboard).
- Content sits in `addContentColumn()` (500 pt), so a sheet on a wide screen does not stretch.

Knobs on the action sheet:

- `onDismiss` — fires **once** whichever way the sheet left: its own `dismiss` (button, action row)
  or the user's swipe / tap outside (`presentationControllerDidDismiss`). This is what lets a queued
  caller take its turn; see `Helpers/README.md` → Launch prompts. A row's or button's handler runs
  after the sheet is gone, before `onDismiss`.
- `dismissesOnActionTap` — set on the view model; off for sheets whose rows toggle state in place
  (the permission sheet, which refreshes them with `reloadActions(_:)`).
- `dismissesOnSwipe = false` → `isModalInPresentation` and no grabber, for a sheet that must be
  answered (it also blocks the tap outside — the system sheet ties the two together).
- `BottomSheetAction.style` — `.normal` (a row on a surface card with an accent icon tile),
  `.selectable` (checkmark when `isSelected`), `.info` (no card, no tap, wrapping text: explains
  rather than acts — What's New uses it).
- `BottomSheetAction.isPro` — puts a `ProBadgeView` on the row's top trailing corner.
- `BottomSheetButton` defaults to `.accent`.

## Form field library (`UI/Form/`)

Form sheets are built from one identity card plus grouped rows, all in the **control tone**
(`ColorBackground.control`), the way iOS groups settings:

```swift
private lazy var heroCard = FormHeroCard(header: emojiField, placeholder: ItemsLocalizable.add_name_placeholder)
addFormItem(heroCard)                                     // emoji / photo header + glass title field
addFormItem(FormGroupView(rows: [dateField, pickerField])) // rows on one surface, hairlines between
```

| Component | Role |
|---|---|
| `FormHeroCard` | The identity card: optional header (`FormEmojiField`, `FormImagePickerField`, …), a glass title field (`placeholder:` — no placeholder, no field), `addAccessory(_:)` for more pieces (an in-card `FormTextView`, a `FormSegmentView`). `onTitleChange`, `setTitle`, `onReturn`; `padding` / `innerCornerRadius` (outer − padding) are what the pieces inside use |
| `FormSegmentView` | Glass capsule segments with a sliding ring; options take an optional accessory view |
| `FormGroupView` / `FormRowView` | Rows stacked on one control surface with hairlines; a row is an accent icon tile + name + trailing value (+ chevron), `setValue(_:isPlaceholder:)`, `setValueImage` |
| `FormSurfaceView` / `FormGlassView` | The card a form piece sits on (`tone: .surface` or `.control`, 20 pt continuous corners) and the clear, non-interactive glass for the pieces inside a control-tone card |
| `FormDatePickerField` + `DatePickerViewController` | A `FormRowView` opening a date sheet — `pickerStyle` `.calendar` (UICalendarView) or `.wheels`, `range` clamps both |
| `FormPickerField` + `PickerSheetViewController` | A `FormRowView` opening the wheels sheet — options (`emptyIndex` shows that option faded, as "none") or time of day |
| `FormEmojiField` | Equal-width glass emoji tiles + custom emoji; title optional (none when it is a hero header) |
| `FormTextView` | Multi-line input; on its own control surface, or `isInCard: true` on glass inside a hero card |
| `FormImagePickerField` / `FormMultiImagePickerField` | PHPicker single (glass slot, crop) / multi; multi keeps saved photos as `.existing(url)` items so an edit never re-uploads them |
| `FormTextField` | Titled single-line input on a control surface (the hero card's title field replaced it in the seed's sheets; stock) |
| `FormSegmentField` | Titled equal-width segments with a ring on the active one (stock; `FormSegmentView` is the in-card version) |
| `FormActionsField` | Horizontal in-form action row (`FormAction` struct, `.destructive` style) on control tiles |
| `KeyboardDoneAccessory` | Keyboard accessory bar with a Done button |

## Controllers & Transitions

- `BaseNavigationController` / `BaseTabbarController` — nav and tab bar bases. On push, `NoMenuBarButtonItem` disables the back button's long-press history menu app-wide (overriding the `menu` setter is the only reliable route, since the system rebuilds it).
- `ZoomTransition` (`ZoomTransitionDelegate`) — zoom present/dismiss transition. `targetCornerRadius` is the radius the snapshot animates to (and `masksToBounds` is what makes it visible); `dismissSnapshot` supplies a view carrying its own shape, so shrinking a rounded card does not stretch baked pixels; `currentSourceFrame` returns where the source sits *now*, so a fold or a turn while presented does not send the dismiss to a stale frame.

## Base UI components (`UI/`)

- **Button:** `BaseButton`, `FloatingActionButton` (FAB). `BaseButton` styles: `.primary` / `.secondary` / `.tertiary` / `.circle`, plus `.accent` (capsule on an `AccentSurfaceView`, white title; disabled turns it into an outline rather than fading it) for the one primary action of a sheet, and `.outline` (capsule, hairline border) for the secondary one beside it.
- **Label:** `BaseLabel` (font/weight/color at init), `CopyableLabel` (long-press copy)
- **TextField:** `BaseTextField` (palette-colored cursor), `EmojiTextField` (emoji-only input), `PillSearchField`
- **ImageView:** `BaseImageView`, `CircleImageView`, `CorneredImageView`, `CropImageView`
- **TableView:** `BaseTableView`, `BaseTableViewCell`, `BaseSectionHeaderView`, `EmptyTVCell`, `LargeTitleSectionHeader`
- **CollectionView:** `BaseCollectionView`, `BaseCollectionViewCell`, `ResizingFlowLayout` (asks the delegate for item sizes again when the collection resizes — a fold or a turn; see `docs/patterns/duo-layout.md`), `PhotoViewerCell`, `PagedCarouselView` + `CarouselPageCell` (paged carousel with page control; pages come from a provider closure and are cached, so page state survives scrolling)
- **UIView:** `AvatarView` (placeholder + photo, tappable), `PalettePickerView` (horizontal accent picker), `ConfettiView`, `HudView` (LoadingHelper overlay: `GlassLoadingView` in an accent-tinted capsule over a half-transparent backdrop), `RingProgressView` (parametric progress ring), `TooltipBubbleView`, `ExpandableAddField`, `LockedOverlay` (premium gate), `ProBadgeView` (rotated PRO stamp; `filled: true` puts a plate behind it for full-bleed hosts, `onTap` makes it a paywall entry point), `PaperBackgroundView`, `FloatingWidgetView`, `StatusBubbleView` (pill + tail pointing at any anchor view), `WhatsNewView` (emoji-bulleted release notes; drops into a BottomSheet as its `customView`)
- **Accent surface (UIView/):** `AccentSurfaceView(cornerRadius:)` — the palette's primary as a fill, deepening toward the bottom so `ColorText.onAccent` reads on the pale presets too; repaints through `PaletteUpdatable`. Every "white content on the accent" piece (accent button, sheet icon tiles, form row tiles, toast) sits on it.
- **Glass (UIView/):** `GlassView` (clear Liquid Glass pane; content goes in `contentView`), `GlassCapsuleLabel` (text + optional symbol or emoji), `GlassActionButton` (48 pt symbol button), `GlassPageControl`, `GlassLockBadgeView` (18 pt lock), `GlassProgressSquare` (emoji tile with a progress edge drawn over the glass and a done check), `GlassLoadingView` (three breathing dots; `UIActivityIndicatorView`-shaped), `CardLoadingView` (a card still waiting for its data: a surface with an accent-tinted loading mark; `start(holding:)` hides the card's content, `stop()` fades it in a run-loop turn later, after a table reload). **They are for white content over a colourful background** (photo, map, accent, gradient): on the plain light `backgroundPrimary` clear glass and white content both vanish — pass a tint (`GlassView.mediaTint` for light media, the accent for a HUD). White-on-colour text uses `ColorText.onAccent`.
- `ReusableView` protocol — reuse by `static identifier` (file `ReuseableView.swift`)

### Borders

Never assign `layer.borderColor` directly. It resolves the colour once and freezes it,
so a dynamic `UIColor` stops tracking light/dark and the previous mode's borders survive
the switch. Use `view.setBorderColor(_:)` (`Extensions/UIView+Extension.swift`) — it
re-resolves on every style change and cancels its previous registration, so repeated
calls from selection refreshes don't stack observers.

The exception is a border recomputed by a state update that already re-runs on
appearance changes (a selected/unselected ternary reapplied from
`registerForTraitChanges`) — there the direct assignment is the honest one.

### Map kit (`UI/Map/`)

Annotation types and their views, all domain-free: each annotation carries the
caller's own `id` plus what to draw.

| Annotation | View | Renders |
|---|---|---|
| `PhotoStackAnnotation` | `PhotoStackAnnotationView` | Up to 3 stacked photos, count badge, optional corner badge |
| `LabelPinAnnotation` | `LabelPinAnnotationView` | Text chip above a dot on the coordinate (`animateTap()`) |
| `AvatarAnnotation` | `AvatarAnnotationView` | Avatar with breathing glow + optional caption bubble |
| `MKClusterAnnotation` | `ClusterCountAnnotationView` | Member count badge |

Register by `reuseID`; `PhotoStackAnnotationView.clusteringIdentifier` opts pins
into MapKit clustering. Frames are set manually — MKAnnotationView is sized
before the map lays it out, so constraints resolve too late.

## Constants & Localizable

- `Typealias.swift` — closure aliases: `EmptyClosure`, `AnyClosure<T>`, `OptionalAnyClosure<T>`, `BoolClosure`, and the tuple/Codable/ResponseError variants (full list in the file).
- `Localizable.swift` — the per-scene `XxxLocalizable` enum pattern + the global `Localizable.xcstrings` for shared keys (`done`, etc.).

## Notes

1. New scene = derive from the base classes; reference scene is the golden file `Scenes/Main/Profile/`.
2. `bindViewModel()` always begins with `super`; closures bind `[weak self]`.
3. Navigation only through Route protocols.
4. Adding a base component or form field → update this README in the same commit.
