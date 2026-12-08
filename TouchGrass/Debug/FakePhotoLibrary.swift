#if DEBUG
import Foundation

/// A stand-in for the Photos library, for tests and the simulator: it keeps what it is given in memory and answers
/// the permission prompt as told.
nonisolated final class FakePhotoLibrary: PhotoLibrary, @unchecked Sendable {
    nonisolated struct Item: Equatable, Sendable {
        var data: Data
        var createdAt: Date
    }

    private let lock = NSLock()
    private var currentAccess: PhotoLibraryAccess
    private let promptAnswer: PhotoLibraryAccess
    private var addedItems: [Item] = []
    private var prompts = 0

    init(access: PhotoLibraryAccess = .notDetermined, promptAnswer: PhotoLibraryAccess = .granted) {
        currentAccess = access
        self.promptAnswer = promptAnswer
    }

    var access: PhotoLibraryAccess {
        get { lock.withLock { currentAccess } }
        set { lock.withLock { currentAccess = newValue } }
    }

    /// Every photo added so far.
    var items: [Item] { lock.withLock { addedItems } }

    /// How many times the permission prompt was shown.
    var promptCount: Int { lock.withLock { prompts } }

    func requestAccess() async -> PhotoLibraryAccess {
        lock.withLock {
            if currentAccess == .notDetermined {
                prompts += 1
                currentAccess = promptAnswer
            }
            return currentAccess
        }
    }

    func addPhoto(_ data: Data, createdAt: Date) async throws {
        try lock.withLock {
            guard currentAccess == .granted else { throw FakePhotoLibraryError.accessDenied }
            addedItems.append(Item(data: data, createdAt: createdAt))
        }
    }
}

nonisolated enum FakePhotoLibraryError: Error {
    case accessDenied
}
#endif
