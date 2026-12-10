# UIKit & SwiftUI Autocapture

The Userpilot iOS SDK can automatically capture **screen views** and **user interactions** in both UIKit and SwiftUI apps. Once enabled via configuration, the SDK records which screens users see and which controls they tap—without requiring manual ``Userpilot/screen(_:)`` or ``Userpilot/track(_:properties:)`` calls for every screen or button.

This guide covers configuration for both UIKit and SwiftUI, customizing screen capture behavior, hiding sensitive data, and handling custom clickable views.

---

## Enabling Autocapture

Autocapture is **off by default**. Enable it when building your ``Userpilot/Config`` and initializing Userpilot. Retain the resulting instance in your app or integration owner for its intended lifetime.

```swift
let userpilot = Userpilot(config: Userpilot.Config(token: "<APP_TOKEN>")
    .logging(enabled: true)
    .appFramework(.UIKit)  // UIKit-only; use .Hybrid for hybrid UIKit + SwiftUI apps
    .enableScreenAutoCapture(true)   // Capture screen views automatically
    .enableInteractionAutoCapture(true) // Capture taps and interactions automatically
)
```

| Config option | Description | Default |
|---------------|-------------|--------|
| ``enableScreenAutoCapture`` | Automatically capture screen events when view controllers appear. | `false` |
| ``enableInteractionAutoCapture`` | Automatically capture user interactions (button taps, table/collection selections, text input, etc.). | `false` |

---

## What Gets Captured

### Screen events

When **screen autocapture** is enabled, the SDK publishes a screen event the first time a `UIViewController` appears (pushed, presented, or shown in a tab). Each screen event carries the current screen's metadata only — there is no "previous screen" / path / timestamp / root-flag field on the event itself.

| Property | Type | Always sent? | Notes |
|---|---|---|---|
| `screen_name` | string | yes | Resolved screen name (`userpilotScreenName` override, SwiftUI `userpilotScreenName(_:)` modifier, the SwiftUI view type for a hosted SwiftUI screen, or the VC class name). |
| `screen_class` | string | yes | The view controller's class name. |
| `screen_type` | string | yes | E.g. `"UIViewController"` or `"NavigationController"`. |
| `is_userpilot_container_class` | bool | yes | `true` for built-in container VCs and any custom container that overrides `isUserpilotContainerClass`. |
| `source` | string | yes | Always `"auto-capture"` for autocaptured screens. |
| `navigation_title` | string | optional | Only included when present and non-empty. |
| `vc_accessibility_identifier` | string | optional | Only included when set on the VC's view. |
| `vc_accessibility_label` | string | optional | Only included when set on the VC's view. |
| `screen_name_matches_previous_screen` | bool | optional | SwiftUI only — emitted when the resolved name matches the previous screen (used by the SDK to coalesce duplicate hosting-controller appearances). |
| `ui_framework` | string | optional | `"UIKit"` or `"SwiftUI"`. Hybrid resolves the captured native surface; `Hybrid` is not an event value. |
| `screen_hierarchy` | string | optional | Root-down hierarchy of the visible view controllers, such as `"UITabBarController/UINavigationController/ProfileView"`. Levels are separated by `/`; controllers shown side by side are sorted and joined by `\|`; a presented controller follows its presenter's content, with `[bottom_sheet]` after its name for a sheet and `[modal]` otherwise, such as `"UINavigationController/HomeView/SaveCardView[bottom_sheet]"`. SwiftUI screens appear by view type and SwiftUI's own containers by their UIKit names. Omitted when the screen is not in the visible hierarchy. |
| `screen_stack` | string | optional | Back stack of the navigation controller showing the screen, from its first screen up to the one shown, such as `"HomeView/DetailView"`. Entries use the same names as `screen_hierarchy`; a SwiftUI `NavigationStack` root appears as `UIHostingController`. Omitted outside a navigation controller. |

A SwiftUI screen shown in SwiftUI's own `UIHostingController` is named after the SwiftUI view it displays (for example `ProfileView`) under every `appFramework` setting, unless you give it a custom name. Other view controllers are named by their class under the UIKit setting and by their resolved screen name under the SwiftUI setting. The raw controller class is always sent as `screen_class`.

`UIAlertController` is **not** tracked as a screen. Its presentation is rerouted to the dialog autocapture path and emitted as a `mobile_autocapture` interaction with `interaction_type = "view_presented"` carrying the alert's title and message.

