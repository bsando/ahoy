import Foundation

/// One JSON file per session. The hook is the only writer; writes are atomic so readers never see a torn file.
public struct StateStore {
    public static let defaultDirectory: URL = FileManager.default
        .homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Ahoy/sessions", isDirectory: true)

    public let directory: URL

    public init(directory: URL = StateStore.defaultDirectory) {
        self.directory = directory
    }

    public func load(_ sessionId: String) -> SessionRecord? {
        guard let data = try? Data(contentsOf: url(for: sessionId)) else { return nil }
        return try? Self.decoder.decode(SessionRecord.self, from: data)
    }

    public func loadAll() -> [SessionRecord] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        return names
            .filter { $0.hasSuffix(".json") && !$0.hasPrefix(".") }
            .sorted()
            .compactMap { load(String($0.dropLast(".json".count))) }
    }

    public func write(_ record: SessionRecord) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try Self.encoder.encode(record)
        let temp = directory.appendingPathComponent(".\(record.sessionId).\(UUID().uuidString).tmp")
        try data.write(to: temp)
        guard rename(temp.path, url(for: record.sessionId).path) == 0 else {
            try? FileManager.default.removeItem(at: temp)
            throw CocoaError(.fileWriteUnknown)
        }
    }

    public func delete(_ sessionId: String) {
        try? FileManager.default.removeItem(at: url(for: sessionId))
    }

    public func apply(_ action: ReducerAction) throws {
        switch action {
        case .write(let record): try write(record)
        case .delete(let sessionId): delete(sessionId)
        case .ignore: break
        }
    }

    private func url(for sessionId: String) -> URL {
        directory.appendingPathComponent("\(sessionId).json")
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(ISO8601.fractional.string(from: date))
        }
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let string = try decoder.singleValueContainer().decode(String.self)
            guard let date = ISO8601.parse(string) else {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "bad date \(string)"))
            }
            return date
        }
        return decoder
    }()
}

enum ISO8601 {
    static let fractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    static let plain = ISO8601DateFormatter()

    static func parse(_ string: String) -> Date? {
        fractional.date(from: string) ?? plain.date(from: string)
    }
}
