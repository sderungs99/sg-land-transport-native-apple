// Runs the app's own LiveData.refresh through every order of steps, up to a bound. Compiled together with LiveData.swift by `check`.
//
// LiveData lives on the main actor, so a refresh has two indivisible steps: from its start to the `await` on the request, and from
// the answer to its end. This program holds every request open and decides which one is answered next.
import Foundation

/// What can happen while a screen with live arrivals exists. Each case names the code that allows it.
enum Step: Hashable {
    /// The screen appears or comes back. `whileVisible` starts `poll`, which refreshes at once.
    case open
    /// `poll` refreshes again. It waits for its previous refresh first, so it never has two under way.
    case timer
    /// `.refreshable` on the list. iOS does not start a second pull while one is running.
    case pull
    /// `RetryButton` in LiveRows.swift. It only exists while a failure is shown. Its task is never cancelled.
    case retry
    /// Another tab, the details sheet or the background. `whileVisible` cancels `poll`. iOS may cancel the pull as well.
    case leave(cancelsPull: Bool)
    case loads(Int)
    case fails(Int)
}

enum Rule: String, CaseIterable {
    case newestTimesShown, noOutdatedFailure, failureKeepsTimes, leavingIsSilent
}

struct RequestFailure: LocalizedError {
    let refresh: Int
    var errorDescription: String? { String(refresh) }
}

/// One screen with the real LiveData. The value that refresh 2 loads is the number 2, and its failure message is "2".
final class Screen {
    enum Origin { case poll, pull, retry }
    struct Refresh {
        let origin: Origin
        let task: Task<Void, Never>
        var isCancelled = false
    }

    let data = LiveData<Int>()
    private(set) var underWay: [Int: Refresh] = [:]
    private var requests: [Int: CheckedContinuation<Int, any Error>] = [:]
    private var isVisible = false
    private var started = 0
    private var left = 0
    private var cancelled: Set<Int> = []
    /// The newest refresh whose times were shown, or had to be.
    private var newest = 0

    func steps(refreshes: Int, leaves: Int) -> [Step] {
        func isRunning(_ origin: Origin) -> Bool { underWay.values.contains { $0.origin == origin && !$0.isCancelled } }
        var steps: [Step] = []
        if started < refreshes {
            if !isVisible { steps.append(.open) }
            if isVisible, !isRunning(.poll) { steps.append(.timer) }
            if isVisible, !underWay.values.contains(where: { $0.origin == .pull }) { steps.append(.pull) }
            if isVisible, data.failure != nil { steps.append(.retry) }
        }
        if isVisible, left < leaves {
            steps.append(.leave(cancelsPull: false))
            if isRunning(.pull) { steps.append(.leave(cancelsPull: true)) }
        }
        for number in underWay.keys.sorted() { steps += [.loads(number), .fails(number)] }
        return steps
    }

    /// Returns what happened, in the words of the app.
    func take(_ step: Step) async -> String {
        switch step {
        case .open:
            isVisible = true
            return "The screen opens. Refresh \(await start(.poll)) starts."
        case .timer: return "20 s pass. Refresh \(await start(.poll)) starts."
        case .pull: return "The user pulls to refresh. Refresh \(await start(.pull)) starts."
        case .retry: return "The user taps Retry. Refresh \(await start(.retry)) starts."
        case .leave(let cancelsPull):
            isVisible = false
            left += 1
            let stopped = underWay.filter { $0.value.origin == .poll || cancelsPull && $0.value.origin == .pull }.keys.sorted()
            for number in stopped {
                underWay[number]?.task.cancel()
                underWay[number]?.isCancelled = true
                cancelled.insert(number)
            }
            return "The user leaves the screen." + stopped.map { " Refresh \($0) is cancelled." }.joined()
        case .loads(let number):
            let wasCancelled = cancelled.contains(number)
            await answer(number, .success(number))
            // The app may ignore what a cancelled refresh loaded. If it shows it, that counts.
            if !wasCancelled || data.value == number { newest = max(newest, number) }
            return "Refresh \(number) loads."
        case .fails(let number):
            await answer(number, .failure(RequestFailure(refresh: number)))
            return "Refresh \(number) " + (cancelled.contains(number) ? "ends because it was cancelled." : "fails.")
        }
    }