### Interaction events

When **interaction autocapture** is enabled, the SDK captures:

| Interaction type | UIKit element | Notes |
|------------------|---------------|--------|
| Tap | `UIButton`, other `UIControl` subclasses | Includes target-action name when available. Buttons also support `addAction(_:for:)` and `primaryAction` on iOS 14+. Closure actions omit selector/target fields. |
| Value change | `UISwitch`, `UISlider`, `UISegmentedControl`, `UIStepper`, `UIDatePicker`, `UIPageControl`, `UIPickerView` | Slider values are cached and sent once per screen to avoid event floods |
| Text input | `UITextField`, `UITextView` | Cached; one event per field when leaving the screen |
| Cell selection | `UITableView`, `UICollectionView` | Cell class name, index path, and visible text/labels when available |
| View tap | `UILabel`, `UIImageView`, custom views | Resolves deepest subview at touch point for accurate element type and text |
| Tab selection | `UITabBarController` | Emitted as `interaction_type = "tab_selected"` with `tab_name`, `tab_index`, and a shallow `hierarchy` leaf for the selected tab's content controller |
| Dialog presentation | `UIAlertController` (alert + action sheet styles) | Emitted as `interaction_type = "view_presented"` with the alert's title and message |

All interaction events include a nested **screen** object resolved from the current `ScreenNameTracker` payload. It contains:

- `title` — the current screen class, or the hosted SwiftUI view's name
- `screen_name` — the current resolved screen name; omitted after a manual screen, where it would repeat `title`
- `screen_class` — the screen controller's class, such as `UIHostingController<ProfileView>`; omitted after a manual screen
- `navigation_title` — only when set and non-empty
- `screen_hierarchy` — the value the current screen event sent, omitted when that event omitted it
- `screen_component` — the component a wrapper screen sent, omitted when it sent none

`screen_stack` is sent on screen events only, never in an interaction's `screen` object. The SDK does not read the class, hierarchy or component again for each interaction. There is no previous-screen or tab field on the nested screen object. Tab context lives on the dedicated `tab_selected` interaction event described above.

---

## Configuration Options (Config)

Configure global capture and privacy via ``Userpilot/Config``.

### Screen options

| Property | Method | Description | Default |
|----------|--------|-------------|--------|
| ``enableScreenAutoCapture`` | ``enableScreenAutoCapture(_:)`` | Turn automatic screen capture on or off. | `false` |
| ``enableScreenTitleCapture`` | ``enableScreenTitleCapture(_:)`` | When enabled, screen titles (e.g. navigation title, tab title) may be captured. Set to `false` to disable title capture globally. | `true` |
| ``appFramework`` | ``appFramework(_:)`` | Select `.UIKit`, `.SwiftUI`, or `.Hybrid` for UIKit + SwiftUI apps. When unset, the SDK detects the initial native framework. | `nil` |

### Interaction options

