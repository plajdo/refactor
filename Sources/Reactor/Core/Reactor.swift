//
//  Reactor.swift
//  refactor
//
//  Created by Filip Šašala on 23/08/2024.
//

import AsyncAlgorithms
import Collections
import Observation

#if canImport(Combine)
import Combine
#endif

#if canImport(SwiftUI)
import SwiftUI
#endif

// MARK: - Reactor protocol

@MainActor @dynamicMemberLookup public protocol Reactor: AnyObject, Identifiable, Hashable {

    /// Internal events
    ///
    /// Used for actions invoked from an interaction with the UI.
    /// See ``send(action:)-8420z``
    ///
    /// Example usage:
    /// ```swift
    /// enum Action {
    ///     case increment
    ///     case decrement
    /// }
    /// ```
    associatedtype Action: Sendable

    /// External events
    ///
    /// Used for mutations which are a response to an external event or a side effect,
    /// such as response to a request or result of an asynchronous action.
    ///
    /// Example usage:
    /// ```swift
    /// enum Mutation {
    ///     case timerDidFinish
    ///     case didReceiveProfile(UserProfile)
    /// }
    /// ```
    associatedtype Mutation: Sendable

    /// Navigation destinations
    ///
    /// Destinations are used only as pointers to locations, which are supported
    /// for navigation from the View using this Reactor.
    ///
    /// The latest destination will be stored in ``destination-swift.property``
    /// and processed as an event in ``reduce(state:event:)``. It is the up to
    /// the user of the Reactor to react to changes of this property and perform
    /// necessary state, model and UI updates.
    ///
    /// - note: Reactor does not handle navigation to stay independent from
    /// any UI framework and navigation design pattern used.
    associatedtype Destination: Sendable
    
    /// The latest destination of this reactor.
    ///
    /// This property can be used in three ways:
    /// - as a property holding the current state of navigation, reacting to state
    /// changes by modifying the UI and vice-versa (eg. using SwiftUI's bindings).
    /// - as a property holding the latest navigation step, calling out to an external
    /// object responsible for handling navigation, or in ``reduce(state:event:)``.
    /// - a mix of both, check out `Router` library made for seamless integration
    /// of Reactor with SwiftUI navigation.
    var destination: Destination? { get set }

    /// State of the view
    ///
    /// ## In iOS 17+:
    /// Mark the state as an `@Observable` final class (from Observation framework).
    ///
    /// ```swift
    /// @Observable final class State {
    ///     var count: Int = 10
    /// }
    /// ```
    ///
    /// ## In iOS 16 and earlier:
    /// Mark the state as a `struct` and add `ObservableObject` conformance to
    /// the entire Reactor model.
    ///
    /// ```swift
    /// final class SampleViewModel: Reactor, ObservableObject {
    ///     // ...
    ///     struct State {
    ///         var count: Int = 10
    ///     }
    ///     // ...
    /// }
    /// ```
    associatedtype State

    /// Logger used for logging reactor events
    static var logger: ReactorLogger? { get }

    /// Initial state of the reactor
    ///
    /// This is a separate instance from ``state``, created by calling
    /// ``makeInitialState()``.
    ///
    /// - note: Using `initialState` is discouraged and is provided only for
    /// migration/backwards compatibility reasons.
    ///
    /// - warning: Take caution when using object references inside ``State``,
    /// as they can point to an object that may get mutated after the creation of initialState.
    var initialState: State { get }

    /// Constructor for this reactor's logger. Gets called once for
    /// every type of a Reactor (not per instance), logger is cached.
    ///
    /// Default logger is `PrintReactorLogger`, which prints output
    /// as text into standard output (console).
    ///
    /// - Returns: Logger for all instances of this Reactor type,
    // or `nil` to disable logging.
    static func makeLogger() -> ReactorLogger?

    /// Constructor for this reactor's initial state.
    ///
    /// This function may get called twice (once for default state, once
    /// for ``initialState``). If you intend to use `initialState`, try to
    /// make sure the returned state is a deep copy and has no references to shared
    /// objects to prevent further mutability.
    /// - Returns: Initial state of the reactor
    func makeInitialState() -> State

