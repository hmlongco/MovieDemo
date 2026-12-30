
import FactoryKit
import FactoryTesting
import Foundation
import Shared
import Testing

/// Stands in for the network layer so passthrough can be verified offline.
private struct StubNetworkClient: NetworkClient {
    private let data = Data(#"{"genres":[{"id":1,"name":"Live"}]}"#.utf8)

    func request(_ endpoint: any Endpoint) async throws -> (Data?, HTTPURLResponse?) {
        (data, nil)
    }

    func request<T: NetworkResult>(_ endpoint: any Endpoint) async throws -> T {
        try endpoint.decoder.decode(T.self, from: data)
    }
}

struct MockNetworkClientTests {

    private let client = StandardMockNetworkClient(client: StubNetworkClient())
    private let endpoint = TMDBEndpoint.getGenres

    private func firstGenre() async throws -> String? {
        let response: GenreResponse = try await client.request(endpoint)
        return response.genres.first?.name
    }

    @Test func unmockedRequestPassesThrough() async throws {
        #expect(try await firstGenre() == "Live")
    }

    @Test func unmockedRawRequestPassesThrough() async throws {
        let (data, _) = try await client.request(endpoint)
        #expect(data != nil)
    }

    @Test func mockedValueIsReturned() async throws {
        client.mock(endpoint, value: GenreResponse.mock1)
        #expect(try await firstGenre() == "Action")
    }

    @Test func mockedJSONIsDecoded() async throws {
        client.mock(endpoint, json: #"{"genres":[{"id":2,"name":"Mocked"}]}"#)
        #expect(try await firstGenre() == "Mocked")
    }

    @Test func malformedMockDataThrowsDecodingError() async {
        client.mock(endpoint, json: "{}")
        await #expect(throws: NetworkError.self) {
            try await firstGenre()
        }
    }

    @Test func mockedErrorIsThrown() async {
        client.mock(endpoint, error: NetworkError.invalidResponse)
        await #expect(throws: NetworkError.self) {
            try await firstGenre()
        }
    }

    @Test func mismatchedMockThrowsInsteadOfPassingThrough() async {
        client.mock(endpoint, value: MovieResponse.mock1)
        await #expect(throws: StandardMockNetworkClient.TypeMismatch.self) {
            try await firstGenre()
        }
    }

    @Test func resetRestoresPassthrough() async throws {
        client.mock(endpoint, value: GenreResponse.mock1)
        client.reset(endpoint)
        #expect(try await firstGenre() == "Live")
    }

    @Test func resetAllRestoresPassthrough() async throws {
        client.mock(endpoint, value: GenreResponse.mock1)
        client.resetAll()
        #expect(try await firstGenre() == "Live")
    }
}

@MainActor
@Suite(.container)
struct MovieClientInjectionTests {

    @Test func serviceUsesMockThenFallsBackToNetworkLayer() async throws {
        Container.shared.movieNetworkClient.register { StubNetworkClient() }
        let service = Container.shared.movieService()

        Container.shared.mockMovieClient().mock(TMDBEndpoint.getGenres, value: GenreResponse.mock1)
        #expect(try await service.getGenres().genres.first?.name == "Action")

        Container.shared.mockMovieClient().reset(TMDBEndpoint.getGenres)
        #expect(try await service.getGenres().genres.first?.name == "Live")
    }

    @Test func movieClientCanStillBeOverridden() {
        Container.shared.movieClient.register { StubNetworkClient() }
        #expect(Container.shared.movieClient() is StubNetworkClient)
    }
}
