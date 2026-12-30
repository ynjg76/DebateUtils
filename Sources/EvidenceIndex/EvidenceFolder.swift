import Foundation

struct EvidenceFile: Sendable {
    let url: URL
    let size: Int64
    let modified: Double
}

/// The Word files found in the chosen folders.
struct EvidenceFolderScan {
    let files: [EvidenceFile]
    /// Places that could not be read. Cards from here must not be removed.
    let unreadable: [FileFailure]

    init(folders: [URL]) {
        var files: [String: EvidenceFile] = [:]
        var unreadable: [FileFailure] = []
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
        for folder in folders {
            var isFolder: ObjCBool = false
            guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isFolder), isFolder.boolValue
            else {
                unreadable.append(FileFailure(path: folder.path, reason: "This folder could not be found."))
                continue
            }
            // macOS may report files under the folder's resolved path, such as
            // /private/var for /var. Keep the chosen path so they always match.
            let resolved = folder.path.withCString { realpath($0, nil) }.map { pointer in
                defer { free(pointer) }
                return String(cString: pointer)
            }
            func chosenPath(_ url: URL) -> String {
                guard let resolved, url.path.hasPrefix(resolved) else { return url.path }
                return folder.path + url.path.dropFirst(resolved.count)
            }
            let contents = FileManager.default.enumerator(
                at: folder, includingPropertiesForKeys: Array(keys),
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            ) { url, error in
                unreadable.append(FileFailure(path: chosenPath(url), reason: error.localizedDescription))
                return true
            }
            for case let url as URL in contents ?? FileManager.DirectoryEnumerator() {
                guard url.pathExtension.lowercased() == "docx", !url.lastPathComponent.hasPrefix("~$"),
                    let values = try? url.resourceValues(forKeys: keys), values.isRegularFile == true
                else { continue }
                let path = chosenPath(url)
                files[path] = EvidenceFile(
                    url: URL(fileURLWithPath: path), size: Int64(values.fileSize ?? 0),
                    modified: values.contentModificationDate?.timeIntervalSince1970 ?? 0)
            }
        }
        self.files = files.values.sorted { $0.url.path < $1.url.path }
        self.unreadable = unreadable
    }

    func covers(_ path: String) -> Bool {
        unreadable.contains { path == $0.path || path.hasPrefix($0.path + "/") }
    }
}