    /// Creates subscriptions to external events, that supply mutations to this Reactor.
    ///
    /// Call ``subscribe(to:map:)-(()->AsyncSequence<Value,Never>,_)`` inside this function to create subscriptions
    /// to data ``Publisher``-s outside of this Reactor.
    /// ```swift
    /// func transform() {
    ///     subscribe {
    ///         await ExternalTimer.shared.timePublisher
    ///     } map: {
    ///         Mutation.didChangeTime(seconds: $0)
    ///     }
    /// }
    /// ```
    ///
    /// This example will subscribe to an external ``Publisher`` that publishes
    /// current UNIX time every second.
    /// The result is mapped to a concrete mutation `didChangeTime` and
    /// the mutation is later processed in `reduce` function to change the state
    /// of the reactor.
    ///
    /// You can use multiple subscriptions to multiple external events.
    ///
    /// - important: Keep this function free of side effects, except calls to
    /// ``subscribe(to:map:)-(()->AsyncSequence<Value,Never>,_)``. This function may be invoked multiple times.
    func transform()

    #if canImport(Combine)
    /// Creates subscriptions to external events, that supply events to this Reactor.
    ///
    /// You override this function to merge your custom publisher chains with
    /// a provided event publisher (in parameter).
    /// ```swift
    /// func transform(event: AnyPublisher<Event.Kind, Never>) -> AnyPublisher<Event.Kind, Never> {
    ///     return event
    ///         .merge(with: myCustomPublisher.map { .mutation(.changeValue($0)) }
    ///         .eraseToAnyPublisher()
    /// }
    /// ```
    func transform(event: AnyPublisher<Event.Kind, Never>) -> AnyPublisher<Event.Kind, Never>
    #endif
    
    /// Reducer for this reactor. Reducer takes the current state and event (action or
    /// mutation), mutates the state and decides on the next steps. This is the main
    /// "logic" block of the Reactor.
    ///
    /// Switch over the `event.kind` to see the exact event received. You should
    /// handle all possible events that this reactor may receive.
    ///
    /// To chain another action to this event, call ``run(_:eventHandler:)`` and supply
    /// the event that required an action, as well as the action closure itself.
    ///
    /// ```swift
    /// func reduce(state: inout State, event: Event) {
    ///     switch event.kind {
    ///     case .action(.increment):
    ///         state.counter += 1
    ///     case .action(.decrement):
    ///         state.counter -= 1
    ///     case .mutation(.timerDidFinish):
    ///         state.counter = 0
    ///     case .mutation(.didReceiveProfile(let userProfile):
    ///         state.counter = userProfile.counter
    ///         run(event) { await fetchProfilePhoto() }
    ///     }
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - state: State of the Reactor at the time when an event was registered.
    ///   - event: Wrapper containing the action or mutation received. See ``Event``.
    func reduce(state: inout State, event: Event)

}

// MARK: - Dynamic member lookup

public extension Reactor {

    #if canImport(SwiftUI)
    func bind<T>(
        _ member: KeyPath<State, T>,
        action: @escaping (T) -> Action,
        file: StaticString = #file,
        line: UInt = #line, 
        column: UInt = #column,
        functionName: String = #function
    ) -> Binding<T> {
        let codeLocation = CodeLocationIdentifier(file, line, column, functionName: functionName)
        return Binding(get: {
            self.state[keyPath: member]
        }, set: { newValue in
            self._send(action: action(newValue), codeLocation: codeLocation)
        })
    }
    #endif

    subscript<T>(dynamicMember dynamicMember: KeyPath<State, T>) -> T {
        return state[keyPath: dynamicMember]
    }

    subscript<T>(dynamicMember dynamicMember: ReferenceWritableKeyPath<State, T>) -> T {
        return state[keyPath: dynamicMember]
    }

}

// MARK: - Default implementation

public extension Reactor {

    typealias Event = Reactor::Event<Action, Mutation, Destination>

    static var logger: (any ReactorLogger)? {
        MapTables.loggers.value(forKey: self, default: makeLogger())
    }

    var state: State {
        get {
            MapTables.state.forceCastedValue(forKey: self, default: makeInitialState())
        }
        set {
            MapTables.state.setValue(newValue, forKey: self)
        }
    }

