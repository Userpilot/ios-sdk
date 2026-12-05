//
//  SwiftUIReflection.swift
//  Userpilot SDK
//
//  Created by Userpilot on 08/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  SwiftUI view-graph reflection (body-evaluating) — the default SwiftUI title
//  source. On modern iOS the accessibility tree of a hosting view is not
//  materialised for non-assistive clients, so the public UIKit-side a11y
//  traversal usually returns nothing; reflection fills the gap.
//
//  PUBLIC API ONLY: the root view is read through the public
//  `UIHostingController.rootView` property (via a type-erasing protocol
//  conformance), and the walk uses Swift `Mirror` plus the public `View.body`
//  requirement. No private selectors, no KVC into private storage.
//
//  A naive `Mirror` of the root view does NOT work: a SwiftUI view's content
//  is produced by its `body` — a computed property `Mirror` cannot see. So we
//  recursively evaluate `body`:
//    • COMPOSITE view (Body != Never): call `body`, recurse into the result.
//    • PRIMITIVE view (Body == Never: Text, Image, VStack, Button, …): never
//      call `body` (it traps on `Never`); Mirror-recurse the stored children
//

// swiftlint:disable cyclomatic_complexity file_length function_body_length identifier_name
// swiftlint:disable:previous blanket_disable_command
//      instead — which is where a Button's `label` (the Text storing the
//      string) actually lives.
//  The `Body == Never` gate is what keeps us off the `fatalError` primitives
//  raise from `.body`.
//
//  TRAP GUARD: evaluating `body` re-runs view construction outside SwiftUI's
//  update graph, where graph-installed property wrappers are absent. Reading
//  some of them is a Swift trap (fatalError) that nothing can catch —
//  `@EnvironmentObject`, `@Environment(Model.self)`, and custom wrappers that
//  hold either. So `body` is evaluated ONLY for app-defined views that store no
//  `DynamicProperty` at all, and never for Apple framework views (their bodies
//  are private implementation that changes per iOS release). Everything else
//  degrades to Mirror-recursing stored children — no body, no trap.
//
//  NOTE (vs. the sample original): the SwiftUI-side ignore/redact policy
//  detection was intentionally NOT ported. Redaction and ignore-interactions
//  are owned by the SDK's existing responder-chain gates plus the hook-level
//  point-scoped downward flag check — see SWIFTUI_AUTOCAPTURE_MERGE_PLAN.md.
//

import UIKit
import SwiftUI

// MARK: - Public rootView access

/// Type-erasing hook into the PUBLIC `UIHostingController.rootView` property.
/// Conforming the generic class via an extension lets us read `rootView` from
/// any `UIHostingController<Content>` held as a plain `UIViewController` —
/// including SwiftUI's internal hosting subclasses (navigation stacks, tabs,
/// sheets), which all inherit it.
private protocol SwiftUIHostingRootProviding {
    var up_publicRootView: Any { get }
}

extension UIHostingController: SwiftUIHostingRootProviding {
    var up_publicRootView: Any { rootView }
}

internal enum SwiftUIReflection {

    /// Find the deepest visible `UIHostingController` reachable from this
    /// window. Kept for callers that want a single best guess.
    static func topmostHostingController(in window: UIWindow) -> UIViewController? {
        return allHostingControllers(in: window).last
    }

    /// EVERY hosting controller reachable from the window, ordered shallow →
    /// deep. SwiftUI `NavigationStack` / `TabView` push their content into
    /// CHILD hosting controllers, so the screen the user sees is usually the
    /// deepest one — not the root navigation shell. We reflect them all and
    /// merge.
    static func allHostingControllers(in window: UIWindow) -> [UIViewController] {
        guard let root = window.rootViewController else { return [] }
        var result: [UIViewController] = []
        var seen = Set<ObjectIdentifier>()

        func visit(_ vc: UIViewController, depth: Int) {
            if depth > 40 { return }
            let oid = ObjectIdentifier(vc)
            if seen.contains(oid) { return }
            seen.insert(oid)

            if isHostingController(vc) { result.append(vc) }

            for child in vc.children { visit(child, depth: depth + 1) }
            if let presented = vc.presentedViewController { visit(presented, depth: depth + 1) }
            if let nav = vc as? UINavigationController {
                for v in nav.viewControllers { visit(v, depth: depth + 1) }
            }
            if let tab = vc as? UITabBarController {
                for v in tab.viewControllers ?? [] { visit(v, depth: depth + 1) }
            }
        }

        visit(root, depth: 0)
        return result
    }

