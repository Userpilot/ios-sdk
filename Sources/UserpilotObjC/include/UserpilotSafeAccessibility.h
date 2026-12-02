//
//  UserpilotSafeAccessibility.h
//  Userpilot SDK
//
//  Created by Userpilot on 08/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Reads UIKit accessibility attributes for Swift capture code.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Recycled cells and detached accessibility elements can raise exceptions in their getters.
/// Each accessor checks for a public UIKit selector before calling it and catches exceptions before returning to Swift.
/// Failed reads return nil, NO, zero, or CGRectNull according to the return type.
/// The Userpilot prefix avoids class-name collisions in the process-wide Objective-C namespace.
@interface UserpilotSafeAccessibility : NSObject

/// `[object isAccessibilityElement]`. NO on failure.
+ (BOOL)isAccessibilityElementOnObject:(id)object
    NS_SWIFT_NAME(isAccessibilityElement(on:));

/// `[object accessibilityElementCount]`. 0 on failure.
+ (NSInteger)elementCountOnObject:(id)object
    NS_SWIFT_NAME(elementCount(on:));

/// Returns the container element at the given index, or nil if the lookup fails.
+ (nullable id)elementAtIndex:(NSInteger)index onObject:(id)object
    NS_SWIFT_NAME(element(at:on:));

/// Returns the container’s explicitly supplied elements if the getter supplies an array.
+ (nullable NSArray *)accessibilityElementsOfObject:(id)object
    NS_SWIFT_NAME(accessibilityElements(of:));

/// `[object accessibilityFrame]` (screen coordinates).
/// CGRectNull on failure.
+ (CGRect)accessibilityFrameOfObject:(id)object
    NS_SWIFT_NAME(accessibilityFrame(of:));

/// `[object accessibilityTraits]`. 0 (no traits) on failure.
+ (UIAccessibilityTraits)accessibilityTraitsOfObject:(id)object
    NS_SWIFT_NAME(accessibilityTraits(of:));

/// Returns the accessibility label if the getter supplies a string.
+ (nullable NSString *)accessibilityLabelOfObject:(id)object
    NS_SWIFT_NAME(accessibilityLabel(of:));

/// Returns the accessibility value if the getter supplies a string.
+ (nullable NSString *)accessibilityValueOfObject:(id)object
    NS_SWIFT_NAME(accessibilityValue(of:));

/// Returns the accessibility hint if the getter supplies a string.
+ (nullable NSString *)accessibilityHintOfObject:(id)object
    NS_SWIFT_NAME(accessibilityHint(of:));

/// `[object accessibilityIdentifier]` (UIAccessibilityIdentification).
/// Returns nil if the identifier is unavailable.
+ (nullable NSString *)accessibilityIdentifierOfObject:(id)object
    NS_SWIFT_NAME(accessibilityIdentifier(of:));

@end

NS_ASSUME_NONNULL_END