    var initialState: State {
        MapTables.initialState.forceCastedValue(forKey: self, default: makeInitialState())
    }

    static func makeLogger() -> ReactorLogger? {
        return PrintReactorLogger()
    }

    func transform() {}

    #if canImport(Combine)
    func transform(event: AnyPublisher<Event.Kind, Never>) -> AnyPublisher<Event.Kind, Never> {
        return event
    }
    #endif

}

// MARK: - Public

public extension Reactor {

    typealias DebouncerResultHandler = (@Sendable () async -> Mutation?)

    /// Send an action to this Reactor. The Reactor will decide how to modify
    /// the ``State`` according to the implementation of ``reduce(state:event:)``
    /// function.
    ///
    /// - Parameter action: Action to process. See ``Action``.
    ///
    /// This is a "fire and forget" style of sending the action, as the action
    /// will be executed asynchronously in the background. The action does not
    /// support cancellation after being sent.
    func send(
        action: Action,
        file: StaticString = #file,
        line: UInt = #line,
        column: UInt = #column,
        functionName: String = #function
    ) {
        let codeLocation = CodeLocationIdentifier(file, line, column, functionName: functionName)
        _send(action: action, codeLocation: codeLocation)
    }

    /// Send an action to this Reactor. The Reactor will decide how to modify
    /// the ``State`` according to the implementation of ``reduce(state:event:)``
    /// function.
    ///
    /// - Parameter action: Action to process. See ``Action``.
    ///
    /// This is an asynchronous function that will resume once the action
    /// has completed all its side effects. You can cancel the action by cancelling the
    /// Task that has sent this action. Cancelling the task will not undo the changes
    /// to state that were already finished.
    ///
    /// - important: Depending on the action executed, processing an event may
    /// take a long time.
    func send(
        action: Action,
        file: StaticString = #file,
        line: UInt = #line,
        column: UInt = #column,
        functionName: String = #function
    ) async {
        let codeLocation = CodeLocationIdentifier(file, line, column, functionName: functionName)
        await _send(action: action, codeLocation: codeLocation)
    }

    /// Requests navigation to a destination from this Reactor. Reactor itself does
    /// not take any navigation actions - check out `Router`, or handle
    /// the navigation yourself.
    ///
    /// - Parameter destination: Requested destination or nil, if presented
    /// views should be dismissed
    ///
    /// Navigation in reactor is of a "fire and forget" style, meaning the programmer
    /// is responsible for handling all state, models and UI transitions.
    ///
    /// - note: Destination will be sent to the ``reduce(state:event:)``
    /// function and set to the ``destination-swift.property`` property.
    /// Reduce function is the place for modifying external state and handling
    /// navigation side effects.
    func send(
        destination: Destination?,
        file: StaticString = #file,
        line: UInt = #line,
        column: UInt = #column,
        functionName: String = #function
    ) {
        let codeLocation = CodeLocationIdentifier(file, line, column, functionName: functionName)
        _send(destination: destination, codeLocation: codeLocation)
    }

    /// Starts the Reactor - the Reactor starts listening to external events
    /// by calling the ``transform()`` function. If the Reactor
    /// uses Combine, subscribes the event stream and publishes the
    /// initial state.
    func start() {
        let hasSubscriptions = MapTables.subscriptions.value(forKey: self)?.isEmpty == false
        guard !hasSubscriptions else {
            return
        }

        self.transform()

        #if canImport(Combine)
        self.makeCombineEventStream()
        #endif
    }

