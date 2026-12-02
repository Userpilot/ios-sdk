//
//  UserpilotSafeKVC.m
//  Userpilot SDK
//
//  Created by Userpilot on 08/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Guards native key-value reads against Objective-C exceptions before returning results to Swift.
//

#import "UserpilotSafeKVC.h"
#import <objc/runtime.h>

@implementation UserpilotSafeKVC

+ (nullable id)valueForKey:(NSString *)key onObject:(id)obj {
    if (obj == nil || key.length == 0) return nil;

    // Skip missing getters before invoking KVC. A present getter can still raise inside the call.
    if (![self object:obj respondsToKey:key]) return nil;

    id result = nil;
    @try {
        result = [obj valueForKey:key];
    } @catch (NSException *exception) {
        // Swift callers treat a throwing host getter as a missing value.
        return nil;
    } @catch (...) {
        return nil;
    }
    return result;
}

+ (BOOL)object:(id)obj respondsToKey:(NSString *)key {
    if (obj == nil || key.length == 0) return NO;

    SEL getter = NSSelectorFromString(key);
    if ([obj respondsToSelector:getter]) return YES;

    // KVC also accepts `is<Key>` and `_<key>` patterns, but we deliberately
    // do NOT support those — they tend to be private accessors, exactly
    // the surface that tends to throw.
    return NO;
}

@end
