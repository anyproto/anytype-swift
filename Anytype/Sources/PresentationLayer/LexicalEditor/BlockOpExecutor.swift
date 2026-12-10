import BlockSync
import Services

/// Sends block ops one at a time, in order: each request finishes before the next starts, so a create always lands
/// after the text save before it. (The old editor sent requests concurrently, which let them arrive out of order.)
@MainActor
final class BlockOpExecutor {
    private let contextId: String
    private let blockService: any BlockServiceProtocol
    private let textService: any TextServiceProtocol
    private let onIdle: () -> Void
    private let onFailure: (any Error) -> Void

    private var queue: [Work] = []
    private var running = false

    init(
        contextId: String,
        blockService: any BlockServiceProtocol,
        textService: any TextServiceProtocol,
        onIdle: @escaping () -> Void,
        onFailure: @escaping (any Error) -> Void
    ) {
        self.contextId = contextId
        self.blockService = blockService
        self.textService = textService
        self.onIdle = onIdle
        self.onFailure = onFailure
    }

    /// Nothing queued and nothing in flight: the stored page reflects everything we sent.
    var isIdle: Bool { !running && queue.isEmpty }

    func enqueue(_ ops: [BlockOp]) {
        for op in ops {
            // A queued text save for the same block is outdated: only the latest text needs sending.
            if case let .setText(id, _, _) = op {
                queue.removeAll { if case .op(.setText(id, _, _)) = $0 { true } else { false } }
            }
            queue.append(.op(op))
        }
        start()
    }

    /// Runs `request` once everything queued before it has landed, e.g. a paste into a block just typed.
    func enqueue(_ request: @escaping @MainActor () async throws -> Void) {
        queue.append(.request(request))
        start()
    }

    private func start() {
        guard !running, !queue.isEmpty else { return }
        running = true
        Task { await drain() }
    }

    private func drain() async {
        while !queue.isEmpty {
            let work = queue.removeFirst()
            do {
                switch work {
                case let .op(op): try await send(op)
                case let .request(request): try await request()
                }
            } catch {
                queue.removeAll()
                running = false
                onFailure(error)
                return
            }
        }
        running = false
        onIdle()
    }

    private func send(_ op: BlockOp) async throws {
        #if DEBUG
        lexicalLog.info("send \(String(describing: op), privacy: .public)")
        #endif
        switch op {
        case let .create(block, placement):
            guard let info = block.information else { throw ExecutorError.cannotCreateNonTextBlock }
            _ = try await blockService.add(contextId: contextId, targetId: placement.target, info: info, position: placement.position)
        case let .move(id, placement):
            try await blockService.move(contextId: contextId, blockIds: [id], targetContextID: contextId, dropTargetID: placement.target, position: placement.position)
        case let .setText(id, text, marks):
            let string = MiddlewareString(text: text, marks: marks.middleware)
            // The middleware doesn't echo text to its sender, so the local copy is updated first, as the old editor does.
            await EventsBunch(contextId: contextId, localEvents: [.setText(blockId: id, text: string)]).send()
            try await textService.setText(contextId: contextId, blockId: id, middlewareString: string)
        case let .setStyle(id, raw):
            guard let style = BlockText.Style(raw: raw) else { throw ExecutorError.unknownStyle(raw) }
            try await textService.setStyle(contextId: contextId, blockId: id, style: style)
        case let .setChecked(id, checked):
            try await textService.checked(contextId: contextId, blockId: id, newValue: checked)
        case let .delete(ids):
            try await blockService.delete(contextId: contextId, blockIds: ids)
        }
    }

    private enum Work {
        case op(BlockOp)
        case request(@MainActor () async throws -> Void)
    }

    enum ExecutorError: Error {
        case cannotCreateNonTextBlock
        case unknownStyle(Int)
    }
}

private extension Placement {
    var target: String {
        switch self {
        case let .after(id), let .before(id), let .inside(id): id
        }
    }

    var position: BlockPosition {
        switch self {
        case .after: .bottom
        case .before: .top
        case .inside: .inner
        }
    }
}