    /// Asynchronously runs a handler associated with an event. If handler returns a mutation,
    /// the entire event waits until the mutation is reduced before continuing.
    ///
    /// - Parameters:
    ///   - event: Event responsible for starting the asynchronous task.
    ///   - eventHandler: Asynchronous task to start, eg. a network request or database fetch.
    ///   This function should not have any side effects on this Reactor's state. Returns ``Mutation``
    ///   or `nil`, depending on whether any further action is necessary.
    ///
    /// This function doesn't block.
    ///
    /// - important: Start async events only from ``reduce(state:event:)`` to ensure correct behaviour.
    /// - warning: This function is unavailable from asynchronous contexts. If you need to run multiple tasks
    /// *concurrently*, create a `TaskGroup` with ``_Concurrency/Task``s, use `async let` or consider using
    /// an external helper struct.
    /// - note: You can start multiple asynchronous blocks under a single `event`. Ordering of operations is
    /// undefined and not guaranteed.
    /// - note: If you need to return multiple mutations from an asynchronous event, create a helper struct
    /// and supply mutations using a ``Publisher`` and ``subscribe(to:map:)-(()->AsyncSequence<Value,Never>,_)``)
    @available(*, noasync) func run(
        _ event: Event,
        file: StaticString = #file,
        line: UInt = #line,
        column: UInt = #column,
        functionName: String = #function,
        @_implicitSelfCapture eventHandler: @escaping @autoclosure () -> @Sendable () async -> Mutation?
    ) {
        let codeLocation = CodeLocationIdentifier(file, line, column, functionName: functionName)
        let semaphore = MapTables.eventLocks[key: event.id, default: AsyncSemaphore(value: 0)]
        MapTables.runningEvents[key: self, default: EventTaskRegistry()].newTask(eventId: event.id)

        Task { @MainActor [weak self] in
            guard let self else { return }

            defer {
                let remainingTasks = MapTables.runningEvents[key: self, default: EventTaskRegistry()]
                    .stopTask(eventId: event.id)

                if remainingTasks < 1 {
                    semaphore.signal()
                }
            }

            let mutation = await Task.detached(operation: eventHandler()).value

            guard !Task.isCancelled else {
                let logContext = LogContext(self)
                logContext.log("cancelled", operation: "run", event: event, level: .debug, codeLocation: codeLocation)
                return
            }

            if let mutation {
                let mutationEvent = Event(kind: .mutation(mutation), codeLocation: codeLocation)
                await _sendAsync(event: mutationEvent)
            }
        }
    }

    @_spi(ReactorExperimental) @available(*, noasync) func fetch<T: Sendable, E: Error>(
        _ event: Event,
        updating data: ReferenceWritableKeyPath<State, DataFetchingState<T, E>>,
        file: StaticString = #file,
        line: UInt = #line,
        column: UInt = #column,
        functionName: String = #function,
        @_implicitSelfCapture eventHandler: @escaping @autoclosure () -> @Sendable () async throws(E) -> T
    ) {
        let codeLocation = CodeLocationIdentifier(file, line, column, functionName: functionName)
        _fetch(event, data, updating: true, protected: true, codeLocation: codeLocation, eventHandler: eventHandler())
    }

    /// Starts an asynchronous operation associated with an event and writes result
    /// into a ``DataFetchingState`` value in this reactor's state.
    ///
    /// On call, the referenced fetching state is set to `.loading`. Once the task
    /// completes, it is set to `.success(value)` on success or `.failure(error)`
    /// on failure. If the task is cancelled, the state is reset to `.idle`.
    ///
    /// ## Usage
    /// ```swift
    /// func reduce(state: inout State, event: Event) {
    ///     switch event.kind {
    ///     case .action(.reload):
    ///         fetch(event, \.profile) {
    ///             try await profileService.fetchProfile()
    ///         }
    ///
    ///     default:
    ///         break
    ///     }
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - event: Event responsible for starting the asynchronous task.
    ///   - data: Key path to the ``DataFetchingState`` that should be updated.
    ///   - eventHandler: Asynchronous fetch closure returning fetched value or throwing an error.
    ///
    /// This function doesn't block.
    ///
    /// - important: Start fetches only from ``reduce(state:event:)`` to ensure correct behaviour.
    /// - warning: This function is unavailable from asynchronous contexts.
    @available(*, noasync) func fetch<T: Sendable, E: Error>(
        _ event: Event,
        _ data: ReferenceWritableKeyPath<State, DataFetchingState<T, E>>,
        file: StaticString = #file,
        line: UInt = #line,
        column: UInt = #column,
        functionName: String = #function,
        @_implicitSelfCapture eventHandler: @escaping @autoclosure () -> @Sendable () async throws(E) -> T
    ) {
        let codeLocation = CodeLocationIdentifier(file, line, column, functionName: functionName)
        _fetch(event, data, updating: false, protected: true, codeLocation: codeLocation, eventHandler: eventHandler())
    }