    var shown: String {
        let times = data.value.map { "times from refresh \($0)" } ?? "no times"
        return times + (data.failure.map { ", with the failure of refresh \($0)" } ?? "")
    }

    var brokenRules: [Rule] {
        var broken: [Rule] = []
        if let value = data.value, value != newest { broken.append(.newestTimesShown) }
        if let failure = data.failure.flatMap({ Int($0) }) {
            if failure < newest { broken.append(.noOutdatedFailure) }
            if cancelled.contains(failure) { broken.append(.leavingIsSilent) }
        }
        if newest > 0, data.value == nil { broken.append(.failureKeepsTimes) }
        return broken
    }

    private func start(_ origin: Origin) async -> Int {
        started += 1
        let number = started
        let task = Task {
            await data.refresh(now: { .now }) { try await withCheckedThrowingContinuation { self.requests[number] = $0 } }
        }
        underWay[number] = Refresh(origin: origin, task: task)
        await wait("Refresh \(number) did not send its request at once") { self.requests[number] != nil }
        return number
    }

    private func answer(_ number: Int, _ result: Result<Int, any Error>) async {
        let task = underWay.removeValue(forKey: number)!.task
        var isDone = false
        Task { await task.value; isDone = true }
        requests.removeValue(forKey: number)!.resume(with: result)
        await wait("Refresh \(number) did not end after its answer") { isDone }
    }

    /// Ends the requests that are still open, so that no task outlives its order.
    func close() async {
        for number in underWay.keys.sorted() { await answer(number, .failure(CancellationError())) }
    }

    private func wait(_ problem: String, until isReady: () -> Bool) async {
        for _ in 0..<10_000 {
            if isReady() { return }
            await Task.yield()
        }
        FileHandle.standardError.write(Data("\(problem). The steps in RefreshOrders.swift no longer describe LiveData.refresh.\n".utf8))
        exit(2)
    }
}

/// Takes every order, depth first. LiveData cannot be copied, so each branch starts again from an empty screen.
final class Explorer {
    let refreshes: Int
    let leaves: Int
    private(set) var orders = 0
    private(set) var states = 0
    private(set) var shortest: [Rule: [Step]] = [:]

    init(refreshes: Int, leaves: Int) {
        self.refreshes = refreshes
        self.leaves = leaves
    }

    func run() async { await explore([], on: Screen()) }

    private func explore(_ path: [Step], on screen: Screen) async {
        states += 1
        for rule in screen.brokenRules where path.count < shortest[rule]?.count ?? .max { shortest[rule] = path }
        let steps = screen.steps(refreshes: refreshes, leaves: leaves)
        if steps.isEmpty { orders += 1 }
        for (index, step) in steps.enumerated() {
            // The last branch can go on with the screen that is already here.
            let next = index == steps.count - 1 ? screen : await replay(path)
            _ = await next.take(step)
            await explore(path + [step], on: next)
        }
    }

    private func replay(_ path: [Step]) async -> Screen {
        let screen = Screen()
        for step in path { _ = await screen.take(step) }
        return screen
    }

    func story(of path: [Step]) async -> [String] {
        let screen = Screen()
        var lines: [String] = []
        for step in path { lines.append("\(await screen.take(step)) On screen: \(screen.shown).") }
        await screen.close()
        return lines
    }
}

@main
struct RefreshOrders {
    struct Report: Encodable {
        let orders, states: Int
        /// The shortest order that breaks each rule.
        let broken: [String: [String]]
    }

    static func main() async throws {
        let explorer = Explorer(refreshes: Int(CommandLine.arguments[1])!, leaves: Int(CommandLine.arguments[2])!)
        await explorer.run()
        var broken: [String: [String]] = [:]
        for (rule, path) in explorer.shortest { broken[rule.rawValue] = await explorer.story(of: path) }
        print(String(decoding: try JSONEncoder().encode(Report(orders: explorer.orders, states: explorer.states, broken: broken)), as: UTF8.self))
    }
}