    /// Build the SwiftUI inventory for one hosting controller.
    ///
    /// - Parameter deadline: optional wall-clock cap. When nil (default) the
    ///   walk is bounded only by node/depth (today's behavior); callers on the
    ///   scan path pass a per-host deadline so one heavy host cannot monopolize
    ///   the main thread.
    static func extractInventory(
        from hostingController: UIViewController,
        deadline: Date? = nil,
        logger: Logging? = nil
    ) -> [SwiftUIViewRecord] {
        guard let rootView = rootView(of: hostingController) else {
            return []
        }

        var records: [SwiftUIViewRecord] = []
        var order = 0
        var budget = Budget(deadline: deadline ?? .distantFuture)
        #if DEBUG
        let start = CFAbsoluteTimeGetCurrent()
        #endif
        walk(rootView, depth: 0, order: &order, budget: &budget, into: &records)
        for index in records.indices { records[index].host = hostingController }
        #if DEBUG
        logger?.debugSwiftUICapture(String(format: "reflection %@ nodes=%d records=%d %.1fms%@",
                                  String(describing: type(of: hostingController)).prefix(60).description,
                                  budget.nodes, records.count, (CFAbsoluteTimeGetCurrent() - start) * 1000,
                                  budget.exhausted ? " EXHAUSTED" : ""))
        #endif
        return records
    }

    // MARK: - Hosting controller detection

    private static func isHostingController(_ vc: UIViewController) -> Bool {
        SwiftUIDetection.isHostingController(vc)
    }

    private static func rootView(of controller: UIViewController) -> Any? {
        // ── Public path ───────────────────────────────────────────────
        // Every SwiftUI hosting controller — including the private
        // navigation/tab subclasses — is a `UIHostingController`, whose
        // `rootView` is PUBLIC API. The protocol conformance type-erases the
        // generic `Content` so we can read it from a plain `UIViewController`.
        // Works on every iOS version (documented property, not a layout
        // assumption).
        if let hosting = controller as? SwiftUIHostingRootProviding {
            return hosting.up_publicRootView
        }

        // ── Fallback: a stored SwiftUI View exposed via Mirror on an exotic
        //    host (Swift metadata reflection — no ObjC, no private selectors).
        //    Prefer a child named `rootView`. ───────────────────────────────
        var namedRootView: Any?
        var firstAnyView: Any?

        var mirror: Mirror? = Mirror(reflecting: controller)
        while let m = mirror {
            for child in m.children {
                guard child.value is any View else { continue }
                if child.label == "rootView" {
                    if namedRootView == nil { namedRootView = child.value }
                } else if firstAnyView == nil {
                    firstAnyView = child.value
                }
            }
            mirror = m.superclassMirror
        }
        return namedRootView ?? firstAnyView
    }

    // MARK: - Walk

    private struct Budget {
        var nodes = 0
        let maxNodes = 6_000
        // Depth is measured in MIRROR hops, not visible view nesting — every
        // modifier costs ~2-3 hops (ModifiedContent + storage), so a screen
        // wrapped in a handful of navigationDestination/section modifiers
        // easily exceeds 50 hops before its first button. Cost is bounded by
        // maxNodes; depth is only a recursion guard.
        let maxDepth = 160
        // Wall-clock cap. `.distantFuture` by default → node/depth-bounded only
        // (today's behavior); the scan path passes a real per-host deadline.
        let deadline: Date
        var exhausted: Bool { nodes >= maxNodes || Date() > deadline }
    }