    @_spi(ReactorExperimental) @available(*, noasync) func fetch<T: Sendable, E: Error>(
        _ event: Event,
        _ data: ReferenceWritableKeyPath<State, DataFetchingState<T, E>>,
        updating: Bool,
        protected: Bool = true,
        file: StaticString = #file,
        line: UInt = #line,
        column: UInt = #column,
        functionName: String = #function,
        @_implicitSelfCapture eventHandler: @escaping @autoclosure () -> @Sendable () async throws(E) -> T
    ) {
        let codeLocation = CodeLocationIdentifier(file, line, column, functionName: functionName)
        _fetch(event, data, updating: updating, protected: protected, codeLocation: codeLocation, eventHandler: eventHandler())
    }

    @available(*, noasync) private func _fetch<T: Sendable, E: Error>(
        _ event: Event,
        _ data: ReferenceWritableKeyPath<State, DataFetchingState<T, E>>,
        updating: Bool,
        protected: Bool, // ignore stale results
        codeLocation: CodeLocationIdentifier,
        @_implicitSelfCapture eventHandler: @escaping @autoclosure () -> @Sendable () async throws(E) -> T
    ) {
        let logContext = LogContext(self)
        let semaphore = MapTables.eventLocks[key: event.id, default: AsyncSemaphore(value: 0)]
        MapTables.runningEvents[key: self, default: EventTaskRegistry()].newTask(eventId: event.id)

        let registration = MapTables.fetchRegistry[key: self, default: FetchRegistry()]
            .makeRegistration(for: data, protected: protected)

        let previousTasks = MapTables.fetchRegistry[key: self, default: FetchRegistry()]
            .start(registration: registration, updating: updating) // returns running tasks that should be cancelled

        if updating {
            logContext.log("updating", operation: "fetch", event: event, level: .trace, codeLocation: codeLocation)
        } else {
            state[keyPath: data] = DataFetchingState<T, E>.loading
            logContext.log("loading", operation: "fetch", event: event, level: .trace, codeLocation: codeLocation)
        }

        let task = Task { @MainActor [weak self] in
            guard let self else { return }

            defer {
                MapTables.fetchRegistry[key: self, default: FetchRegistry()].remove(registration)
                if MapTables.fetchRegistry.value(forKey: self)?.isEmpty == true {
                    MapTables.fetchRegistry.setValue(nil, forKey: self)
                }

                let remainingTasks = MapTables.runningEvents[key: self, default: EventTaskRegistry()]
                    .stopTask(eventId: event.id)

                if remainingTasks < 1 {
                    semaphore.signal()
                }
            }

            guard MapTables.fetchRegistry[key: self, default: FetchRegistry()].canApplyResult(for: registration) else {
                logContext.log("superseded", operation: "fetch", event: event, level: .debug, codeLocation: codeLocation)
                return
            }

            let worker = Task.detached(operation: eventHandler())
            let result = await withTaskCancellationHandler {
                await worker.result
            } onCancel: {
                worker.cancel()
            }

            guard let previousTasks = MapTables.fetchRegistry[key: self, default: FetchRegistry()].acceptResult(for: registration) else {
                logContext.log("superseded", operation: "fetch", event: event, level: .debug, codeLocation: codeLocation)
                return
            }

            defer {
                // cancel stale tasks before applying result
                for task in previousTasks {
                    task.cancel()
                }
            }

            guard !Task.isCancelled else {
                state[keyPath: data] = DataFetchingState<T, E>.idle
                logContext.log("cancelled", operation: "fetch", event: event, level: .debug, codeLocation: codeLocation)
                return
            }

            switch result {
            case .success(let value):
                state[keyPath: data] = DataFetchingState<T, E>.success(value)
                logContext.log("success", operation: "fetch", event: event, level: .trace, metadata: ["value": value], codeLocation: codeLocation)

            case .failure(let anyError):
                if let error = anyError as? E {
                    state[keyPath: data] = DataFetchingState<T, E>.failure(error)
                    logContext.log("failure", operation: "fetch", event: event, level: .warning, metadata: ["error": error], codeLocation: codeLocation)
                } else {
                    // TODO: typed handling of thrown error - CancellationError here?
                    state[keyPath: data] = DataFetchingState<T, E>.idle
                    logContext.log("failure", operation: "fetch", event: event, level: .error, metadata: ["error": anyError], codeLocation: codeLocation)
                }
            }
        }

        MapTables.fetchRegistry[key: self, default: FetchRegistry()].insert(task, for: registration)
        if !MapTables.fetchRegistry[key: self, default: FetchRegistry()].canApplyResult(for: registration) {
            task.cancel()
        }

        // cancel stale tasks before starting work
        for task in previousTasks {
            task.cancel()
        }
    }

