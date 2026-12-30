#if DEBUG
import Foundation
import os

public final class StandardMockNetworkClient: MockNetworkClient {

    /// Thrown when a mock exists but can't satisfy the requested type. Passing through instead
    /// would hide the bad mock behind a live request.
    public struct TypeMismatch: LocalizedError {
        public let endpoint: String
        public let expected: String
        public let found: String

        public var errorDescription: String? {
            "Mock for \(endpoint) is \(found), but \(expected) was requested."
        }
    }

    private enum Mock: Sendable {
        case data(Data)
        case value(any Sendable)
        case error(any Error)
    }

    private let client: any NetworkClient
    private let registry = OSAllocatedUnfairLock<[String: Mock]>(initialState: [:])

    /// - Parameter client: Handles any request that has no registered mock.
    public init(client: any NetworkClient) {
        self.client = client
    }

    // MARK: - Request

    public func request(_ endpoint: any Endpoint) async throws -> (Data?, HTTPURLResponse?) {
        switch registeredMock(for: endpoint) {
        case .data(let data):
            return (data, nil)
        case .value(let value):
            throw mismatch(endpoint, expected: Data.self, found: value)
        case .error(let error):
            throw error
        case nil:
            return try await client.request(endpoint)
        }
    }

    public func request<T: NetworkResult>(_ endpoint: any Endpoint) async throws -> T {
        switch registeredMock(for: endpoint) {
        case .data(let data):
            do {
                return try endpoint.decoder.decode(T.self, from: data)
            } catch {
                throw NetworkError.decodingError(error)
            }
        case .value(let value):
            guard let typed = value as? T else {
                throw mismatch(endpoint, expected: T.self, found: value)
            }
            return typed
        case .error(let error):
            throw error
        case nil:
            return try await client.request(endpoint)
        }
    }

    // MARK: - Registration

    public func mock(_ endpoint: any Endpoint, data: Data) {
        register(.data(data), for: endpoint)
    }

    public func mock<T: NetworkResult>(_ endpoint: any Endpoint, value: T) {
        register(.value(value), for: endpoint)
    }

    public func mock<E: Error>(_ endpoint: any Endpoint, error: E) {
        register(.error(error), for: endpoint)
    }

    public func reset(_ endpoint: any Endpoint) {
        register(nil, for: endpoint)
    }

    public func resetAll() {
        registry.withLock { $0.removeAll() }
    }

    // MARK: - Helpers

    private func registeredMock(for endpoint: any Endpoint) -> Mock? {
        let key: String = endpoint.id
        return registry.withLock { $0[key] }
    }

    private func register(_ mock: Mock?, for endpoint: any Endpoint) {
        let key: String = endpoint.id
        registry.withLock { $0[key] = mock }
    }

    private func mismatch(_ endpoint: any Endpoint, expected: Any.Type, found: any Sendable) -> TypeMismatch {
        let key: String = endpoint.id
        let error = TypeMismatch(endpoint: key, expected: "\(expected)", found: "\(type(of: found))")
        // View models often swallow errors, so make sure this one is visible.
        print("ERR: \(error.localizedDescription)")
        return error
    }
}
#endif
