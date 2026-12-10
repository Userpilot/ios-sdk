//
//  ScreenHierarchyTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 05/12/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Pins the root-down hierarchy of visible controllers sent as a screen's `screen_hierarchy`,
//  and the navigation back stack sent as its `screen_stack`.
//

import SwiftUI
import XCTest
@testable import Userpilot

final class ScreenHierarchyTests: XCTestCase {
    private var window: UIWindow!

    override func setUp() {
        super.setUp()
        // Presentation and SwiftUI navigation containers need a window attached to a scene.
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        window = scene.map(UIWindow.init(windowScene:)) ?? UIWindow(frame: UIScreen.main.bounds)
    }

    override func tearDown() {
        window.rootViewController?.dismiss(animated: false)
        window.isHidden = true
        window = nil
        super.tearDown()
    }

    // MARK: - UIKit

    func testHierarchy_followsSelectedTabAndNavigationTop() {
        let home = HomeViewController()
        let tabs = UITabBarController()
        tabs.viewControllers = [UINavigationController(rootViewController: home), SettingsViewController()]
        show(tabs)

        XCTAssertEqual(home.buildScreenHierarchy(), "UITabBarController/UINavigationController/HomeViewController")
    }

    func testHierarchy_isNilForControllersNoLongerVisible() {
        let home = HomeViewController()
        let detail = DetailViewController()
        let navigation = UINavigationController(rootViewController: home)
        navigation.setViewControllers([home, detail], animated: false)
        show(navigation)

        XCTAssertEqual(detail.buildScreenHierarchy(), "UINavigationController/DetailViewController")
        XCTAssertNil(home.buildScreenHierarchy())
        XCTAssertNil(DetailViewController().buildScreenHierarchy(), "A controller outside a window has no hierarchy")
    }

    func testHierarchy_listsVisibleSiblingsSortedAndSkipsHiddenOnes() {
        let container = ContainerViewController()
        let left = SettingsViewController()
        let right = DetailViewController()
        let hidden = HomeViewController()
        embed([right, left, hidden], in: container)
        hidden.view.isHidden = true
        show(container)

        XCTAssertEqual(
            left.buildScreenHierarchy(),
            "ContainerViewController/DetailViewController|SettingsViewController"
        )
        XCTAssertNil(hidden.buildScreenHierarchy())
    }

    func testHierarchy_continuesFromPresenterContentIntoPresentedScreen() {
        let home = HomeViewController()
        let navigation = UINavigationController(rootViewController: home)
        show(navigation)

        // UIKit links presenter and presented synchronously; the test host never finishes
        // the transition, so the presenter's hierarchy stands in for the presented screen's.
        navigation.present(DetailViewController(), animated: false)

        XCTAssertEqual(
            home.buildScreenHierarchy(),
            "UINavigationController/HomeViewController/DetailViewController[bottom_sheet]"
        )
    }

    func testHierarchy_marksAFullScreenPresentationAsModalAndOnlyItsRoot() {
        let home = HomeViewController()
        let navigation = UINavigationController(rootViewController: home)
        show(navigation)

        let presented = UINavigationController(rootViewController: DetailViewController())
        presented.modalPresentationStyle = .fullScreen
        navigation.present(presented, animated: false)

        XCTAssertEqual(
            home.buildScreenHierarchy(),
            "UINavigationController/HomeViewController/UINavigationController[modal]/DetailViewController"
        )
    }

    func testHierarchy_skipsPresentedAlerts() {
        let home = HomeViewController()
        let navigation = UINavigationController(rootViewController: home)
        show(navigation)

        navigation.present(UIAlertController(title: nil, message: nil, preferredStyle: .alert), animated: false)

        XCTAssertEqual(home.buildScreenHierarchy(), "UINavigationController/HomeViewController")
    }

    func testHierarchy_namesHostedScreensAndStripsGenericArguments() {
        let host = UIHostingController(rootView: OrdersScreen())
        let container = ContainerViewController()
        embed([host, GenericViewController<Int>()], in: container)
        show(container)

        XCTAssertEqual(host.buildScreenHierarchy(), "ContainerViewController/GenericViewController|OrdersScreen")
    }

    // MARK: - SwiftUI containers

    func testHierarchy_namesNavigationStackDestinationUnderPublicContainerName() throws {
        guard #available(iOS 16.0, *) else { throw XCTSkip("NavigationStack requires iOS 16") }
        show(UIHostingController(rootView: RootScreen(content: NavigationStack(path: .constant([1])) {
            OrdersScreen().navigationDestination(for: Int.self) { _ in DetailScreen().padding() }
        })))

        let destination = try XCTUnwrap(visibleSwiftUIHost {
            ScreenNameResolver.hostedScreenName(for: $0) == "DetailScreen"
        })

        XCTAssertEqual(destination.buildScreenHierarchy(), "RootScreen/UINavigationController/DetailScreen")
    }

