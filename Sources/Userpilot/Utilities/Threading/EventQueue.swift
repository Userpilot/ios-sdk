//
//  EventQueue.swift
//  Userpilot SDK
//
//  Created by Userpilot on 02/11/2025.
//  Copyright © 2025 Userpilot. All rights reserved.
//
//  Thread-safe FIFO queue with optional prioritization for internal events.
//

import Foundation

internal final class EventQueue<Element> {
    private var queue: [Element] = []
    private let dispatchQueue = DispatchQueue(
        label: "com.userpilot.event-queue",
        attributes: .concurrent
    )

    // MARK: - Write operations (exclusive)

    /// Internal events go to the front, ahead of earlier internal events. Other events retain arrival order.
    public func enqueue(_ event: Element, isInternalEvent: Bool = false) {
        dispatchQueue.sync(flags: .barrier) {
            if isInternalEvent {
                self.queue.insert(event, at: 0)
            } else {
                self.queue.append(event)
            }
        }
    }

    @discardableResult
    public func dequeue() -> Element? {
        dispatchQueue.sync(flags: .barrier) {
            if !queue.isEmpty {
                return queue.removeFirst()
            }
            return nil
        }
    }

    public func clear() {
        dispatchQueue.sync(flags: .barrier) {
            self.queue.removeAll()
        }
    }

    public func deleteFirst() {
        dispatchQueue.sync(flags: .barrier) {
            if !self.queue.isEmpty {
                self.queue.removeFirst()
            }
        }
    }

    // MARK: - Read operations (shared reads)

    public func peek() -> Element? {
        dispatchQueue.sync {
            queue.first
        }
    }

    public func size() -> Int {
        dispatchQueue.sync {
            queue.count
        }
    }

    public func isEmpty() -> Bool {
        dispatchQueue.sync {
            queue.isEmpty
        }
    }

    public func getAll() -> [Element] {
        dispatchQueue.sync {
            queue
        }
    }

    /// Drains one snapshot atomically so events arriving after the drain stay queued.
    public func getAndClear() -> [Element] {
        dispatchQueue.sync(flags: .barrier) {
            let events = queue
            queue.removeAll()
            return events
        }
    }

    public func contains(_ event: Element, where compare: (Element, Element) -> Bool) -> Bool {
        dispatchQueue.sync {
            queue.contains(where: { compare($0, event) })
        }
    }

    public func find(where predicate: (Element) -> Bool) -> Element? {
        dispatchQueue.sync {
            queue.first(where: predicate)
        }
    }

    public func getFirst() -> Element? {
        dispatchQueue.sync {
            queue.first
        }
    }
}
