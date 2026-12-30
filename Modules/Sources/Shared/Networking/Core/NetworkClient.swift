import Foundation

public typealias NetworkResult = Decodable & Sendable

public protocol NetworkClient: Sendable {
    func request(_ endpoint: any Endpoint) async throws -> (Data?, HTTPURLResponse?)
    func request<T: NetworkResult>(_ endpoint: any Endpoint) async throws -> T
}

extension NetworkClient {
    func request(_ endpoint: any Endpoint) async throws -> Data {
        guard let data = try await request(endpoint).0 else {
            throw NetworkError.invalidResponse
        }
        return data
    }
}
