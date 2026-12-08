//
//  MapTables.swift
//  refactor
//
//  Created by Filip Šašala on 27/08/2024.
//

internal enum MapTables {

    internal typealias ReactorType = AnyObject

    // State of a reactor
    static let state = WeakMapTable<ReactorType, Any>()

    // Initial state of a reactor
    static let initialState = WeakMapTable<ReactorType, Any>()

    // Number of currently running asynchronous tasks for an event of a reactor
    static let runningEvents = WeakMapTable<ReactorType, EventTaskRegistry>()

    // Running fetch tasks grouped by their target state property
    static let fetchRegistry = WeakMapTable<ReactorType, FetchRegistry>()

    // Subscriptions of a reactor (new way)
    static let subscriptions = WeakMapTable<ReactorType, SubscriptionRegistry>()

    // Debouncers of a reactor
    static let debouncers = WeakMapTable<ReactorType, DebouncerRegistry>()

    // State stream cancellable (Combine)
    static let stateStreams = WeakMapTable<ReactorType, Any>()

    // Event stream cancellable (Combine)
    static let eventStreams = WeakMapTable<ReactorType, Any>()

    // Logger for each reactor type or `nil` for disabled logging
    static let loggers = WeakMapTable<ReactorType, ReactorLogger?>()

    // Semaphore lock of an event (does not matter which reactor it's running on)
    static let eventLocks = WeakMapTable<EventIdentifier, AsyncSemaphore>()

}