    private static func isBridgingJunk(_ typeName: String) -> Bool {
        return typeName.contains("Representable") || typeName.contains("Coordinator")
            || typeName.contains("PlatformView") || typeName.contains("CollectionView")
            || typeName.contains("TableView") || typeName.contains("Graph")
            || typeName.contains("Bridge") || typeName.contains("Responder")
            // Accessibility attachments and resolved style storage are
            // attribute payloads, never content — and there are ~100 of them
            // on a styled screen (measured: they alone exhausted the budget).
            || typeName.contains("Accessibility") || typeName.contains("TextFieldStyle")
    }

    private static let opaqueLeafTypes: Set<String> = [
        "Image", "Color", "Font", "Path",
        "LinearGradient", "RadialGradient", "AngularGradient", "EllipticalGradient",
        "Rectangle", "RoundedRectangle", "UnevenRoundedRectangle",
        "Circle", "Capsule", "Ellipse", "ContainerRelativeShape",
        "Spacer", "Divider", "EdgeInsets", "EnvironmentValues", "PropertyList"
    ]

    private static func walk(
        _ value: Any,
        depth: Int,
        order: inout Int,
        budget: inout Budget,
        into records: inout [SwiftUIViewRecord]
    ) {
        if budget.exhausted || depth > budget.maxDepth { return }
        budget.nodes += 1
        order += 1

        let typeName = baseTypeName(type(of: value))

        // Opaque leaves: paint/shape/symbol values whose internals can never
        // contain user views. Pruning them keeps the node budget for actual
        // content (a single gradient or SF Symbol otherwise costs dozens to
        // hundreds of Mirror nodes).
        if Self.opaqueLeafTypes.contains(typeName) { return }

        // ─── Recognise user-facing leaves ──────────────────────────────────
        if typeName == "Button" || typeName == "NavigationLink"
            || typeName == "Toggle" || typeName == "Menu" || typeName == "Link" {
            // The title MUST come from the control's `label` storage: a
            // NavigationLink's first string is otherwise its DESTINATION's
            // content, and a styled custom label sits behind several
            // ModifiedContent wrappers (hence the deep search). Fall back to
            // the whole value only when no label property exists.
            let labelSource = anyStoredChild(of: value, named: ["label", "_label"])
            if let title = findFirstString(under: labelSource ?? value, maxDepth: 24) {
                records.append(SwiftUIViewRecord(title: title, viewType: typeName,
                                          depth: depth, order: order))
            }
            // Recurse ONLY into the label. A control's other stored children
            // are non-rendered payloads — a NavigationLink's `destination` is
            // an entire other screen. Walking those pollutes the inventory
            // with off-screen titles and burns the budget.
            if let labelSource {
                walk(labelSource, depth: depth + 1, order: &order,
                     budget: &budget,
                     into: &records)
                return
            }
        } else if typeName == "Text" {
            if let title = findFirstString(under: value, maxDepth: 8) {
                records.append(SwiftUIViewRecord(title: title, viewType: "Text",
                                          depth: depth, order: order))
            }
            // A Text's internals (storage, fonts, modifiers) cannot contain
            // other views — recursing burns hundreds of budget nodes for
            // nothing.
            return
        } else if typeName.contains("UserpilotLabelInjector")
                    || typeName.contains("LabelCarrier") {
            if let label = findStoredString(in: value, named: "label") {
                records.append(SwiftUIViewRecord(title: label, viewType: "UserpilotLabel",
                                          depth: depth, order: order))
            }
        }

        // Containers whose style/runtime internals can exhaust or pollute the
        // mirror walk. Their user-authored views live in label/content storage,
        // so walk only those payloads. This keeps GroupBox buttons visible to
        // the inventory instead of spending budget in GroupBoxStyle machinery.
        if typeName == "List" || typeName == "GroupBox" {
            if let label = anyStoredChild(of: value, named: ["label", "_label"]) {
                walk(label, depth: depth + 1, order: &order,
                     budget: &budget,
                     into: &records)
            }
            if let content = anyStoredChild(of: value, named: ["content", "_content"]) {
                walk(content, depth: depth + 1, order: &order,
                     budget: &budget,
                     into: &records)
            }
            return
        }

        // Backstop for other UIKit-bridging / runtime objects: they cannot
        // contain reflectable SwiftUI user views but can be enormous.
        if Self.isBridgingJunk(typeName) { return }

        // ─── Recurse ───────────────────────────────────────────────────────
        // Composite view (Body != Never): evaluate body and walk ONLY that.
        // Primitive view (Body == Never) or non-View value: Mirror into stored
        // children (where a Button's label/Text actually lives).
        if let body = Self.evaluatedBody(of: value) {
            walk(body, depth: depth + 1, order: &order, budget: &budget,
                 into: &records)
        } else {
            for child in Mirror(reflecting: value).children {
                // Presentation MODIFIERS (`navigationDestination`, sheets,
                // popovers) store fully-built view trees for screens that are
                // NOT on screen — never walk those. The check is restricted to
                // modifier types because NavigationStack's own internals store
                // the VISIBLE column under a `destination`-named child too.
                if child.label == "destination", isModifierType(type(of: value)) {
                    continue
                }
                // Dynamic properties hold state, not view content; their
                // storage points into SwiftUI's graph internals.
                if child.value is DynamicProperty { continue }
                walk(child.value, depth: depth + 1, order: &order,
                     budget: &budget, into: &records)
                if budget.exhausted { return }
            }
        }
    }

