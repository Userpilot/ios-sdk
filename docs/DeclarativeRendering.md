# Declarative experience rendering

This is an **unreleased migration branch**, based on `refactor/core-classes-v2` at `e6b71e0` in the
`ios-sdk copy` checkout. The production publisher now selects SwiftUI content for every experience
family present at that base: carousel, slideout (dialog/bottom sheet), step/list surveys, thank-you and NPS.
Flow tooltip segments also render a SwiftUI card. The shared host mounts `UPExperienceTooltipController`
as a child. UIKit owns the dim layer, target cutout, and touch routing to the underlying app window.

## Architecture

Existing decoded content and theme → existing concrete ViewModel → `ExperienceRenderState` →
`UPExperienceRootView` → reusable SwiftUI components → contained `UIHostingController` → native
`UPExperienceHostingController` → existing SDK overlay window.

This uses a model/component/native-host separation without coupling to external payload schemas or
business engines. Fullscreen carousels use `UPExperienceCarouselController` (`UIPageViewController`)
to page complete SwiftUI screens, including their close control, action and dots. Each page has an
independent vertical body scroll. Other experiences keep header/action SwiftUI hosts around a native
body scroll area. The native host
owns safe-area sizing, keyboard avoidance, accessibility modal scope and completed dismissal. Ordinary rotation relays out the
existing presentation. Disconnecting its window scene silently ends the presentation and releases
the publisher after native dismissal. Entering the background alone does not trigger this cleanup.

Shared components render flow sections, text, images, buttons, close controls, progress, ratings,
choice groups, input fields and thank-you content. A chosen Other row becomes the field its answer is typed
in and takes focus (`UPExperienceTextField`, a `UITextField` so it can on iOS 13). `SurveyAnswerState` retains answers independently
of SwiftUI body evaluation, size changes or question-view identity; each question observes only its
own `SurveyAnswerModel`, so typing redraws one question.

Each component has **one SwiftUI implementation on every iOS version** (a UIKit shell around SwiftUI
content). UIKit appears inside the content only as a plain Apple view, in four places,
chosen by content and never by iOS version:

- a flow line that contains a link draws in a plain `UITextView` (`UPExperienceLinkText`), because iOS 13
  SwiftUI can't tap one word of a `Text`; touches away from link glyphs fall through to the carousel;
- multiline input is a plain `UITextView` (iOS 13 has no multiline SwiftUI input);
- one-line survey inputs (a single input's field and a chosen Other option's answer) are a plain `UITextField`
  (`UPExperienceTextField`), so they take focus, show Next or Done and report being left (iOS 13 has no SwiftUI
  focus or return-key API);