    func testHierarchy_writesUnnamedTabsUnderPublicClassNames() throws {
        show(UIHostingController(rootView: RootScreen(content: TabView {
            OrdersScreen().tabItem { Text("Orders") }
            DetailScreen().tabItem { Text("Detail") }
        })))

        let tab = try XCTUnwrap(visibleSwiftUIHost { $0.parent is UITabBarController })

        XCTAssertNil(ScreenNameResolver.hostedScreenName(for: tab), "SwiftUI keeps no readable view type for tabs")
        XCTAssertEqual(tab.buildScreenHierarchy(), "RootScreen/UITabBarController/UIHostingController")
    }

    // MARK: - Stack

    func testStack_listsTheNavigationStackUpToTheShownScreen() {
        let home = HomeViewController()
        let detail = DetailViewController()
        let navigation = UINavigationController(rootViewController: home)
        navigation.setViewControllers([home, detail], animated: false)
        show(navigation)

        XCTAssertEqual(detail.buildScreenStack(), "HomeViewController/DetailViewController")
        XCTAssertEqual(detail.buildScreenHierarchy(), "UINavigationController/DetailViewController")
    }

    func testStack_sendsADeepStackWhole() {
        let stack: [UIViewController] = (0..<500).map {
            $0.isMultiple(of: 2) ? HomeViewController() : DetailViewController()
        }
        let navigation = UINavigationController()
        navigation.setViewControllers(stack, animated: false)
        show(navigation)

        let entries = stack.last?.buildScreenStack()?.split(separator: "/")
        XCTAssertEqual(entries?.count, 500)
        XCTAssertEqual(entries?.first, "HomeViewController")
        XCTAssertEqual(entries?.last, "DetailViewController")
    }

    func testStack_isNilBelowTheTopItemAndOutsideNavigation() {
        let home = HomeViewController()
        let navigation = UINavigationController(rootViewController: home)
        navigation.setViewControllers([home, DetailViewController()], animated: false)
        show(navigation)

        XCTAssertNil(home.buildScreenStack(), "A screen below the top item is not the one shown")
        XCTAssertNil(SettingsViewController().buildScreenStack(), "A screen outside navigation has no stack")
    }

    func testStack_endsWithTheItemContainingAnEmbeddedScreen() {
        let home = HomeViewController()
        let container = ContainerViewController()
        let orders = UIHostingController(rootView: OrdersScreen())
        embed([orders], in: container)
        let navigation = UINavigationController(rootViewController: home)
        navigation.setViewControllers([home, container], animated: false)
        show(navigation)

        XCTAssertEqual(orders.buildScreenStack(), "HomeViewController/ContainerViewController")
    }

    func testStack_namesHostedScreensPushedInUIKitByViewType() {
        let home = HomeViewController()
        let orders = UIHostingController(rootView: OrdersScreen())
        let detail = DetailViewController()
        let navigation = UINavigationController(rootViewController: home)
        navigation.setViewControllers([home, orders, detail], animated: false)
        show(navigation)

        XCTAssertEqual(detail.buildScreenStack(), "HomeViewController/OrdersScreen/DetailViewController")
    }

    func testStack_namesNavigationStackDestinationsByViewType() throws {
        guard #available(iOS 16.0, *) else { throw XCTSkip("NavigationStack requires iOS 16") }
        show(UIHostingController(rootView: RootScreen(content: NavigationStack(path: .constant([1])) {
            OrdersScreen().navigationDestination(for: Int.self) { _ in DetailScreen().padding() }
        })))

        let destination = try XCTUnwrap(visibleSwiftUIHost {
            ScreenNameResolver.hostedScreenName(for: $0) == "DetailScreen"
        })

        XCTAssertEqual(
            destination.buildScreenStack(),
            "UIHostingController/DetailScreen",
            "SwiftUI keeps no readable view type for a stack's root"
        )
    }

    // MARK: - Payload

    func testPayload_sendsScreenStackOnlyWhenPresent() {
        var payload = ScreenTrackingPayload(screenTitle: "DetailViewController")
        XCTAssertNil(payload.toDictionary()["screen_stack"])

        payload.screenStack = "HomeViewController/DetailViewController"

        XCTAssertEqual(payload.toDictionary()["screen_stack"] as? String, "HomeViewController/DetailViewController")
        XCTAssertNil(payload.toEventDictionary()["screen_stack"], "Interactions don't repeat the stack")
        XCTAssertNil(ScreenTrackingPayload(screenTitle: "Manual").toEventDictionary()["screen_stack"])
        XCTAssertNil(payload.toWrapperEventDictionary()["screen_stack"], "Wrappers send their own screen context")
    }