    // MARK: - body evaluation (the load-bearing trick)

    /// Returns the result of `value.body` IF `value` is an app-defined composite
    /// `View` (i.e. `Body != Never`) whose body is SAFE to evaluate outside the
    /// graph. Returns nil for primitives, non-Views, Apple framework views and
    /// views with dynamic properties — callers then Mirror-recurse.
    private static func evaluatedBody(of value: Any) -> Any? {
        guard let view = value as? any View else { return nil }
        guard !isFrameworkType(type(of: view)), !hasDynamicProperty(view) else { return nil }
        return Self.bodyIfComposite(view)
    }

    /// Any `DynamicProperty` — `@State`, `@Binding`, `@Environment`,
    /// `@EnvironmentObject`, `@StateObject`, `@Query`, `@FetchRequest`, or a
    /// custom wrapper (DI containers) — is only valid once SwiftUI installs it
    /// in the graph. Outside the graph some trap (`@EnvironmentObject`,
    /// `@Environment(Model.self)`), some re-create state on every read
    /// (`@StateObject` runs the app's initializer), and custom wrappers can hide
    /// either. Checking the protocol, not a list of type names, covers them all.
    private static func hasDynamicProperty(_ view: Any) -> Bool {
        Mirror(reflecting: view).children.contains { $0.value is DynamicProperty }
    }

    /// Modules whose views are never body-evaluated: their bodies are private
    /// implementation that can change in any iOS release. Underscore-prefixed
    /// modules (`_MapKit_SwiftUI`, …) are Apple overlays too.
    private static let frameworkModules: Set<String> = [
        "SwiftUI", "SwiftUICore", "MapKit", "Charts", "PhotosUI", "AVKit", "StoreKit",
        "WidgetKit", "SafariServices", "QuickLook", "AuthenticationServices", "TipKit",
        "WebKit", "HealthKitUI", "MusicKit", "RealityKit", "SceneKit", "SpriteKit"
    ]

    private static let isFrameworkType = TypeNameMemo(.qualified) { qualifiedName -> Bool in
        let module = qualifiedName.prefix { $0 != "." }
        return module.hasPrefix("_") || frameworkModules.contains(String(module))
    }

    /// Generic shim. Swift auto-opens the `any View` existential into `V`,
    /// giving access to the concrete `V.Body` associated type.
    private static func bodyIfComposite<V: View>(_ view: V) -> Any? {
        // Primitive views declare `typealias Body = Never`.
        if V.Body.self == Never.self { return nil }
        // Composite view — safe to evaluate.
        return view.body
    }

    // MARK: - String helpers

