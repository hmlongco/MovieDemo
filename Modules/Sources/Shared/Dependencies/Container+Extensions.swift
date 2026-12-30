import FactoryKit
import SwiftData
import SwiftUI

extension Container {

    @MainActor
    public var authenticationService: Factory<AuthenticationServices> {
        self { AuthenticationService() }
            .singleton
    }

    public var movieApiKey: Factory<String?> {
        promised()
    }

    /// The app's shared SwiftData `ModelContainer`. Must be registered by the composition root
    /// (e.g. `MoviesApp`/`App`'s `AppDependencies.autoRegister()`) before any `@Model`-backed
    /// repository resolves it. `.singleton` so every resolution shares one container/store rather
    /// than each caller creating its own.
    public var modelContainer: Factory<ModelContainer?> {
        promised().singleton
    }

    public var modelContext: Factory<ModelContext> {
        self { ModelContext(self.modelContainer()!) }.singleton
    }

    /// The client services should use: the mock layer in DEBUG builds, the network layer otherwise.
    /// Unscoped because it only forwards to a singleton. Not `.onDebug`, because Factory contexts
    /// take precedence over `register`, which would stop tests from overriding this.
    public var movieClient: Factory<NetworkClient> {
        self {
            #if DEBUG
            return self.mockMovieClient()
            #else
            return self.movieNetworkClient()
            #endif
        }
    }

    /// The network layer, with no knowledge of mocks.
    public var movieNetworkClient: Factory<NetworkClient> {
        self {
            StandardNetworkClient(
                configuration: NetworkConfiguration(baseURL: TMDBConfiguration.baseURL),
                interceptors: [
                    TMDBRequestInterceptor(apiKey: self.movieApiKey())
                ]
            )
        }
        .singleton
    }

    @MainActor
    public var movieService: Factory<MovieServices> {
        self { MovieService(client: self.movieClient()) }
            .singleton
    }

    @MainActor
    public var movieRepository: Factory<MovieServices> {
        self { MovieRepository() }
            .singleton
    }

    @MainActor
    public var movieRatingRepository: Factory<MovieRatingRepository> {
        self { MovieRatingRepository() }
            .cached
    }
}

#if DEBUG
extension Container {
    /// The mock layer that `movieClient` resolves to in DEBUG builds. Register mocks here.
    public var mockMovieClient: Factory<MockNetworkClient> {
        self { StandardMockNetworkClient(client: self.movieNetworkClient()) }
            .singleton
    }

    @discardableResult
    public func setupMovieMocks() -> some View {
        let client = mockMovieClient()
        client.mock(TMDBEndpoint.getPopularMovies(page: 1), value: MovieResponse.mock1)
        client.mock(TMDBEndpoint.getTopRated(page: 1), value: MovieResponse.mock1)
        client.mock(TMDBEndpoint.getNowPlaying(page: 1), value: MovieResponse.mock1)
        client.mock(TMDBEndpoint.getMovieDetails(id: 1), value: MovieDetail.mock1)
        client.mock(TMDBEndpoint.getMovieCredits(id: 1), value: CreditsResponse.mock1)
        client.mock(TMDBEndpoint.getGenres, value: GenreResponse.mock1)
        client.mock(TMDBEndpoint.discover(page: 1, genreId: nil), value: MovieResponse.mock1)
        client.mock(TMDBEndpoint.search(query: "", page: 1), value: MovieResponse.mock1)
        client.mock(TMDBEndpoint.getPersonDetails(id: 1), value: PersonDetail.mock1)
        client.mock(TMDBEndpoint.getPersonCombinedCredits(id: 1), value: PersonCombinedCredits.mock1)
        return EmptyView()
    }

    @discardableResult
    public func setupMovieErrors(_ error: NetworkError = .serverError(statusCode: 503, data: nil)) -> some View {
        let client = mockMovieClient()
        client.mock(TMDBEndpoint.getPopularMovies(page: 1), error: error)
        client.mock(TMDBEndpoint.getTopRated(page: 1), error: error)
        client.mock(TMDBEndpoint.getNowPlaying(page: 1), error: error)
        client.mock(TMDBEndpoint.getMovieDetails(id: 1), error: error)
        client.mock(TMDBEndpoint.getMovieCredits(id: 1), error: error)
        client.mock(TMDBEndpoint.getGenres, error: error)
        client.mock(TMDBEndpoint.discover(page: 1, genreId: nil), error: error)
        client.mock(TMDBEndpoint.search(query: "", page: 1), error: error)
        client.mock(TMDBEndpoint.getPersonDetails(id: 1), error: error)
        client.mock(TMDBEndpoint.getPersonCombinedCredits(id: 1), error: error)
        return EmptyView()
    }

    /// Registers an in-memory `ModelContainer` so previews using `movieRatingRepository`
    /// (or anything else resolving `\.modelContainer`) don't crash on the unregistered promise.
    @discardableResult
    public func setupRatingMocks() -> some View {
        modelContainer.register {
            try? ModelContainer(for: MovieRating.self, configurations: .init(isStoredInMemoryOnly: true))
        }
        return EmptyView()
    }
}
#endif
