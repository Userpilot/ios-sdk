//
//  UserpilotSafeKVC.h
//  Userpilot SDK
//
//  Created by Userpilot on 08/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Reads public getter values for Swift capture code.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Some recycled views raise exceptions from their getters. The bridge catches them before they
/// reach Swift. Callers must supply a public getter name such as `text` or `currentTitle`.
/// The Userpilot prefix avoids class-name collisions in the process-wide Objective-C namespace.
@interface UserpilotSafeKVC : NSObject

/// Returns `[obj valueForKey:key]` if the call succeeds, or nil if it raises.
+ (nullable id)valueForKey:(NSString *)key onObject:(id)obj;

/// Checks for the exact getter selector before attempting KVC.
+ (BOOL)object:(id)obj respondsToKey:(NSString *)key;

@end

NS_ASSUME_NONNULL_END
