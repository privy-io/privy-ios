internal import FactoryKit
@preconcurrency import Combine

// A class that manages WebView loaded state
// WebView is considered loaded after navigation completes successfully
internal final class WebViewLoadedStateHandler: Sendable {
    private let logger: Logger = resolve(\PrivyContainer.logger)

    private enum State: Sendable {
        case loading
        case loaded
        case failed
    }

    private let stateSubject = CurrentValueSubject<State, Never>(.loading)

    internal func setLoading() {
        logger.verbose("Setting webview load state to loading")
        stateSubject.send(.loading)
    }

    internal func setLoaded() {
        logger.verbose("Setting webview load state to loaded")
        stateSubject.send(.loaded)
    }

    internal func setFailed() {
        logger.verbose("Setting webview load state to failed")
        stateSubject.send(.failed)
    }

    internal func awaitLoaded() async throws {
        logger.verbose("Awaiting trusted webview load")

        for await state in stateSubject.values {
            switch state {
            case .loaded:
                logger.verbose("Webview had loaded, continuing.")
                return
            case .failed:
                throw PrivyError(.initializationFailed)
            case .loading:
                continue
            }
        }
    }
}
