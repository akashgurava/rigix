import Foundation
import RigixCore
import Testing

@MainActor
@Suite(.tags(.viewModel))
struct HealthViewModelTests {
    @Test(arguments: [
        (Int64(0), "1970-01-01T00:00:00Z"),
        (Int64(1_700_000_000_000), "2023-11-14T22:13:20Z"),
        (Int64(1_700_000_000_999), "2023-11-14T22:13:20Z"),
        (Int64(-1000), "1969-12-31T23:59:59Z"),
        (Int64(-1), "1969-12-31T23:59:59Z"),
        (Int64(253_402_300_799_000), "9999-12-31T23:59:59Z"),
    ])
    func formatsTimestampsAsISO8601UTC(_ epochMillis: Int64, expected: String) {
        #expect(HealthViewModel.formatTimestamp(epochMillis) == expected)
    }

    @Test func supportsDirectFetchClosureInit() async {
        let viewModel = HealthViewModel {
            Components.Schemas.HealthResponse(status: .ok, timestamp: 1_700_000_000_000)
        }
        await viewModel.load()
        guard case let .loaded(status, timestamp) = viewModel.state else {
            Issue.record("Expected .loaded from closure init", severity: .error)
            return
        }
        #expect(status == .ok)
        #expect(timestamp == "2023-11-14T22:13:20Z")
    }

    @Test func loadTransitionsToLoadedAndReloadUpdatesTimestamp() async {
        let client = MockHealthClient([
            .success(Components.Schemas.HealthResponse(status: .ok, timestamp: 1_700_000_000_000)),
            .success(Components.Schemas.HealthResponse(status: .ok, timestamp: 1_700_000_001_000)),
        ])
        let viewModel = HealthViewModel(client: client)

        guard case .loading = viewModel.state else {
            Issue.record("Expected initial .loading state", severity: .error)
            return
        }

        await viewModel.load()
        guard case let .loaded(firstStatus, firstTimestamp) = viewModel.state else {
            Issue.record("Expected .loaded after first load", severity: .error)
            return
        }
        #expect(firstStatus == .ok)
        #expect(firstTimestamp == "2023-11-14T22:13:20Z")

        await viewModel.load()
        guard case let .loaded(secondStatus, secondTimestamp) = viewModel.state else {
            Issue.record("Expected .loaded after reload", severity: .error)
            return
        }
        #expect(secondStatus == .ok)
        #expect(secondTimestamp == "2023-11-14T22:13:21Z")
        #expect(await client.callCount == 2)
    }

    @Test func loadTransitionsToErrorAndRetryRecovers() async {
        let client = GatedHealthClient()
        let viewModel = HealthViewModel(client: client)

        let failingLoad = Task { await viewModel.load() }
        await client.waitForCalls(1)
        await client.resume(call: 0, with: .failure(.unexpectedStatus(statusCode: 503)))
        await failingLoad.value
        guard case let .error(error) = viewModel.state else {
            Issue.record("Expected .error after failure", severity: .error)
            return
        }
        guard case .unexpectedStatus(503) = error else {
            Issue.record("Expected .unexpectedStatus(503), got \(error)", severity: .error)
            return
        }

        let retryLoad = Task { await viewModel.load() }
        await client.waitForCalls(2)
        guard case .loading = viewModel.state else {
            Issue.record("Expected intermediate .loading state during retry", severity: .error)
            await client.resume(call: 1, with: .success(.init(status: .ok, timestamp: 1_700_000_000_000)))
            await retryLoad.value
            return
        }
        await client.resume(call: 1, with: .success(.init(status: .ok, timestamp: 1_700_000_000_000)))
        await retryLoad.value
        guard case let .loaded(status, formattedTimestamp) = viewModel.state else {
            Issue.record("Expected .loaded after retry", severity: .error)
            return
        }
        #expect(status == .ok)
        #expect(formattedTimestamp == "2023-11-14T22:13:20Z")
    }

    @Test func loadMapsAllHealthClientErrorVariantsToErrorState() async {
        let body = Components.Schemas.ErrorBody(
            code: .SYSTEM_TIME_ERROR,
            message: .init(short: "Clock error"),
            request_id: "req-500"
        )
        let client = MockHealthClient([
            .failure(.serverError(statusCode: 500, body: body)),
            .failure(.transport(URLError(.timedOut))),
            .failure(.decoding(StubTransportError.connectionLost)),
        ])
        let viewModel = HealthViewModel(client: client)

        await viewModel.load()
        guard case let .error(first) = viewModel.state,
              case let .serverError(statusCode, decodedBody) = first
        else {
            Issue.record("Expected .error(.serverError), got \(viewModel.state)", severity: .error)
            return
        }
        #expect(statusCode == 500)
        #expect(decodedBody.code == .SYSTEM_TIME_ERROR)
        #expect(decodedBody.message.short == "Clock error")
        #expect(decodedBody.request_id == "req-500")

        await viewModel.load()
        guard case let .error(second) = viewModel.state,
              case let .transport(underlying) = second
        else {
            Issue.record("Expected .error(.transport), got \(viewModel.state)", severity: .error)
            return
        }
        #expect((underlying as? URLError)?.code == .timedOut)

        await viewModel.load()
        guard case let .error(third) = viewModel.state,
              case let .decoding(decodingError) = third
        else {
            Issue.record("Expected .error(.decoding), got \(viewModel.state)", severity: .error)
            return
        }
        #expect((decodingError as? StubTransportError) == .connectionLost)
    }