    private static func findFirstString(under value: Any, maxDepth: Int) -> String? {
        if maxDepth < 0 { return nil }

        // An Image's first stored string is its asset/symbol NAME
        // ("chevron.right") — never user-facing text. Skip the whole subtree
        // so an icon placed before a control's text can't hijack the title.
        if baseTypeName(type(of: value)) == "Image" {
            return nil
        }

        if let s = value as? String {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? nil : t
        }
        if let attr = value as? NSAttributedString {
            let t = attr.string.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? nil : t
        }
        if let resolved = value as? LocalizedStringKey {
            // LocalizedStringKey hides its key in a stored `key` String.
            if let k = findStoredString(in: resolved, named: "key") { return k }
        }

        let mirror = Mirror(reflecting: value)
        for child in mirror.children {
            if let found = findFirstString(under: child.value, maxDepth: maxDepth - 1) {
                return found
            }
        }
        return nil
    }

    /// First stored child carrying any of `labels`, searched through the
    /// superclass-mirror chain.
    private static func anyStoredChild(of value: Any, named labels: [String]) -> Any? {
        var mirror: Mirror? = Mirror(reflecting: value)
        while let m = mirror {
            for child in m.children {
                if let label = child.label, labels.contains(label) { return child.value }
            }
            mirror = m.superclassMirror
        }
        return nil
    }

    private static func findStoredString(in value: Any, named property: String) -> String? {
        var mirror: Mirror? = Mirror(reflecting: value)
        while let m = mirror {
            for child in m.children where child.label == property {
                if let s = child.value as? String {
                    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
                    return t.isEmpty ? nil : t
                }
                if let nested = findFirstString(under: child.value, maxDepth: 2) {
                    return nested
                }
            }
            mirror = m.superclassMirror
        }
        return nil
    }

    /// Type name with generic arguments stripped ("ModifiedContent<…>" →
    /// "ModifiedContent"), memoized per type.
    private static let baseTypeName = TypeNameMemo { name -> String in
        if let idx = name.firstIndex(of: "<") {
            return String(name[..<idx])
        }
        return name
    }

    private static let isModifierType = TypeNameMemo { $0.contains("Modifier") }
}

// MARK: - Hosted screen type

extension SwiftUIReflection {

    /// Stored fields that wrap a screen's root view, tried in this order: a modifier's
    /// `content`, `AnyView`'s `storage` and its `view`, a navigation container's `root`, the
    /// shown branch of an `if`/`else`, and an optional view's value.
    private static let screenWrapperLabels = [
        "content", "storage", "view", "root", "trueContent", "falseContent", "some"
    ]

    /// Destinations SwiftUI builds on demand keep the view in a closure; the view type is the
    /// wrapper's last generic argument.
    private static let lazyDestinationPrefixes = [
        "SwiftUI.ParameterizedLazyView<", "SwiftUICore.ParameterizedLazyView<"
    ]

    /// Real roots resolve within a few wrappers; deeper chains are not screen wrappers.
    private static let maxScreenWrapperHops = 12

    /// Beside Apple frameworks, standard-library and SDK views never name an app screen.
    private static let nonAppModules: Set<String> = ["Swift", "Userpilot"]

    /// The app-defined view a hosting controller displays: `CartView` for a root of
    /// `CartView`, `CartView().padding()`, `AnyView(CartView())`, `NavigationStack { CartView() }`,
    /// the shown branch of an `if`/`else`, or a `navigationDestination(for:)` destination.
    /// Follows only wrapper fields of the public `rootView` and never evaluates `body`, then
    /// falls back to the controller's generic class name. Nil when neither names an app view.
    static func hostedScreenViewName(of controller: UIViewController) -> String? {
        hostedRootViewName(of: controller)
            ?? hostedViewName(inClassName: String(reflecting: type(of: controller)))
    }

    private static func hostedRootViewName(of controller: UIViewController) -> String? {
        guard var current = rootView(of: controller) else { return nil }
        for _ in 0..<maxScreenWrapperHops {
            let currentType = type(of: current)
            if current is any View, let name = appViewTypeName(currentType) { return name }
            if isLazyDestinationType(currentType) { return lazyDestinationName(currentType) }
            guard let wrapped = screenWrapperLabels.lazy
                .compactMap({ anyStoredChild(of: current, named: [$0]) })
                .first
            else { return nil }
            current = wrapped
        }
        return nil
    }