    /// Debounces calls to a function by ignoring repeated successive calls. If handler returns a mutation,
    /// the mutation will be executed once when debouncing is
    ///
    /// ## Usage
    /// ```swift
    /// debounce(duration: .seconds(1)) {
    ///     await sendDebouncedNetworkRequest()
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - duration: Time interval the debouncer will wait for any repeated calls.
    ///   - resultHandler: Function that will be called when there are no more
    ///   events to debounce and enough time has passed.
    ///   - file: Internal debouncer identifier macro, do not pass any value.
    ///   - line: Internal debouncer identifier macro, do not pass any value.
    ///   - column: Internal debouncer identifier macro, do not pass any value.
    ///
    /// This function doesn't block.
    ///
    /// - note: Each debouncer is identified by its location in source code. If you need to
    /// supply events to a debouncer from multiple locations, use an instance of a ``Debouncer``
    /// directly.
    func debounce(
        duration: DispatchTimeInterval,
        @_implicitSelfCapture resultHandler: @escaping DebouncerResultHandler,
        _ file: StaticString = #file,
        _ line: UInt = #line,
        _ column: UInt = #column,
        functionName: String = #function
    ) {
        let debouncerIdentifier = DebouncerIdentifier(file, line, column, functionName: functionName)
        let codeLocation = debouncerIdentifier as CodeLocationIdentifier

        typealias PendingOperation = (handler: DebouncerResultHandler, codeLocation: CodeLocationIdentifier)
        let localDebouncer = MapTables.debouncers[key: self, default: DebouncerRegistry()].getOrCreate(for: debouncerIdentifier) {
            Debouncer<PendingOperation>(delay: duration, outputHandler: { @MainActor [weak self] operation in
                guard let self else { return }
                let codeLocation = operation.codeLocation

                let mutation = await Task.detached { await operation.handler() }.value

                guard !Task.isCancelled else {
                    let logContext = LogContext(self)
                    logContext.log("cancelled", operation: "debounce", level: .debug, codeLocation: codeLocation)
                    return
                }

                if let mutation {
                    let mutationEvent = Event(kind: .mutation(mutation), codeLocation: codeLocation)
                    _send(event: mutationEvent)
                }
            })
        }

        Task {
            await localDebouncer.push((handler: resultHandler, codeLocation: codeLocation))
        }
    }

    /// Create a new subscription to external event publisher for current reactor.
    ///
    /// The subscription is stored and kept active until the reactor is deallocated
    /// or a `finish` event is received.
    ///
    ///
    ///
    /// ## Usage
    /// ```swift
    /// func transform() {
    ///     subscribe {
    ///         externalValuePublisher
    ///     } map: {
    ///         .changeValue($0)
    ///     }
    /// }
    /// ```
    /// - Parameters:
    ///   - publisher: ``Publisher`` type to subscribe to
    ///   - mapper: Map function mapping received values to this reactor's Mutations.
    ///
    /// - important: Call from the `transform` function. Remember to `start()`
    /// the reactor to properly initialize the subscriptions.
    func subscribe<Value: Sendable>(
        to publisher: @escaping () async -> any Reactor::Publisher<Value>,
        map mapper: @escaping (Value) async -> (Mutation),
        file: StaticString = #file,
        line: UInt = #line,
        column: UInt = #column,
        functionName: String = #function
    ) {
        let codeLocation = CodeLocationIdentifier(file, line, column, functionName: functionName)
        let logContext = LogContext(self)
        let subscription = Task { [weak self] in
            let newSubscriber = Subscriber<Value>()
            await newSubscriber.subscribe(to: publisher())

            for await value in newSubscriber {
                let mutation = await mapper(value)
                let event = Event(kind: .mutation(mutation), codeLocation: codeLocation)

                guard let self else { break }
                _send(event: event)
            }

            logContext.log(Task.isCancelled ? "cancelled" : "finished", operation: "subscription", level: .debug, codeLocation: codeLocation)
        }

        MapTables.subscriptions[key: self, default: SubscriptionRegistry()].insert(subscription)
    }

