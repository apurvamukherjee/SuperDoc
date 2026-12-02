import Foundation

enum FolderWatcherError: Error {
    case cannotOpen(URL, errno: Int32)
}

/// Calls `onChange` on `queue` when a file in `folder` is added, removed or replaced. An atomic save replaces the
/// file, which shows up as a write to the folder itself, so watching the folder catches every save.
final class FolderWatcher: @unchecked Sendable {   // `source` is set once in init and only cancelled in deinit
    private let source: any DispatchSourceFileSystemObject

    init(_ folder: URL, queue: DispatchQueue = .main, onChange: @escaping @Sendable () -> Void) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let descriptor = open(folder.path, O_EVTONLY)
        guard descriptor >= 0 else { throw FolderWatcherError.cannotOpen(folder, errno: errno) }
        source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: [.write, .rename, .delete],
                                                           queue: queue)
        source.setEventHandler(handler: onChange)
        source.setCancelHandler { close(descriptor) }
        source.resume()
    }

    deinit {
        source.cancel()
    }
}
