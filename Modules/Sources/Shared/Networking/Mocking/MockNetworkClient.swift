#if DEBUG
import Foundation
import FactoryKit

/// A `NetworkClient` that answers from registered mocks and passes everything else through.
public protocol MockNetworkClient: NetworkClient {
    func mock(_ endpoint: any Endpoint, data: Data)
    func mock<T: NetworkResult>(_ endpoint: any Endpoint, value: T)
    func mock<E: Error>(_ endpoint: any Endpoint, error: E)

    func reset(_ endpoint: any Endpoint)
    func resetAll()
}

extension NetworkClient {
    public var mock: MockNetworkClient? {
        #if DEBUG
        Container.shared.mockMovieClient()
        #else
        nil
        #endif
    }
}

public extension MockNetworkClient {
    func mock(_ endpoint: any Endpoint, json: String) {
        mock(endpoint, data: Data(json.utf8))
    }
}
#endif