    /// Create a new subscription to external AsyncSequence for current reactor.
    ///
    /// The subscription can receive values until the reactor is deallocated
    /// or sequence finishes. For subscriptions to AsyncSequences with Failure
    /// type see ``subscribe(to:map:failure:)``.
    ///
    ///
    ///
    /// ## Usage
    /// ```swift
    /// func transform() {
    ///     subscribe {
    ///         externalAsyncSequence
    ///     } map: {
    ///         .changeValue($0)
    ///     } failure: {
    ///         .handleFailure($0)
    ///     }
    /// }
    /// ```
    /// - Parameters:
    ///   - sequence: `AsyncSequence` type to subscribe to
    ///   - mapper: Map function mapping received values to this reactor's Mutations.
    ///
    /// - important: Call from the `transform` function. Remember to `start()`
    /// the reactor to properly initialize the subscriptions.
    @available(iOS 18.0, macOS 15.0, *)
    func subscribe<Value: Sendable>(
        to sequence: @escaping () async -> any AsyncSequence<Value, Never>,
        map mapper: @escaping (Value) async -> (Mutation),
        file: StaticString = #file,
        line: UInt = #line,
        column: UInt = #column,
        functionName: String = #function
    ) {
        let codeLocation = CodeLocationIdentifier(file, line, column, functionName: functionName)
        _subscribe(to: sequence, map: mapper, failure: { (Never) async -> Mutation in }, codeLocation: codeLocation)
    }

    /// Create a new subscription to external AsyncSequence for current reactor.
    ///
    /// The subscription can receive values until the reactor is deallocated, sequence
    /// finishes or fails with `Failure` error.
    ///
    ///
    ///
    /// ## Usage
    /// ```swift
    /// func transform() {
    ///     subscribe {
    ///         externalAsyncSequence
    ///     } map: {
    ///         .changeValue($0)
    ///     } failure: {
    ///         .handleFailure($0)
    ///     }
    /// }
    /// ```
    /// - Parameters:
    ///   - sequence: `AsyncSequence` type to subscribe to
    ///   - mapper: Map function mapping received values to this reactor's Mutations.
    ///   - errMapper: Map function mapping received failures to this reactor's Mutations.
    ///
    /// - important: Call from the `transform` function. Remember to `start()`
    /// the reactor to properly initialize the subscriptions.
    @available(iOS 18.0, macOS 15.0, *)
    func subscribe<Value: Sendable, Failure: Error>(
        to sequence: @escaping () async -> any AsyncSequence<Value, Failure>,
        map mapper: @escaping (Value) async -> (Mutation),
        failure errMapper: @escaping (Failure) async -> (Mutation),
        file: StaticString = #file,
        line: UInt = #line,
        column: UInt = #column,
        functionName: String = #function
    ) {
        let codeLocation = CodeLocationIdentifier(file, line, column, functionName: functionName)
        _subscribe(to: sequence, map: mapper, failure: errMapper, codeLocation: codeLocation)
    }

