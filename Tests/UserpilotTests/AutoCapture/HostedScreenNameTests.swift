//
//  HostedScreenNameTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 05/12/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Pins how a SwiftUI-owned hosting controller is named after the app view it displays,
//  and how that name becomes the screen identity and interaction title.
//

import SwiftUI
import XCTest
@testable import Userpilot

final class HostedScreenNameTests: XCTestCase {

    // MARK: - Root view walk

    func testHostedScreenViewName_namesPlainAndWrappedRoots() {
        XCTAssertEqual(hostedName(CartScreen()), "CartScreen")
        XCTAssertEqual(hostedName(CartScreen().padding().background(Color.red)), "CartScreen")
        XCTAssertEqual(hostedName(AnyView(CartScreen())), "CartScreen")
        XCTAssertEqual(hostedName(AnyView(CartScreen().padding())), "CartScreen")
    }

    func testHostedScreenViewName_namesNavigationStackRoot() throws {
        guard #available(iOS 16.0, *) else { throw XCTSkip("NavigationStack requires iOS 16") }
        XCTAssertEqual(hostedName(NavigationStack { CartScreen() }), "CartScreen")
    }

    func testHostedScreenViewName_keepsNamespaceAndDropsGenericsAndPrivateContext() {
        XCTAssertEqual(hostedName(ListScreen<Int>()), "ListScreen")
        XCTAssertEqual(hostedName(Checkout.ReceiptScreen()), "Checkout.ReceiptScreen")
    }

    func testHostedScreenViewName_followsTheShownBranchOfConditionalRoots() {
        XCTAssertEqual(hostedName(conditionalRoot(showsCart: true)), "CartScreen")
        XCTAssertEqual(hostedName(conditionalRoot(showsCart: false)), "ListScreen")
        XCTAssertEqual(hostedName(optionalRoot(showsCart: true)), "CartScreen")
        XCTAssertNil(hostedName(optionalRoot(showsCart: false)))
    }

    func testLazyDestinationViewName_namesSingleViewDestinationsOnly() {
        XCTAssertEqual(SwiftUIReflection.lazyDestinationViewName(
            inTypeName: "SwiftUI.ParameterizedLazyView<MyApp.Route, "
                + "SwiftUI.ModifiedContent<MyApp.DetailView, SwiftUI._PaddingLayout>>"
        ), "DetailView")
        XCTAssertNil(SwiftUIReflection.lazyDestinationViewName(
            inTypeName: "SwiftUI.ParameterizedLazyView<MyApp.Route, "
                + "SwiftUI._ConditionalContent<MyApp.DetailView, MyApp.EditView>>"
        ), "A destination switching between views must not guess")
        XCTAssertNil(SwiftUIReflection.lazyDestinationViewName(
            inTypeName: "SwiftUI.ForEach<Swift.Array<Swift.Int>, Swift.Int, MyApp.Row>"
        ))
    }

    func testHostedScreenViewName_isNilForFrameworkAndErasedFrameworkRoots() {
        XCTAssertNil(hostedName(Text("Home").padding()))
        XCTAssertNil(hostedName(AnyView(Text("Home"))))
        XCTAssertNil(SwiftUIReflection.hostedScreenViewName(of: UIViewController()))
    }

    // MARK: - Class name fallback

    func testHostedViewNameInClassName_unwrapsModifiersAndSkipsErasedRoots() {
        XCTAssertEqual(
            SwiftUIReflection.hostedViewName(inClassName: "SwiftUI.UIHostingController<MyApp.CartView>"),
            "CartView"
        )
        XCTAssertEqual(SwiftUIReflection.hostedViewName(
            inClassName: "SwiftUI.UIHostingController<SwiftUI.ModifiedContent<SwiftUI.ModifiedContent<MyApp.CartView, "
                + "SwiftUI._PaddingLayout>, SwiftUI._BackgroundModifier<SwiftUI.Color>>>"
        ), "CartView")
        XCTAssertEqual(
            SwiftUIReflection.hostedViewName(inClassName: "SwiftUI.UIHostingController<MyApp.ListScreen<MyApp.Item>>"),
            "ListScreen"
        )
        XCTAssertNil(SwiftUIReflection.hostedViewName(inClassName: "SwiftUI.UIHostingController<SwiftUI.AnyView>"))
        XCTAssertNil(SwiftUIReflection.hostedViewName(inClassName: "MyApp.HomeViewController"))
    }