| Property | Method | Description | Default |
|----------|--------|-------------|--------|
| ``enableInteractionAutoCapture`` | ``enableInteractionAutoCapture(_:)`` | Turn automatic interaction capture on or off. | `false` |
| ``enableInteractionTextCapture`` | ``enableInteractionTextCapture(_:)`` | When enabled, user-visible text (labels, button titles, etc.) may be captured. Set to `false` to disable globally. | `true` |
| ``enableSwiftUIButtonAutoCapture`` | ``enableSwiftUIButtonAutoCapture(_:)`` | When enabled, SwiftUI apps capture one click per real tap (at touch end, not on scroll starts) and pure SwiftUI taps get the rendered button/control title. Requires interaction autocapture; titles also require text capture. iOS 26 and later only. See [SwiftUI button autocapture](#swiftui-button-autocapture). | `false` |
| ``enableInteractionAccessibilityLabelCapture`` | ``enableInteractionAccessibilityLabelCapture(_:)`` | When enabled, accessibility labels may be captured. Set to `false` to disable globally. Use with `enableInteractionTextCapture(false)` when accessibility may mirror on-screen text. | `true` |
| ``enableInteractionValueCapture`` | ``enableInteractionValueCapture(_:)`` | When enabled, captures values from controls like switches, sliders, and pickers. | `false` |
| ``ignoreTapForTextInputEditingActions`` | ``ignoreTapForTextInputEditingActions(_:)`` | When true, prevents duplicate events by not sending tap events for text input editing actions. | `true` |
| ``preferUIKitOverSwiftUIForNavigationBar`` | ``preferUIKitOverSwiftUIForNavigationBar(_:)`` | When true, prefers UIKit events over SwiftUI for navigation bar interactions to avoid duplicates. | `true` |

Example: disable all text and accessibility label capture for maximum privacy:

```swift
let userpilot = Userpilot(config: Userpilot.Config(token: "<APP_TOKEN>")
    .appFramework(.UIKit)  // Specify UIKit framework
    .enableScreenAutoCapture(true)
    .enableInteractionAutoCapture(true)
    .enableInteractionTextCapture(false)
    .enableInteractionAccessibilityLabelCapture(false)
)
```

---

## Customizing Screen Capture

### Container view controllers

By default, the SDK treats only the direct children of `UINavigationController`, `UITabBarController`, `UISplitViewController`, and `UIPageViewController` as screens. If you have a custom container whose children should be treated as screens, override `isUserpilotContainerClass`:

```swift
extension SignUpFlowViewController {
    open override class var isUserpilotContainerClass: Bool {
        true
    }
}
```

### Custom screen names

Override `userpilotScreenName` to use a stable, meaningful name instead of the view controller class name:

```swift
extension MyViewController {
    open override var userpilotScreenName: String? {
        "Main Signup Flow"
    }
}
```

### Custom or disabled screen title

Override `userpilotScreenTitle` to supply a custom title or disable title capture for that screen:

```swift
extension PrivateViewController {
    open override var userpilotScreenTitle: String? {
        nil  // Disable title capture for this screen
    }
}
```

### Ignoring a screen

To prevent a view controller from being recorded as a screen at all:

```swift
extension SplashViewController {
    open override var userpilotIgnoreScreen: Bool {
        true
    }
}
```

---

## Hiding Sensitive Data

You can hide or redact sensitive data in three ways: disable capture globally, redact text or accessibility labels for specific views, or ignore all interactions for specific views.

### Disabling capture globally

Use ``Userpilot/Config`` to disable text or accessibility label capture for all autocaptured events:

- ``enableInteractionTextCapture(false)`` — no user-visible text stored or uploaded  
- ``enableInteractionAccessibilityLabelCapture(false)`` — no accessibility labels stored or uploaded  
- ``enableScreenTitleCapture(false)`` — no screen titles (navigation/tab titles) stored or uploaded  

Because accessibility labels can mirror on-screen text when accessibility features are on, it’s good practice to set `enableInteractionAccessibilityLabelCapture(false)` when using `enableInteractionTextCapture(false)`.

### Redacting text for specific views

If you only want to redact certain views (e.g. password field, PIN pad), set `userpilotRedactText` or `userpilotRedactAccessibilityLabel` on the responder (view or view controller). Redaction is recursive: set it on a container to redact all descendants.

**In code:**

```swift
// Redact visible text (labels, button titles, etc.)
passwordTextField.userpilotRedactText = true

// Redact accessibility labels (recommended when also redacting text)
sensitiveButton.userpilotRedactAccessibilityLabel = true
```

Redacted values are replaced with `****` in event data. You can set these on `UIView`, `UIViewController`, or any `UIResponder` subclass.

**In Interface Builder:**  
Select the view, open the **Attributes Inspector**, and under **Responder** set **Userpilot Redact Text** and/or **Userpilot Redact Accessibility Label** to **On** (if your Xcode version exposes these Userpilot-added attributes).

### Ignoring all interactions for specific views

To avoid capturing any interaction events for a view and its subviews (e.g. entire PIN or payment screen), set `userpilotIgnoreInteractions`:

```swift
pinContainerView.userpilotIgnoreInteractions = true
```

This applies only to interactions **within** that view hierarchy. Interactions in pushed/presented view controllers or in system UI (e.g. `UIMenu`) are not affected.

### Hiding inner view hierarchy

`userpilotIgnoreInnerHierarchy` lets you hide the structure *inside* a container while still recording that an interaction happened. When set, all touches inside the view are attributed to the container itself — the element path and text from any child views are suppressed and replaced with `****`. Use this for complex widgets (e.g. a PIN pad) where you want to know the pad was tapped but not which individual key.

```swift
pinPadView.userpilotIgnoreInnerHierarchy = true
```

Unlike `userpilotIgnoreInteractions` (which records nothing), `userpilotIgnoreInnerHierarchy` still sends a tap event — it just omits inner details.

### Stopping and resuming autocapture

To halt screen and interaction capture temporarily (e.g. during onboarding flows or sensitive transactions), call the instance methods:

```swift
userpilot.stopAutoCapture()

// ... sensitive flow ...

userpilot.resumeAutoCapture()
```

While stopped, **no** screen or interaction events are recorded for that instance, regardless of any other configuration — it overrides per-view settings. Stop/resume is **per instance**: pausing one `Userpilot` instance does not affect other instances in the same process.

---

## Programmatic API

Use responder properties directly for ignore/redact behavior:

| Property | Effect |
|----------|--------|
| `userpilotIgnoreInteractions` | Skip interaction capture for this responder subtree |
| `userpilotIgnoreInnerHierarchy` | Attribute child taps to parent container and hide inner details |
| `userpilotRedactText` | Replace captured text with `****` |
| `userpilotRedactAccessibilityLabel` | Replace captured accessibility labels with `****` |

Class-level defaults are available via overridable class vars:

```swift
class PaymentCellView: UIView {
    override class var userpilotIgnoreInteractionsDefault: Bool { true }
}

class SensitiveContainerView: UIView {
    override class var userpilotIgnoreInnerHierarchyDefault: Bool { true }
}
```

A per-instance value always takes precedence over the class default.

### Wrapper screen component

A wrapper with a registered destination can call
``Userpilot/trackExternalAutoCaptureScreen(_:screenComponent:)`` on navigation.
`screen_component` is an autocapture property: manual ``Userpilot/screen(_:)`` takes no component.
For example, a route titled `/` can carry `screen_component=HomePage`. The component
distinguishes destinations that share a title. The SDK omits blank values and values over 256 UTF-8 bytes.
Interaction events on that screen repeat the same value in their `screen` object, beside `title`.

---

## Custom clickable views (UIKit)

Standard controls (`UIButton`, `UIControl` subclasses, table/collection cells) and tappable views that participate in the normal touch chain are captured automatically. For **custom UIKit views** that act as buttons but are not recognized (e.g. plain `UIView` with a gesture or custom hit-testing), call:

```swift
customButtonView.userpilotRecognizeClickAnalytics()
```

This enables user interaction, adds a tap gesture if needed, sets button-like accessibility traits, and marks the view so the SDK’s touch handling can record taps. Call it after configuring the view and before or after adding it to the hierarchy.

You do **not** need to use this for:

- `UIButton` or other `UIControl` subclasses  
- Views that already receive touches and are in the responder chain  

For SwiftUI, use ``userpilotLabel(_:)`` to supply stable analytics text and a logical view type, including on composite views using `.onTapGesture`. To also let Builder and tooltips target the view, add ``userpilotTarget(_:)``. See *Identifying Custom or Composite SwiftUI Views* under [SwiftUI Autocapture](#swiftui-autocapture).


---

## SwiftUI Autocapture

The Userpilot SDK supports automatic capture in SwiftUI apps. SwiftUI autocapture bridges to UIKit through the hosting controller, so the same configuration options and privacy controls apply. SwiftUI exposes a small set of view modifiers that mirror the UIKit autocapture surface; nothing else is required for the common cases.

| SwiftUI modifier | Purpose |
|---|---|
| ``userpilotScreenName(_:)`` | Override the screen name reported for the autocaptured screen this view belongs to. |
| ``userpilotScreen(_:)`` | Emit a manual screen event when this view appears (for apps with automatic screen capture **disabled**). |
| ``userpilotLabel(_:)`` | Supply stable analytics text (`target_text`) and a logical view type. Analytics only; never a `userpilot_id`. |
| ``userpilotRedactText(_:)`` | Mark text content as sensitive — captured text becomes `****`. |
| ``userpilotIgnoreInteractions(_:)`` | Suppress all interaction events for this view and its descendants. |

### Configuration

For SwiftUI apps, set the app framework in your configuration:

```swift
let userpilot = Userpilot(config: Userpilot.Config(token: "<APP_TOKEN>")
    .appFramework(.SwiftUI)  // Specify SwiftUI framework
    .enableScreenAutoCapture(true)
    .enableInteractionAutoCapture(true)
    .enableSwiftUIButtonAutoCapture(true)  // iOS 26+: one click per tap, with button titles
)
```

All UIKit configuration options — including ``enableInteractionTextCapture(_:)``, ``enableInteractionAccessibilityLabelCapture(_:)``, ``enableInteractionValueCapture(_:)``, and ``enableScreenTitleCapture(_:)`` — apply unchanged to SwiftUI apps.

### SwiftUI button autocapture

On iOS 26, SwiftUI draws button titles itself instead of using UIKit labels, so a tap on a SwiftUI button has no UIKit text to capture. SwiftUI button autocapture fills that gap. It is **off by default**: enable it with ``enableSwiftUIButtonAutoCapture(_:)`` together with ``enableInteractionAutoCapture(_:)``. It applies on **iOS 26 and later only**. When it is off, and on earlier iOS versions, SwiftUI taps are captured exactly as in earlier SDK versions.

When it is on:

- **One click per tap.** In SwiftUI apps (`appFramework(.SwiftUI)`) and SwiftUI-hosted content in `.Hybrid` apps, a tap is captured once, when the touch **ends**, and only for a real tap — one finger, under 0.5 s, moving less than 10 pt — so the start of a scroll on a button is not reported as a click. UIKit apps and wrapper SDK hosts (React Native, Flutter, Ionic) keep capturing on touch start.
- **Button titles.** A tap inside SwiftUI content that has no UIKit text gets the title SwiftUI rendered under the finger as `target_text`. This also requires ``enableInteractionTextCapture(_:)``. See [How it works and its limits](#swiftui-title-capture-how-it-works-and-its-limits).
- **Text under the finger.** Inside SwiftUI content, only text under the tap can supply `target_text`, so a tap on the second segment of a segmented picker reports that segment, not the first one.

The option changes when and with which title a SwiftUI click is reported; it never adds a second event for the same tap.

With several SDK instances in one app (see <doc:MultiInstance>), enable the option on the instance that owns the SwiftUI content. Touch timing, title and accessibility settings follow that instance. Lifecycle and one-shot scan hooks also resolve the content's owner. Native hooks, the render snapshot and the OS-structure health breaker are shared by the process; event publication still goes through the owning instance's autocapture coordinator.

During DEBUG builds with SDK logging enabled, the SDK logger emits `[UP-SUI]` logs that show SwiftUI title scans and resolution stages. Captured titles appear only as their length; launching with the environment variable `UP_SUI_TEXT=1` logs the text itself. Launching with `UP_SUI_STRUCTURE=1` also logs the SwiftUI render path of every hosting view — the starting point when validating a new iOS release.

### Screen Tracking in SwiftUI

#### Automatic Screen Capture

With ``enableScreenAutoCapture(true)``, the SDK records a screen event whenever a SwiftUI view becomes visible inside its `UIHostingController`. By default the screen is named after the SwiftUI view type the controller displays, such as `ProfileView`, including when that view is wrapped in modifiers, `AnyView`, or an `if`/`else`, and for sheets and `navigationDestination` screens. SwiftUI keeps no readable view type for a `NavigationStack`'s root screen, `TabView` tabs, a `navigationDestination` that switches between several views, or a root with no type of your own (for example a bare `Text`). Add ``userpilotScreenName(_:)`` to those screens; with logging enabled, the SDK logs a debug-level reminder.

#### Custom Screen Names — ``userpilotScreenName(_:)``

Use ``userpilotScreenName(_:)`` to override the **autocaptured** screen name with a stable, human-readable string. The modifier propagates the name to the underlying hosting controller, so it takes effect on the next automatic screen event for that screen.

```swift
struct ProfileView: View {
    var body: some View {
        VStack {
            Text("Profile")
            // ...
        }
        .userpilotScreenName("User Profile")
    }
}
```

This is the right choice when **screen autocapture is enabled** and you want a better label than the synthesized SwiftUI type name.

#### Manual Screen Events — ``userpilotScreen(_:)``

Use ``userpilotScreen(_:)`` when **screen autocapture is disabled** (or when you need to emit an additional screen event for a non-routing view such as a tab). It calls ``Userpilot/screen(_:)`` from `.onAppear`. If `name` is omitted the SwiftUI type name is used.

```swift
struct CheckoutView: View {
    var body: some View {
        VStack {
            Text("Checkout")
            // ...
        }
        .userpilotScreen("Purchase Checkout")
    }
}
```

> Tip: If `enableScreenAutoCapture` is `true`, manual ``Userpilot/screen(_:)`` calls (and therefore `userpilotScreen(_:)`) are intentionally suppressed to avoid double-tracking. Pick **one** of the two modifiers per screen.

### Interaction Tracking in SwiftUI

#### What Gets Captured Automatically

When interaction autocapture is enabled, the SDK captures:

- SwiftUI `Button` taps
- `NavigationLink` activations
- `Toggle`, `Slider`, `Stepper`, `Picker` value changes (via their underlying UIKit controls)
- `List` row selections and `.pickerStyle(.inline)` / `.pickerStyle(.wheel)` selections
- Most views with `.onTapGesture` — the gesture recognizer is observed through the same `UIWindow` swizzle the SDK uses for UIKit, so no accessibility traits are required

#### Identifying Custom or Composite SwiftUI Views — ``userpilotLabel(_:)``

Use ``userpilotLabel(_:)`` to give a custom or composite view stable analytics text and a logical view type (`Button`, `Text`, `Toggle`, `NavigationLink`, or the SwiftUI type name). Analytics reports them as `target_text` and `target_class` through the existing privacy policy. The label is analytics only: it never sets `userpilot_id` and never identifies the view for Builder or tooltips.

Builder and tooltip targeting use ``userpilotTarget(_:)``. It records a stable `userpilot_id` from its own bounds for Builder and tooltip selectors, without requiring autocapture. It sends no analytics text and is not affected by text privacy settings. ``userpilotTarget(_:)`` takes a non-optional `String`; use a stable, non-personal value unique within the screen. An empty or whitespace-only value attaches nothing. See <doc:ElementTargeting>.

```swift
// Composite tappable card — the entire VStack is one logical "Favorite row"
HStack {
    Image(systemName: "star")
    Text("Favorite")
}
.onTapGesture { toggleFavorite() }
.userpilotLabel("Favorite row")

// Make a Button report a friendlier name
Button("Submit") { send() }
    .userpilotLabel("Submit order")

// Override what an isolated Text reports when it participates in tap events
Text("Balance")
    .userpilotLabel("Account balance label")
```

Resolution rules:

- The modifier first looks for a **taggable sibling** under the same UIKit parent (covers the common `.background` placement). Taggable kinds are `UIControl`, `UILabel`, `UIImageView`, and `UITextView`.
- If no sibling matches, it walks up to the nearest **taggable ancestor**.
- If neither is found, the parent UIKit view is used as a fallback.

Pass `nil` to clear a previously applied label when the content becomes conditional. Logical view types are best-effort from `String(reflecting: Self.self)`; unknown types fall back to the bare `Self` name.

If you cannot use ``userpilotLabel(_:)`` (for example, you cannot reach the view to attach a modifier), native accessibility modifiers can improve accessibility and hit-target resolution, but do not replace this explicit analytics text override:

```swift
.accessibilityElement(children: .combine)
.accessibilityAddTraits(.isButton)
```

### SwiftUI Title Capture: How It Works and Its Limits

SwiftUI interaction titles are resolved from the currently rendered UI around the tap, in two stages:

1. **Accessibility tree** — read only while VoiceOver or Switch Control is running. Without an assistive technology, SwiftUI does not build this tree, and forcing it can hang nested lazy stacks, so the SDK never forces it.
2. **Rendered display-list text map** — the text SwiftUI actually drew, with its exact on-screen frame.

This means:

- Only visible, rendered content can be used for title enrichment. In a long `ScrollView`, `List`, `LazyVStack`, or nested lazy layout, off-screen rows are not scanned until SwiftUI renders them; the SDK rescans on screen appearance, after touches settle, and for the tapped hosting view when a tap lands on content it hasn't seen yet.
- `target_text` is attached only when the tapped point resolves to a tappable/control-like title. Tapping empty space or a static paragraph does not attach nearby text as a button title. Buttons drawn with no background (plain/borderless styles) may not get a title; use ``userpilotLabel(_:)`` for those.
- Explicit ``userpilotLabel(_:)`` values win over inferred titles and are recommended for custom composite controls.
- Global privacy settings such as ``enableInteractionTextCapture(_:)`` and ``enableInteractionAccessibilityLabelCapture(_:)`` still control whether text or accessibility labels are included. SwiftUI's own `.privacySensitive()` is not detected — use ``userpilotRedactText(_:)``.
- ``userpilotIgnoreInteractions(_:)`` suppresses the whole interaction under the tapped subtree, including clicks that already have a UIKit title or accessibility identifier.
- Deferred title scans remain bound to the requesting window and SDK instance. Pending scans recheck the requesting instance before executing; stopped instances skip deferred, touch-settle and one-shot scans. Other instances continue capturing.
- SwiftUI scan diagnostics use the SDK logger and include full captured titles, stages, counts and timing in `DEBUG` builds, including text marked for redaction. The shared logging methods enforce the `DEBUG` gate; standard Release builds neither format nor emit these messages. Analytics payloads still respect redaction.

**Safety on new iOS releases.** The display-list text map reads SwiftUI's internal render structures, which can change in any iOS release (they differ between iOS 18 and 26). A local circuit breaker stops repeated unsuccessful scans:

- **Circuit breaker** — when several scans in a row find SwiftUI content but cannot read its render structure, title capture turns itself off for the rest of the app session. Interaction events are still sent, without SwiftUI titles.

### SwiftUI Scan Modifiers

Use ``userpilotSkipAccessibilityScan()`` on a SwiftUI screen to skip the accessibility-tree read for that screen's hosting controller even while VoiceOver or Switch Control is running. This is useful for complex nested lazy layouts affected by accessibility traversal hangs. Display-list title capture can still resolve visible button/control titles.

Use ``userpilotScanOnce()`` on a mostly static SwiftUI screen to skip accessibility and run one current-rendered-screen title scan:

```swift
struct StaticButtonsView: View {
    var body: some View {
        VStack {
            Button("Primary Action") {}
            Button("Secondary Action") {}
        }
        .userpilotScanOnce()
    }
}
```

`userpilotScanOnce()` scans the current rendered/materialized screen only once. It does not guarantee titles for off-screen lazy/list rows that SwiftUI has not rendered during that one-time scan.

Both modifiers are safe to ship unconditionally: they do nothing unless ``enableSwiftUIButtonAutoCapture(_:)`` is on and the app runs on iOS 26 or later.

### Hiding Sensitive Data in SwiftUI

#### Redacting Text — ``userpilotRedactText(_:)``

Marks text content under this view as sensitive. Captured `target_text` becomes `****`; the on-screen text is unchanged. The flag propagates down the responder chain, so applying it to a container redacts every descendant.

```swift
// One field
Text("Account: \(accountNumber)")
    .userpilotRedactText(true)

// An entire group
VStack {
    Text("Balance: $\(balance)")
    Text("Account: \(accountNumber)")
}
.userpilotRedactText(true)
```

> SwiftUI does not currently expose a dedicated modifier for redacting accessibility labels. Use the ``enableInteractionAccessibilityLabelCapture(_:)`` config to disable accessibility-label capture for that instance, or attach `userpilotRedactAccessibilityLabel = true` to the underlying UIKit view via a `UIViewRepresentable` if you need per-view control.

#### Ignoring Interactions — ``userpilotIgnoreInteractions(_:)``

Stops the SDK from emitting any interaction events for this view and its descendants. The view itself stays fully functional.

```swift
Button("Debug Action", action: debugAction)
    .userpilotIgnoreInteractions(true)

Section {
    Toggle("Debug Mode", isOn: $debugMode)
    Button("Clear Cache") { clearCache() }
}
.userpilotIgnoreInteractions(true)
```

This applies to the underlying SwiftUI subtree only. Interactions in pushed/presented hosting controllers are not affected.

---

## Summary

### Configuration

| Goal | Approach |
|------|----------|
| Turn on screen + interaction capture | ``enableScreenAutoCapture(_:)``, ``enableInteractionAutoCapture(_:)`` |
| No text/labels in an instance's events | ``enableInteractionTextCapture(false)``, ``enableInteractionAccessibilityLabelCapture(false)`` |
| Pause capture for an instance temporarily | `userpilot.stopAutoCapture()` / `userpilot.resumeAutoCapture()` |

### UIKit

| Goal | Approach |
|------|----------|
| Custom screen name | Override `userpilotScreenName` on `UIViewController` |
| Custom container for screens | Override `isUserpilotContainerClass` on your container class |
| Don’t record a screen | Override `userpilotIgnoreScreen` on `UIViewController` |
| Redact text/labels for one view or subtree | Set `userpilotRedactText` / `userpilotRedactAccessibilityLabel` on the responder |
| Don’t record any taps in a region | Set `userpilotIgnoreInteractions = true` on the container view |
| Hide inner structure of a container | Set `userpilotIgnoreInnerHierarchy = true` on the container view |
| Set ignore/redact on a responder from Swift | Set `userpilotIgnore*` / `userpilotRedact*` properties directly |
| Apply a default to every instance of a type | Override `userpilotIgnoreInteractionsDefault` / `userpilotIgnoreInnerHierarchyDefault` |
| Make a custom UIKit view tappable for autocapture | Call `userpilotRecognizeClickAnalytics()` on the `UIView` (UIKit only) |

### SwiftUI

| Goal | Modifier |
|------|----------|
| Override the autocaptured screen name | ``userpilotScreenName(_:)`` |
| Emit a manual screen event (autocapture disabled) | ``userpilotScreen(_:)`` |
| Label a custom or composite tappable view | ``userpilotLabel(_:)``; add ``userpilotTarget(_:)`` to also target it |
| Capture SwiftUI button clicks with titles (iOS 26+) | ``enableSwiftUIButtonAutoCapture(_:)`` with ``enableInteractionAutoCapture(_:)`` and ``enableInteractionTextCapture(_:)`` |
| Skip accessibility for a SwiftUI screen | ``userpilotSkipAccessibilityScan()`` |
| Scan a current SwiftUI screen once | ``userpilotScanOnce()`` |
| Redact text for a view or subtree | ``userpilotRedactText(_:)`` |
| Suppress interaction events for a view or subtree | ``userpilotIgnoreInteractions(_:)`` |

For manual tracking (e.g. custom events or screens), continue to use ``Userpilot/track(_:properties:)`` and ``Userpilot/screen(_:)`` as described in the [iOS SDK installation](https://userpilot-feature-mobile-revamped.mintlify.app/developer/installation/mobile/ios/installation) guide.


## Hybrid apps: UIKit + SwiftUI

Use one retained `Userpilot` instance for one account token. A second UI framework does not require a second instance.

For a hybrid app using UIKit and SwiftUI, configure `.appFramework(.Hybrid)` and enable interaction autocapture. Enable `.enableSwiftUIButtonAutoCapture(true)` for the opt-in iOS 26+ button-title path. Supported UIKit controls continue through the UIKit hooks; SwiftUI controls use hosting-view taps. Selecting `.UIKit` prevents the SwiftUI title scanner from running, even if SwiftUI screens are embedded later.

```swift
let userpilot = Userpilot(config: Userpilot.Config(token: "<APP_TOKEN>")
    .appFramework(.Hybrid) // Capture UIKit and SwiftUI using each surface’s native behavior.
    .enableScreenAutoCapture(true)
    .enableInteractionAutoCapture(true)
    .enableSwiftUIButtonAutoCapture(true) // Opt-in SwiftUI button capture on iOS 26+.
)
```

For screens, use automatic capture plus screen-name/ignore helpers, or manual screen calls when automatic screen capture is disabled. Give one visible destination one screen name and ignore redundant container screens. A new SwiftUI body evaluation is not a new screen. For different account tokens, bind UIKit subtrees or existing hosting controllers to their owner as described in the multi-instance guide.

### Framework behavior

Hybrid resolves the native surface for each captured screen or interaction. UIKit screens keep their controller identity; SwiftUI hosting screens use their resolved logical names. Events report `ui_framework=UIKit` or `ui_framework=SwiftUI`; `Hybrid` is a configuration option only. A manual screen with no known native source omits the framework field.

With SwiftUI button capture enabled on iOS 26+, hosted SwiftUI taps use tap-end capture and its scroll filter. UIKit taps keep their existing timing. UIKit controls outside a hosting view keep native value capture (including `UIStepper.selected_value` when enabled); SwiftUI-hosted proxy controls retain their existing value restrictions. All capture, ignore, redaction, stop/resume, and ownership gates still apply.

Existing `.UIKit`, `.SwiftUI`, and unset configurations retain their behavior. Use `.Hybrid` explicitly for a hybrid app; automatic initial-framework detection does not select Hybrid.

### Verify your integration

Check navigation between UI frameworks and back, embedded screens, scrolling versus taps, privacy modifiers, and content dismissal. Expect one event per supported interaction on its owning instance; intentional forwarding must follow the configured forwarding rules. Check screen names so the native container and its hosted content do not report the same visible destination twice.

See <doc:MultiInstance> for `attachToView(_:)`, `attachToViewController(_:)`, detach methods, and optional forwarding. Stop/resume affects only the instance on which it is called.

## Inspect captured events

Call `userpilot.debug()` to inspect this instance's capture submissions in the [in-app debugger](Debugging.md).