    private static let isLazyDestinationType = TypeNameMemo(.qualified) { qualifiedName in
        lazyDestinationPrefixes.contains { qualifiedName.hasPrefix($0) }
    }

    private static let lazyDestinationName = TypeNameMemo<String?>(.qualified) {
        lazyDestinationViewName(inTypeName: $0)
    }

    /// `SwiftUI.UIHostingController<SwiftUI.ModifiedContent<MyApp.CartView, …>>` → `CartView`.
    /// Unwraps modifiers to their content; erased (`AnyView`) and framework roots yield nil.
    static func hostedViewName(inClassName qualifiedName: String) -> String? {
        guard let root = genericArguments(of: qualifiedName).first else { return nil }
        return appTypeName(qualifiedName: unwrappingModifiers(root))
    }

    /// `SwiftUI.ParameterizedLazyView<MyApp.Route, MyApp.DetailView>` → `DetailView`. A
    /// destination that switches between views lists every branch in its type, so it stays
    /// unnamed rather than guessing which one is shown.
    static func lazyDestinationViewName(inTypeName qualifiedName: String) -> String? {
        guard lazyDestinationPrefixes.contains(where: { qualifiedName.hasPrefix($0) }),
              let content = genericArguments(of: qualifiedName).last
        else { return nil }
        return appTypeName(qualifiedName: unwrappingModifiers(content))
    }

    private static func unwrappingModifiers(_ qualifiedName: String) -> String {
        var root = qualifiedName
        while isModifiedContent(root), let content = genericArguments(of: root).first {
            root = content
        }
        return root
    }

    /// Module-free name of an app-defined type without generic arguments, such as
    /// `Checkout.ReceiptView` for `MyApp.Checkout.ReceiptView<MyApp.Item>`. A file-private
    /// type's `(unknown context at $…)` segment is dropped and `(Name in _…)` keeps `Name`.
    /// Nil for Apple framework, standard-library and SDK types.
    static func appTypeName(qualifiedName: String) -> String? {
        let genericStart = qualifiedName.firstIndex(of: "<") ?? qualifiedName.endIndex
        let segments = qualifiedName[..<genericStart]
            .split(separator: ".")
            .compactMap(declaredName)
        guard segments.count > 1, let module = segments.first, !module.hasPrefix("_"),
              !frameworkModules.contains(String(module)), !nonAppModules.contains(String(module))
        else { return nil }
        return segments.dropFirst().joined(separator: ".")
    }

    private static let appViewTypeName = TypeNameMemo<String?>(.qualified) { appTypeName(qualifiedName: $0) }

    private static func declaredName(_ segment: Substring) -> Substring? {
        guard segment.hasPrefix("(") else { return segment }
        guard let separator = segment.range(of: " in ") else { return nil }
        return segment[segment.index(after: segment.startIndex)..<separator.lowerBound]
    }

    private static func isModifiedContent(_ qualifiedName: String) -> Bool {
        qualifiedName.hasPrefix("SwiftUI.ModifiedContent<") || qualifiedName.hasPrefix("SwiftUICore.ModifiedContent<")
    }

    /// Top-level arguments of `Outer<First, Second<…>>`, respecting nested brackets.
    private static func genericArguments(of qualifiedName: String) -> [String] {
        guard let open = qualifiedName.firstIndex(of: "<") else { return [] }
        var arguments: [String] = []
        var start = qualifiedName.index(after: open)
        var depth = 0
        for index in qualifiedName[start...].indices {
            let character = qualifiedName[index]
            if depth == 0, character == ">" || character == "," {
                arguments.append(qualifiedName[start..<index].trimmingCharacters(in: .whitespaces))
                if character == ">" { return arguments }
                start = qualifiedName.index(after: index)
            }
            if character == "<" { depth += 1 }
            if character == ">" { depth -= 1 }
        }
        return []
    }
}