    private func runStaleLoadScenario(
        firstResult: Result<Components.Schemas.HealthResponse, HealthClientError>,
        secondResult: Result<Components.Schemas.HealthResponse, HealthClientError>
    ) async -> HealthViewState {
        let client = GatedHealthClient()
        let viewModel = HealthViewModel(client: client)

        let first = Task { await viewModel.load() }
        await client.waitForCalls(1)
        let second = Task { await viewModel.load() }
        await client.waitForCalls(2)

        await client.resume(call: 1, with: secondResult)
        await second.value
        await client.resume(call: 0, with: firstResult)
        await first.value
        return viewModel.state
    }

    @Test func ignoresStaleSuccessWhenNewerLoadSucceeds() async {
        let state = await runStaleLoadScenario(
            firstResult: .success(.init(status: .ok, timestamp: 1_700_000_001_000)),
            secondResult: .success(.init(status: .ok, timestamp: 1_700_000_002_000))
        )
        guard case let .loaded(_, timestamp) = state else {
            Issue.record("Expected .loaded from newer request", severity: .error)
            return
        }
        #expect(timestamp == "2023-11-14T22:13:22Z")
    }

    @Test func ignoresStaleFailureWhenNewerLoadSucceeds() async {
        let state = await runStaleLoadScenario(
            firstResult: .failure(.unexpectedStatus(statusCode: 500)),
            secondResult: .success(.init(status: .ok, timestamp: 1_700_000_002_000))
        )
        guard case let .loaded(_, timestamp) = state else {
            Issue.record("Expected stale failure to be ignored", severity: .error)
            return
        }
        #expect(timestamp == "2023-11-14T22:13:22Z")
    }

    @Test func ignoresStaleSuccessWhenNewerLoadFails() async {
        let state = await runStaleLoadScenario(
            firstResult: .success(.init(status: .ok, timestamp: 1_700_000_001_000)),
            secondResult: .failure(.unexpectedStatus(statusCode: 502))
        )
        guard case let .error(error) = state, case .unexpectedStatus(502) = error else {
            Issue.record("Expected newer .unexpectedStatus(502) to persist", severity: .error)
            return
        }
    }

    @Test func cancelledLoadRemainsLoadingOnSuccessAndFailure() async {
        let successClient = GatedHealthClient()
        let successVM = HealthViewModel(client: successClient)
        let successTask = Task { await successVM.load() }
        await successClient.waitForCalls(1)
        successTask.cancel()
        await successClient.resume(call: 0, with: .success(.init(status: .ok, timestamp: 1_700_000_000_000)))
        await successTask.value
        guard case .loading = successVM.state else {
            Issue.record("Expected cancelled success load to remain .loading", severity: .error)
            return
        }

        let failureClient = GatedHealthClient()
        let failureVM = HealthViewModel(client: failureClient)
        let failureTask = Task { await failureVM.load() }
        await failureClient.waitForCalls(1)
        failureTask.cancel()
        await failureClient.resume(call: 0, with: .failure(.unexpectedStatus(statusCode: 500)))
        await failureTask.value
        guard case .loading = failureVM.state else {
            Issue.record("Expected cancelled failure load to remain .loading", severity: .error)
            return
        }
    }

    @Test func preCancelledTaskRemainsLoading() async {
        let client = MockHealthClient([
            .success(Components.Schemas.HealthResponse(status: .ok, timestamp: 1_700_000_000_000)),
        ])
        let viewModel = HealthViewModel(client: client)
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            await viewModel.load()
        }
        await task.value
        guard case .loading = viewModel.state else {
            Issue.record("Expected pre-cancelled load to remain .loading", severity: .error)
            return
        }
    }

    @Test func requestReloadIncrementsTokenMonotonically() {
        let viewModel = HealthViewModel(client: MockHealthClient([]))
        #expect(viewModel.reloadToken == 0)
        viewModel.requestReload()
        #expect(viewModel.reloadToken == 1)
        viewModel.requestReload()
        #expect(viewModel.reloadToken == 2)
    }

    @Test func formatsErrorSummariesExactly() {
        let badRequest = Components.Schemas.ErrorBody(
            code: .INVALID_REQUEST_HEADER,
            message: .init(short: "Bad header"),
            request_id: nil
        )
        #expect(
            HealthViewModel.errorSummary(for: .serverError(statusCode: 400, body: badRequest))
                == "HTTP 400 (INVALID_REQUEST_HEADER): Bad header"
        )

        let emptyRequestId = Components.Schemas.ErrorBody(
            code: .INVALID_REQUEST_HEADER,
            message: .init(short: "Bad header"),
            request_id: ""
        )
        #expect(
            HealthViewModel.errorSummary(for: .serverError(statusCode: 400, body: emptyRequestId))
                == "HTTP 400 (INVALID_REQUEST_HEADER): Bad header"
        )

        let serverError = Components.Schemas.ErrorBody(
            code: .SYSTEM_TIME_ERROR,
            message: .init(short: "Clock failure"),
            request_id: "req-500"
        )
        #expect(
            HealthViewModel.errorSummary(for: .serverError(statusCode: 500, body: serverError))
                == "HTTP 500 (SYSTEM_TIME_ERROR) [req-500]: Clock failure"
        )

        #expect(HealthViewModel.errorSummary(for: .unexpectedStatus(statusCode: 404)) == "Unexpected HTTP status: 404")

        let transportError = URLError(.timedOut)
        #expect(
            HealthViewModel.errorSummary(for: .transport(transportError))
                == "Network error: \(transportError.localizedDescription)"
        )

        let decodingError = StubTransportError.connectionLost
        #expect(
            HealthViewModel.errorSummary(for: .decoding(decodingError))
                == "Response decoding error: \(decodingError.localizedDescription)"
        )
    }
}