    func testPayload_interactionsRepeatTheControllerClass() {
        let hosted = ScreenTrackingPayload(
            currentScreen: "SaveCustomerCardView",
            screenClass: "UIHostingController<SaveCustomerCardView>",
            screenType: "UIHostingController",
            navigationTitle: nil,
            isUserpilotContainerClass: false,
            vcAccessibilityIdentifier: nil,
            vcAccessibilityLabel: nil
        )

        XCTAssertEqual(hosted.toEventDictionary()["screen_class"], "UIHostingController<SaveCustomerCardView>")
        XCTAssertNil(ScreenTrackingPayload(screenTitle: "Checkout").toEventDictionary()["screen_class"],
                     "A manual screen has no controller class")
    }

    func testPayload_interactionsSendTheScreenNameExceptAfterAManualScreen() {
        func captured(_ name: String) -> ScreenTrackingPayload {
            ScreenTrackingPayload(
                currentScreen: name,
                screenClass: "CartViewController",
                screenType: "UIViewController",
                navigationTitle: nil,
                isUserpilotContainerClass: false,
                vcAccessibilityIdentifier: nil,
                vcAccessibilityLabel: nil
            )
        }

        XCTAssertEqual(captured("Cart").toEventDictionary()["screen_name"], "Cart")
        XCTAssertEqual(captured("CartViewController").toEventDictionary()["screen_name"], "CartViewController",
                       "Autocaptured screens keep the name even when it equals the title")
        XCTAssertNil(ScreenTrackingPayload(screenTitle: "Checkout").toEventDictionary()["screen_name"])
    }

    func testPayload_sendsScreenHierarchyOnlyWhenPresent() {
        var payload = ScreenTrackingPayload(screenTitle: "HomeViewController")
        XCTAssertNil(payload.toDictionary()["screen_hierarchy"])

        payload.screenHierarchy = "UINavigationController/HomeViewController"

        XCTAssertEqual(
            payload.toDictionary()["screen_hierarchy"] as? String,
            "UINavigationController/HomeViewController"
        )
        XCTAssertNil(payload.toDictionary()["pathname"], "pathname keeps its existing meaning and stays unsent on iOS")
        XCTAssertEqual(payload.toEventDictionary()["screen_hierarchy"], "UINavigationController/HomeViewController")
        XCTAssertNil(ScreenTrackingPayload(screenTitle: "Manual").toEventDictionary()["screen_hierarchy"])
        XCTAssertNil(payload.toWrapperEventDictionary()["screen_hierarchy"], "Wrappers send their own screen context")
    }

    // MARK: - Helpers

    private func show(_ root: UIViewController) {
        window.rootViewController = root
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
    }

    private func embed(_ children: [UIViewController], in container: UIViewController) {
        for child in children {
            container.addChild(child)
            container.view.addSubview(child.view)
            child.didMove(toParent: container)
        }
    }

    /// SwiftUI builds its navigation and tab controllers over a few run loop turns.
    private func visibleSwiftUIHost(where matches: (UIViewController) -> Bool) -> UIViewController? {
        let deadline = Date().addingTimeInterval(2)
        while Date() < deadline {
            if let host = visibleControllers(from: window.rootViewController).first(where: { controller in
                controller !== window.rootViewController && SwiftUIDetection.isFrameworkHostingController(controller)
                    && controller.viewIfLoaded?.window != nil && matches(controller)
            }) {
                return host
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        return nil
    }

    private func visibleControllers(from controller: UIViewController?) -> [UIViewController] {
        guard let controller else { return [] }
        return [controller] + controller.children.flatMap(visibleControllers)
    }
}

private final class HomeViewController: UIViewController {}
private final class DetailViewController: UIViewController {}
private final class SettingsViewController: UIViewController {}
private final class ContainerViewController: UIViewController {}
private final class GenericViewController<Value>: UIViewController {}

private struct RootScreen<Content: View>: View {
    let content: Content
    var body: some View { content }
}

private struct OrdersScreen: View {
    var body: some View { Text("Orders") }
}

private struct DetailScreen: View {
    var body: some View { Text("Detail") }
}

// MARK: - Interaction throttling

extension ScreenHierarchyTests {
    func testThrottleKey_screensSharingAClassStayApart() {
        func tap(on title: String) -> Event {
            Event(
                type: .autoCaptureEvent,
                screen: ["title": title, "screen_class": "UIHostingController<AnyView>"],
                interactionEventName: "tap"
            )
        }

        XCTAssertNotEqual(tap(on: "CartView").trackEventThrottleKey(), tap(on: "ProfileView").trackEventThrottleKey())
    }
}
