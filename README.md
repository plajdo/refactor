# Reactor

Reactor manages state and side effects for a view. Send events from the view and handle them in `reduce(state:event:)`.

- `Action`: events from user interactions.
- `Mutation`: results of asynchronous work or external events.
- `Destination`: requests to open or dismiss a screen. Navigation is handled by the application.
- `State`: values displayed by the view.

## Requirements

Swift 6.3+, iOS 13+ or macOS 11+. The Observation-based examples below require iOS 17+ or macOS 14+.

## Installation

Add the package dependency:

```swift
dependencies: [
    .package(url: "https://github.com/plajdo/refactor.git", from: "3.0.0")
]
```

Add the `Reactor` product to your target's dependencies:

```swift
.product(name: "Reactor", package: "refactor")
```

## View model

Implement `Reactor`, create the initial state, and handle events in `reduce`. Event payloads must be `Sendable`.

This example uses application types `Item`, `ItemError`, and `ItemService`:

```swift
import Observation
import Reactor

@Observable final class ItemsViewModel: Reactor {
    typealias Event = Reactor::Event<Action, Mutation, Destination>

    @EventSource enum Action { case load }
    @EventSource enum Mutation {}
    @EventSource enum Destination { case detail(Item.ID) }

    @MainActor @Observable final class State {
        var itemsFetchingState: DataFetchingState<[Item], ItemError> = .idle
        var items: [Item] { itemsFetchingState.successValue ?? [] }
    }

    @ObservationIgnored private let itemService = ItemService()
    var destination: Destination?

    func makeInitialState() -> State { State() }

    func reduce(state: inout State, event: Event) {
        switch event.kind {
        case .action(.load):
            fetch(event, \.itemsFetchingState) {
                try await itemService.fetchItems()
            }
        case .mutation, .destination:
            break
        }
    }
}
```

## SwiftUI

Store the model with `@ViewModel` and read its state directly. Call `start()` to activate subscriptions declared in `transform()`.

```swift
import Reactor
import SwiftUI

struct ItemsView: View {
    @ViewModel private var viewModel = ItemsViewModel()

    var body: some View {
        List(viewModel.items) { item in
            Button(item.name) {
                viewModel.send(destination: .detail(item.id))
            }
        }
        .overlay {
            if viewModel.itemsFetchingState.isLoading { ProgressView() }
        }
        .task {
            viewModel.start()
            await viewModel.send(action: .load)
        }
    }
}
```

Use `await send(action:)` to wait for the event's tracked side effects. Use `bind(_:action:)` for two-way controls that send an action when their value changes.

## Asynchronous work

Start asynchronous work from `reduce`:

- `fetch(event, \.property) { ... }` updates a `DataFetchingState`: loading, success, failure, or idle after cancellation.
- `run(event) { ... }` returns a `Mutation?`. Handle the returned mutation in `reduce`.

Copy any needed state values before starting the closure. Change state in `reduce`; do not mutate it from the view or asynchronous handler.

Register external event subscriptions with `subscribe(to:map:)` inside `transform()`. Map received values to mutations. Use `PassthroughPublisher` for active subscribers or `@Broadcast(replayLastValue: true)` to replay the latest value to new subscribers.

See the [Reactor API comments](Sources/Reactor/Core/Reactor.swift) for operation and subscription examples.

## Type erasure and previews

Use `AnyReactor<Action, Destination, State>` when a view accepts different model implementations with the same actions, destinations, and state type:

```swift
let viewModel = ItemsViewModel().eraseToAnyReactor()
```

Use `Stub` to supply preview state without starting production work:

```swift
let preview = Stub<ItemsViewModel>(supplier: {
    let state = ItemsViewModel.State()
    state.itemsFetchingState = .success([.placeholder])
    return state
}).eraseToAnyReactor()
```

Create fresh state for each preview. An optional stub reducer can handle simple preview interactions.

Known navigation limitations: generic or nested `AnyReactor` destination sends can be reduced more than once. Generic sends may not update the base model's value state. Router can call reducers outside Reactor's logging path.

## Event logging

Use `@EventSource` on event enums to synthesize required variables for logging. Events without `EventSource` conformance fall back to type name and empty metadata.

Messages identify the event or operation:

```text
action.load
action.load.fetch:57 success
subscription:81 finished
```

Operation lines identify where the operation was registered. Debounce and subscriptions have no source event. Cancellation produces a single diagnostic; separately processed events keep their own logs.

The default logger prints the reactor name and message. To use your own logger, implement `ReactorLogger` and return it from `makeLogger()`:

```swift
struct AppReactorLogger: ReactorLogger {
    func logReactorEvent(
        _ message: Any,
        reactorName: String,
        level: LogLevel,
        metadata: EventSource.Metadata,
        codeLocation: CodeLocationIdentifier
    ) {
        print("\(reactorName): \(message)")
    }
}

extension ItemsViewModel {
    static func makeLogger() -> (any ReactorLogger)? { AppReactorLogger() }
}
```

The logger is cached per concrete reactor type. Return `nil` to disable logging. Logging works in debug and release builds.

Metadata keeps original values as `[String: any Sendable]`. Named parameters use their labels; unnamed parameters use keys such as `"0"`. `codeLocation` provides the file, line, column, and function name. Formatting and redaction belong to the logger.

## Legacy support

Use the `LegacyReactor` product for the older Combine-based implementation.

## License

Reactor is available under the MIT License. See [LICENSE.md](LICENSE.md).