    @available(iOS 18.0, macOS 15.0, *)
    private func _subscribe<Value: Sendable, Failure: Error>(
        to sequence: @escaping () async -> any AsyncSequence<Value, Failure>,
        map mapper: @escaping (Value) async -> Mutation,
        failure errMapper: @escaping (Failure) async -> Mutation,
        codeLocation: CodeLocationIdentifier
    ) {
        let logContext = LogContext(self)
        let subscription = Task { [weak self] in
            let resolvedSequence = await sequence()

            do throws(Failure) {
                for try await value in resolvedSequence {
                    let mutation = await mapper(value)

                    guard !Task.isCancelled else {
                        break
                    }

                    guard let self else { break }

                    let event = Event(kind: .mutation(mutation), codeLocation: codeLocation)
                    _send(event: event)
                }

                logContext.log(Task.isCancelled ? "cancelled" : "finished", operation: "subscription", level: .debug, codeLocation: codeLocation)
            } catch {
                let mutation = await errMapper(error)

                guard !Task.isCancelled else {
                    logContext.log("cancelled", operation: "subscription", level: .debug, codeLocation: codeLocation)
                    return
                }

                guard let self else { return }

                let event = Event(kind: .mutation(mutation), codeLocation: codeLocation)
                _send(event: event)

                logContext.log("failure", operation: "subscription", level: .error, metadata: ["error": error], codeLocation: codeLocation)
            }
        }

        MapTables.subscriptions[key: self, default: SubscriptionRegistry()].insert(subscription)
    }

}

// MARK: - Internal event sending

extension Reactor {

    internal func _send(action: Action, codeLocation: CodeLocationIdentifier) {
        let event = Event(kind: .action(action), codeLocation: codeLocation)
        _send(event: event)
    }

    internal func _send(action: Action, codeLocation: CodeLocationIdentifier) async {
        let event = Event(kind: .action(action), codeLocation: codeLocation)
        await _sendAsync(event: event)
    }

    internal func _send(destination: Destination?, codeLocation: CodeLocationIdentifier) {
        let event = Event(kind: .destination(destination), codeLocation: codeLocation)
        _send(event: event)
        self.destination = destination
    }

}

// MARK: - Private

private extension Reactor {

    private func _send(event: Event) {
        _reduce(state: &state, event: event)
    }

    private func _sendAsync(event: Event) async {
        let eventId = event.id
        let semaphore = MapTables.eventLocks[key: event.id, default: AsyncSemaphore(value: 0)]

        _reduce(state: &state, event: event)

        if MapTables.runningEvents[key: self, default: EventTaskRegistry()].tasksActive(forEvent: eventId) {
            try? await semaphore.waitUnlessCancelled()
        }
    }

    private func _reduce(state: inout State, event: Event) {
        let logContext = LogContext(self)
        logContext.log(event)

        if let self = self as? any ObservableObject,
           let objectWillChange = self.objectWillChange as? ObservableObjectPublisher {
            objectWillChange.send()
        }

        reduce(state: &state, event: event)

        #if canImport(Combine)
        _stateStream.send(state)
        #endif
    }

}

// MARK: - Combine

#if canImport(Combine)
import Combine

public extension Reactor {

    private var _stateStream: Combine.PassthroughSubject<State, Never> {
        MapTables.stateStreams.forceCastedValue(forKey: self, default: PassthroughSubject<State, Never>())
    }

    var stateStream: Combine.AnyPublisher<State, Never> {
        _stateStream.eraseToAnyPublisher()
    }

    var eventStream: Combine.PassthroughSubject<Event.Kind, Never> {
        MapTables.eventStreams.forceCastedValue(forKey: self, default: PassthroughSubject<Event.Kind, Never>())
    }

    private func makeCombineEventStream() {
        let eventStream = self.eventStream
        let transformedEventStream = transform(event: eventStream.eraseToAnyPublisher())

        let eventSubscriber = Subscriber<Event.Kind>()
        transformedEventStream.subscribe(eventSubscriber)

        let subscription = Task { [weak self] in
            for await eventKind in eventSubscriber {
                let event = Event(kind: eventKind, codeLocation: CodeLocationIdentifier())

                guard let self else { return }
                _send(event: event)
            }
        }

        MapTables.subscriptions[key: self, default: SubscriptionRegistry()].insert(subscription)

        _stateStream.send(initialState)
    }

}
#endif

// MARK: - Hashable & Identifiable

public extension Reactor {

    nonisolated var id: ObjectIdentifier {
        ObjectIdentifier(self)
    }

    nonisolated func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs === rhs
    }

}
