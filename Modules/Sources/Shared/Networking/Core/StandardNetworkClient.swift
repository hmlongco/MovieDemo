//
//  StandardNetworkClient.swift
//  Modules
//
//  Created by Michael Long on 4/23/26.
//

import Foundation

public final class StandardNetworkClient: NetworkClient {
    private let session: URLSession
    private let requestBuilder: RequestBuilder
    private let interceptors: [RequestInterceptor]
    private let verbosity: NetworkClientVerbosity

    public init(
        configuration: NetworkConfiguration = .default,
        session: URLSession = .shared,
        interceptors: [RequestInterceptor] = []
    ) {
        self.session = session
        self.requestBuilder = RequestBuilder(configuration: configuration)
        self.interceptors = interceptors
        self.verbosity = configuration.verbosity
    }

    // MARK: - Request

    public func request(_ endpoint: any Endpoint) async throws -> (Data?, HTTPURLResponse?) {
        var request = try requestBuilder.build(from: endpoint)

        for interceptor in interceptors {
            request = try await interceptor.adapt(request)
        }

        let path = request.url?.absoluteString ?? "unknown"
        print("REQ: \(path)")

        do {
            let (data, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw NetworkError.invalidResponse
            }

            let status = httpResponse.statusCode
            print("\(status): \(path)")

            return (data, httpResponse)
        } catch {
            print("ERR: \(path) - \(error.localizedDescription)")
            throw error
        }
    }

    public func request<T: NetworkResult>(_ endpoint: any Endpoint) async throws -> T {
        let (data, _) = try await request(endpoint)

        guard let data else {
            throw NetworkError.invalidResponse
        }

        do {
            let decodedResponse = try endpoint.decoder.decode(T.self, from: data)
            if verbosity == .verbose, let text = String(data: data, encoding: .utf8) {
                print("DAT: \(text)")
            }
            return decodedResponse
        } catch {
            print("ERR: \(error)")
            throw NetworkError.decodingError(error)
        }
    }
}