    func testAppTypeName_acceptsOnlyAppModules() {
        XCTAssertEqual(
            SwiftUIReflection.appTypeName(qualifiedName: "MyApp.Checkout.ReceiptView<MyApp.Item>"),
            "Checkout.ReceiptView"
        )
        XCTAssertEqual(
            SwiftUIReflection.appTypeName(qualifiedName: "MyApp.(unknown context at $10a2c).SettingsView"),
            "SettingsView"
        )
        XCTAssertEqual(SwiftUIReflection.appTypeName(qualifiedName: "MyApp.(SettingsView in _6F2A8B)"), "SettingsView")
        XCTAssertNil(SwiftUIReflection.appTypeName(qualifiedName: "SwiftUI.Text"))
        XCTAssertNil(SwiftUIReflection.appTypeName(qualifiedName: "_MapKit_SwiftUI.Map<SwiftUI.EmptyView>"))
        XCTAssertNil(SwiftUIReflection.appTypeName(qualifiedName: "Swift.Optional<MyApp.CartView>"))
        XCTAssertNil(SwiftUIReflection.appTypeName(qualifiedName: "Userpilot.ScreenNameBridge"))
        XCTAssertNil(SwiftUIReflection.appTypeName(qualifiedName: "CartView"))
    }

    // MARK: - Resolver

    func testHostedScreenName_prefersDeveloperNameOverViewType() {
        let host = UIHostingController(rootView: CartScreen())
        XCTAssertEqual(ScreenNameResolver.hostedScreenName(for: host), "CartScreen")

        host.userpilotSwiftUIScreenName = "Checkout"
        XCTAssertEqual(ScreenNameResolver.hostedScreenName(for: host), "Checkout")
    }

    func testResolvedName_usesViewTypeBeforeTitles() {
        let host = UIHostingController(rootView: CartScreen())
        host.title = "Cart"
        host.navigationItem.title = "Cart"

        XCTAssertEqual(ScreenNameResolver.resolvedName(for: host), "CartScreen")
    }

    func testHostedScreenName_leavesAppSubclassesAndUIKitControllersUnchanged() {
        let subclass = CartHostingController(rootView: CartScreen())

        XCTAssertNil(ScreenNameResolver.hostedScreenName(for: subclass))
        XCTAssertEqual(ScreenNameResolver.resolvedName(for: subclass), "CartHostingController")
        XCTAssertNil(ScreenNameResolver.hostedScreenName(for: UIViewController()))
    }

    // MARK: - Payload identity

    func testHostedPayload_usesHostedNameForIdentityAndTitleUnderEverySetting() {
        var payload = ScreenTrackingPayload(screenTitle: "UIHostingController<CartScreen>")
        payload.hostedScreenName = "CartScreen"

        XCTAssertEqual(payload.screenEventIdentity(framework: .UIKit), "CartScreen")
        XCTAssertEqual(payload.screenEventIdentity(framework: .SwiftUI), "CartScreen")
        XCTAssertEqual(payload.toEventDictionary()["title"], "CartScreen")
        XCTAssertEqual(payload.toDictionary()["screen_class"] as? String, "UIHostingController<CartScreen>")
    }

    func testUnnamedPayload_keepsExistingIdentity() {
        let payload = ScreenTrackingPayload(screenTitle: "HomeViewController")

        XCTAssertEqual(payload.screenEventIdentity(framework: .UIKit), "HomeViewController")
        XCTAssertEqual(payload.toEventDictionary()["title"], "HomeViewController")
    }

    // MARK: - Helpers

    private func hostedName<Content: View>(_ rootView: Content) -> String? {
        SwiftUIReflection.hostedScreenViewName(of: UIHostingController(rootView: rootView))
    }

    @ViewBuilder
    private func conditionalRoot(showsCart: Bool) -> some View {
        if showsCart { CartScreen() } else { ListScreen<Int>() }
    }

    @ViewBuilder
    private func optionalRoot(showsCart: Bool) -> some View {
        if showsCart { CartScreen() }
    }
}

private struct CartScreen: View {
    var body: some View { Text("Cart") }
}

private struct ListScreen<Item>: View {
    var body: some View { Text("List") }
}

private enum Checkout {
    struct ReceiptScreen: View {
        var body: some View { Text("Receipt") }
    }
}

private final class CartHostingController: UIHostingController<CartScreen> {}