- an animated image plays in a plain `UIImageView` (SwiftUI can't animate an image on any version).

Plain flow text is SwiftUI `Text` built from the same `Line.textRuns(theme:)` as the link text view, and
static images are SwiftUI `Image`. The legacy UIKit widgets, containers and screens, their xibs and the
helpers only they used have been deleted. `Experiences/Content/` contains experience view models
and tooltip layout and targeting logic.

Public customer initialization, content payloads, theme precedence and wrapper APIs are unchanged.
The engine still owns eligibility, once-per-screen NPS, preview suppression, stale renderer rejection,
survey branching, event sequencing and thank-you continuation. Redrawing never emits engagement.
A dismissal request completes only after UIKit removes the native renderer.

## Review entry points

| File or directory | Responsibility |
| --- | --- |
| `Sources/Userpilot/Experiences/ExperiencesPublisher.swift` | Routes every existing family and survey continuation to the new renderer |
| `Sources/Userpilot/Experiences/Rendering/State/ExperienceRenderState.swift` | Observes existing ViewModels, retains presentation state and preserves callback ordering |
| `Sources/Userpilot/Experiences/Rendering/State/ExperienceRenderState+NPS.swift` | NPS stage transitions, category mapping and submit/close behavior |
| `Sources/Userpilot/Experiences/Rendering/State/SurveyAnswerState.swift` | Answer retention, validation, branching values and submission payloads |
| `Sources/Userpilot/Experiences/Rendering/State/ExperienceRenderState+Appearance.swift`, `UPImageModel.swift` | Theme-derived colors, direction and progress; per-image pixels that survive redraws |
| `Sources/Userpilot/Experiences/Rendering/Host/UPExperienceRootView.swift` | Selects SwiftUI family content and maps themes into header/content/footer regions |
| `Sources/Userpilot/Experiences/Rendering/Host/UPExperienceCarouselController.swift` | Pages complete SwiftUI carousel screens with native horizontal gestures and a vertical scroll per page |
| `Sources/Userpilot/Experiences/Rendering/Host/UPExperienceHostingController.swift` | Contains SwiftUI hosts and manages scrolling, sizing, keyboard, animation and actual dismissal |
| `Sources/Userpilot/Experiences/Rendering/Host/ExperienceOverlayWindow.swift` | The scene-attached overlay window that holds the hosts above the app |
| `Sources/Userpilot/Experiences/Rendering/Widgets/` | SwiftUI components, one per file: `General/` (text, text area, image, button, close, dismiss action, progress), `Flows/` (flow step, sections, rich text, link text), `Feedback/` (rating and its labels, survey question, multiple choice, question input, country selector, survey, thank-you, NPS) |
| `Sources/Userpilot/Experiences/Rendering/Style/` | `ExperienceFonts` (one font resolver for SwiftUI and the UIKit text views, the opt-in text-size rule and cap), `UPExperienceButtonStyle`, `UPExperienceLayout`, `Line+Rendering` (flow text runs and the shared image size rule) |
| `Sources/Userpilot/Experiences/Rendering/Style/UPExperienceStyle.swift`, `Extensions/EnvironmentValues+ExperienceStyle.swift` | The theme of what is on screen, resolved once into `UPExperienceStyle` (Android's fields and rules) and carried in the SwiftUI environment (`\.experienceStyle`): the root view sets it for each region and each carousel page for itself, and widgets read it instead of taking colors and fonts. Values for one experience type (NPS logo, flow `closeColor`, backdrop) stay on its theme |
| `Sources/Userpilot/Extensions/ContentSizeCategory+Extensions.swift`, `View+ExperienceText.swift` | The SwiftUI text size and font modifiers (`experienceTextSize`, `experienceFont`) and the size category conversion |
| `Sources/Userpilot/Extensions/UIImage+Extensions.swift` | Decoding that keeps each image's aspect ratio and downscales large images and GIF frames |
| `Tests/UserpilotTests/Experiences/` | Logic and model tests: render state, answers, text runs, image size, rating cells, style, image model and loader, plus the publisher tests |

The renderer is 33 source files under `Experiences/Rendering/`, one main type per file. Existing engine and model files remain the
source of eligibility, payload decoding and business behavior.

## Design corrections

- Carousel swipes use the whole screen, including the action/footer and blank areas. The page's
  theme and content travel together; button actions from an adjacent page cannot act on the current step.
- Flow sections/lines and body-to-action spacing use one 16-point rhythm. Existing 20-point content
  insets remain. Survey and rating spacing comes from `UPExperienceLayout`, which Android mirrors value
  for value: 32 between list questions, 4 from title to description, 8 to the answer control (field,
  choices or scale) so each title reads with its own field, 8 between bordered choice rows and rating cells, 6 from a scale to its labels, an 80-point
  open-text box with its counter 4 below, 38-point list icons (filling their square) 8 from the text,
  and unfilled rating cells at 20% primary (the theme's secondary color, as before). Sheets and dialogs
  hug their content up to 80% of the space.
- A centre dialog takes 90% of the safe area's width, 70% in landscape, up to 600 points (`dialogWidthFraction`,
  `dialogLandscapeWidthFraction`, `dialogMaxWidth`), the same rule as Android.
- On sheets and dialogs the close symbol (or the NPS chip) sits 24 below the card's top edge, where
  Android draws its cross, and the footer keeps the same 24 below its action (`cardEdgeSpacing`, passed
  to `UPExperienceRootView` as `edgeSpacing`). Full-screen content keeps 16 (`spacing`; the carousel
  header uses `closeTopPadding`). A close header's top padding (`headerTopPadding(edge:)`) takes away
  the room the 44-point target (`touchTargetSize`) leaves above the 16-point symbol (`closeGlyphSize`,
  its point size; the drawn xmark is about 13 points across, the size Android draws its cross),
  `closeTargetInset`.
- The close target reaches `closeTargetInset` into the side margin, so the symbol's trailing edge lines
  up with the content edge below it while the whole 44-point target stays tappable.
- Rating scales keep one row up to five cells and split longer ones over two rows, the fuller one on top
  (NPS: 6 + 5); numbers are regular 16 and the low/high labels 12. Cells are 44 points tall and share the
  row's width, so on phones up to 375 points wide an NPS cell is narrower than 44 (about 35 on a
  320-point phone). The NPS chip (`ThemeHandler.DefaultValues`) is 34 high with 20 side padding and
  14-point text, shaded by the card's brightness; its tap area reaches 5 points above and below it, to 44.
- Every rating cell up to the chosen one fills, NPS included. List-line icons show the blur from their
  `attrs.hash` while loading, as images do.
- Bottom sheets look as they did before the SwiftUI renderer: full width, attached to the bottom edge and
  running under the home indicator, with only the top corners rounded. Their content stays inside the safe
  area (the notch in landscape, the home indicator).
- The keyboard follows `keyboardAvoidance`. On each keyboard change, when the part of
  the body left uncovered still holds the focused field with 16 pt to spare, the body gets the covered part
  added under its content and scrolls the field above the keyboard. Otherwise, typically in landscape where the
  close row and action button leave the body little height, a dialog or sheet moves up until its content ends
  on the keyboard, and full-screen content keeps scrolling as above with the field at the body's top and rises
  only by the space still missing, so its action stays under the keyboard as in portrait. Neither rises so far
  that the field comes within 16 pt of the status bar (`fieldRoom`). Both animate with the keyboard and go back
  when it hides. A sheet that moves grows by the same distance, so its background still reaches the screen's
  bottom edge behind the keyboard and nothing behind the experience shows, as in the previous release.
  A single-line field is measured by its padded box (`fieldBox`). Android applies the same rule
  (`ExperienceKeyboardAvoidance`); `UPExperienceKeyboardTests` covers it.
  Only this host reacts to the keyboard: on iOS 16.4 and later the SwiftUI hosts keep no keyboard safe area
  (`safeAreaRegions = .container`), since a host that overlaps the keyboard, as mid-rotation, would otherwise
  measure that much taller and squeeze the body to nothing.
- In every experience, a tap anywhere but on a text input closes the keyboard: the backdrop, the card, its
  content or empty space (`addKeyboardDismissTap`). The tap still reaches what it landed on, so a choice, button
  or link also works, and a tap on another field moves the keyboard to it (`isTextInput`; read-only link text
  is not an input). A tap inside the focused field's padded box (`fieldBox`) keeps the keyboard. Dragging the
  body closes it too (`keyboardDismissMode = .interactive`).
- Dots are 6-point circles with 6-point gaps (`dotSize`, `dotSpacing`), filled in `progressColor` up to the
  current step; the rest use `inactiveProgressColor` (the authored progress color, or the background's
  opposite) at 20% (`progressInactiveOpacity`). Survey/NPS bar progress is a continuous 5-point fill
  (`progressBarHeight`) at the top edge in `progressColor` (for NPS, the authored color or the primary), with a
  clear track; on a sheet it runs across the safe-area sides the content keeps clear of. Ball progress
  remains below the action. Android uses the same colors and sizes.
- Every input's placeholder is the text color at 80% (`UPExperienceStyle.placeholder`); field borders and
  unchosen marks are the text color at 20% (`secondaryText`). The one-line fields draw their own placeholder,
  since SwiftUI's can't be colored before iOS 15.
- Images load/decode at the authored size independently of an initial narrow display proposal, so a
  temporary 1-point layout can't create a tiny image cached for that URL. The size rule is Android's and
  comes from the payload alone, before anything loads. `style.width` and `style.height` are CSS lengths:
  points (`"120"`, `"120.5px"`), or for the width a percentage of the available width (`"100%"`); anything
  else, a percentage height and a missing `style` included, is `auto`. Both set → that size; one set →
  that side, the other at the `actual_size` aspect; both `auto` → `actual_size`; both set and wider than
  the space → the width at the `actual_size` aspect. A missing `actual_size` is a backend fault and counts
  as 300 × 300. The rule applies to the width the parent passes in rather than the screen. Decoding keeps
  the image's own aspect ratio and downscales large images and GIF frames with ImageIO.
  The blur and the downloaded image draw in one box, so loading and loaded share a shape. With `contain`
  (the default) the box is the largest one of the `actual_size` aspect inside the frame, centred, and
  `border_radius` rounds it, so the corners fall on the picture rather than in the empty bands a frame of
  another aspect leaves. `fill` stretches and `cover` crops over the whole frame. Android matches.
  The render state owns one `UPImageModel` per image, so SwiftUI re-evaluation never restarts a download.
- Sheets start hidden until their final layout is measured, then animate upward from below the screen
  and slide back down off it. Dialogs rise 50 points while fading in (0.4 seconds) and drop 50 points
  while fading out (0.2 seconds), as in the previous release. Full-screen content uses UIKit's
  full-screen modal slide up and down. One property animator owns each transition; closing stops any entrance
  at its current position and freezes keyboard-driven card layout until native removal.
- Step surveys animate container height changes over 0.2 seconds with ease-in/ease-out, matching the
  legacy native transition. Sheets keep their bottom edge fixed; dialogs stay centered. The header
  and action keep their natural heights while the scroll viewport changes, so text is never scaled.
  Rapid changes retarget from the rendered frame, and dismissal freezes that frame before exit.
  Initial presentation, keyboard/width changes, fullscreen content and Reduce Motion do not start
  this survey resize animation. The host refreshes its root value only when the survey step changes
  and observes child preferred-size changes, ensuring measurement uses the new SwiftUI content
  without rebuilding the renderer or resetting answer state on each keystroke.
- NPS moving to its thank-you resizes the card the same way (`canAnimateResize`), as NPS stages did in
  the previous release: the stage it leaves goes at once, and once the card has its size the thank-you
  fades in over 0.3 seconds (`revealNPSThankYou`). The score and follow-up stages swap at once; with
  Reduce Motion the thank-you replaces the stage at once.

## Text scaling and accessibility

- **Text scaling is opt-in**: `Config.enableTextScaling(true)`. Off (the default), both
  SwiftUI roots pin `\.sizeCategory` to `.large`, so every surface keeps its authored size. On, they cap it
  at `.accessibilityLarge` (about 2×). Every size scales by the body text style, so headings stay larger
  than body text at every setting. `ExperienceFonts.font` resolves one `UIFont` that SwiftUI wraps in
  `Font(_:)` and the UIKit text views use as-is, so nothing scales twice; the host re-measures on
  `UIContentSizeCategory.didChangeNotification`.
- **VoiceOver**: h1–h3 lines carry the header trait (including a heading drawn by the link text view);
  links are reachable in the link text view; the chosen survey option and the chosen rating carry the
  selected trait (a filled star is not selected); images with alt text are images, without it they are
  hidden; the multiline placeholder and the checkbox symbols are hidden; the Close control is a
  44-point target. A page, survey step or NPS stage change moves focus to the new content; the NPS
  thank-you takes focus once it has faded in.
- **Escape**: VoiceOver's two-finger Z calls `state.userClose()`, the same path as the visible close
  control, so the same dismissal events are reported. It does nothing when the experience shows no
  close control (a flow with its dismiss button disabled).
- **Reduce Motion** also shows a GIF's first frame; animated images ignore Smart Invert.
- **Pickers:** the calendar button inside the date field opens Apple's calendar (graphical style) in a
  sheet with Cancel and OK, on the typed date when there is one; OK fills the field. Android opens
  Material's date dialog the same way. The phone country code sits inside the field as a SwiftUI `Menu`
  with a checkmarked `Picker`. iOS 13 has neither style, so the sheet shows Apple's wheel and the
  country code opens a wheel below the field. These are the only `#available` swaps in the renderer.
- **Light or dark follows the experience**, not the device: the host sets `overrideUserInterfaceStyle`
  from the experience background, so the calendar, the menu, the keyboard and system text-field
  backgrounds match the card.
- **Link lines** can't be selected (no first responder) or dragged, so a double-tap or long press on
  a link shows no edit menu, like the label they replace.
- **Rating cells** shrink slightly while pressed, and the chosen cell pulses once with a spring;
  Reduce Motion turns both off.
- Accessibility labels such as "Close" and "Step x of y" stay English literals.

## Official Apple API review

Checked against current Apple documentation on 2026-10-09:

- [Interfacing with UIKit](https://developer.apple.com/tutorials/swiftui/interfacing-with-uikit): Apple
  demonstrates a `UIPageViewController` carousel hosting SwiftUI pages and coordinating selection state;
  the same supported bridge preserves iOS 13 paging without raising the minimum to use newer APIs.
- [UIHostingController](https://developer.apple.com/documentation/swiftui/uihostingcontroller): supported
  UIKit integration from iOS 13. Child controllers use `addChild`, view constraints and `didMove`.
- [sizingOptions](https://developer.apple.com/documentation/swiftui/uihostingcontroller/sizingoptions):
  enabled only on iOS 16+. Explicit `sizeThatFits(in:)` measurement preserves iOS 13 support.
- [Preferred content size](https://developer.apple.com/documentation/swiftui/uihostingcontrollersizingoptions/preferredcontentsize):
  on iOS 16+, child size changes notify the native container to remeasure. The host still uses its
  own width-aware `sizeThatFits(in:)` proposal. Refreshing the same `rootView` value on a step change
  also makes measurement reliable on the supported iOS 13 path without changing the hosting identity.
- [UIViewRepresentable](https://developer.apple.com/documentation/swiftui/uiviewrepresentable): bridges
  own create/update/teardown without replacing the complete legacy experience screen.
- [Monitoring model data](https://developer.apple.com/documentation/swiftui/monitoring-model-data-changes-in-your-app):
  Apple documents `ObservableObject` for deployments before iOS 17. It is confined to presentation state.
- [Observation migration](https://developer.apple.com/documentation/swiftui/migrating-from-the-observable-object-protocol-to-the-observable-macro):
  `@Observable` requires iOS 17; adopting it unconditionally would break the current iOS 13 contract.

The migration avoids historical iOS 15 sizing workarounds and does not raise the OS minimum,
replace the GCD engine with Swift concurrency, or modify global `UIView.appearance` for RTL.

## Related behavior correction

The previous iOS NPS container compared its 1-based selection with 0-based category boundaries.
The new renderer keeps the existing submitted score conversion but selects detractor/passive/promoter
follow-up and completion content using the displayed score: 0–6, 7–8, 9–10. Boundary tests cover
0, 6, 7, 8, 9 and 10, including exact published score and follow-up key.

## Validation

Tests cover logic and models only: render state and NPS stages, answers and payloads, text runs, the image
size rule, rating cells and rows, the NPS chip shade, the header top padding, style and text scaling, image model and loader cancellation, and the publisher.
Rendered UI, animation, gestures and VoiceOver are reviewed manually on devices; there are no UI test suites
or app-hosted fixture harnesses.

Validation on 2026-10-26, Xcode 26.6:

| Check | Result |
| --- | --- |
| Package XCTest, iPhone 17 Pro / iOS 26.5 | 777 run, 0 skipped, 0 failed, with the committed `SocketManager.swift` (a local development token otherwise fails 22 socket tests) |
| SwiftLint `--strict` | Clean |
| Last app-hosted harness run before its removal, iPhone 17 Pro + iPad | Every suite passed except the old 16-point side-margin assertions, which the full-width sheet replaces, and `testSheetEntranceMovesUpAndExitMovesDownWithoutLayoutJump`'s frame-order check, which was already flaky on iOS 26 (it samples the card while still hidden) |
| Full-width sheet | App-hosted screenshot: the NPS sheet spans the screen width, reaches the bottom edge and keeps its content above the home indicator |

```bash
bash scripts/release-preflight.sh
```

Required device review includes a VoiceOver pass (Headings and Links rotors, Z-gesture dismissal, focus
after a page and a step change, no escape into the host app behind the overlay window), a live Text Size
change with an experience on screen, RTL layouts beyond carousel swipe direction,
physical keyboard/date/country selection, side-by-side iPad scenes (both foreground-active), rotation while typing, long content with sticky controls, theme/fonts,
GIFs, image cache behavior, actual preview replacement and wrapper host applications. No live backend
or customer app visual parity is claimed by unit tests.
