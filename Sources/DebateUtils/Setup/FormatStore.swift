import DebateFormats
import Foundation

/// Speech times saved under a league's name.
struct FormatStore {
    private let file: URL

    init(directory: URL) {
        file = directory.appendingPathComponent("Leagues.json")
    }

    func save(_ format: DebateFormat, league: String) throws {
        let formats = try all().merging([league: format]) { $1 }
        try JSONEncoder().encode(formats).write(to: file, options: .atomic)
    }

    func all() throws -> [String: DebateFormat] {
        guard FileManager.default.fileExists(atPath: file.path) else { return [:] }
        return try JSONDecoder().decode([String: DebateFormat].self, from: Data(contentsOf: file))
    }
}
