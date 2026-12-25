import Foundation

public final class BackupStore: Sendable {
    public let directoryURL: URL

    public init(directoryURL: URL) {
        self.directoryURL = directoryURL
    }

    public static func defaultDirectory(isDemo: Bool) -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        let folder = isDemo ? "AulaF75ControlDemo" : "AulaF75Control"
        return appSupport.appendingPathComponent(folder).appendingPathComponent("Backups")
    }

    private func ensureDirectory() throws {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    }

    public func listBackups() -> [BackupRecord] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        var records: [BackupRecord] = []
        for url in urls where url.pathExtension == "json" {
            if let data = try? Data(contentsOf: url),
               let record = try? decoder.decode(BackupRecord.self, from: data) {
                records.append(record)
            }
        }
        return records.sorted { lhs, rhs in
            if lhs.isFactoryFirstRead != rhs.isFactoryFirstRead { return lhs.isFactoryFirstRead }
            return lhs.createdAt > rhs.createdAt
        }
    }

    /// Reads lightweight metadata for the UI without retaining full snapshot byte arrays in RAM.
    public func listBackupMetadata() -> [BackupMetadata] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        var items: [BackupMetadata] = []
        for url in urls where url.pathExtension == "json" {
            guard let data = try? Data(contentsOf: url),
                  let record = try? decoder.decode(BackupRecord.self, from: data) else { continue }
            items.append(BackupMetadata(
                id: record.id,
                createdAt: record.createdAt,
                label: record.label,
                isFactoryFirstRead: record.isFactoryFirstRead,
                sourceTransport: record.snapshot.sourceTransport,
                fileURL: url
            ))
        }
        return items.sorted { lhs, rhs in
            if lhs.isFactoryFirstRead != rhs.isFactoryFirstRead { return lhs.isFactoryFirstRead }
            return lhs.createdAt > rhs.createdAt
        }
    }

    public func loadBackup(from url: URL) throws -> BackupRecord {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(BackupRecord.self, from: data)
    }

    public func hasFactoryBackup() -> Bool {
        FileManager.default.fileExists(atPath: directoryURL.appendingPathComponent("factory-first-read.json").path)
    }

    /// Saves the immutable factory/first-read backup only once.
    @discardableResult
    public func saveFactoryBackupIfNeeded(_ snapshot: DeviceStateSnapshot) throws -> BackupRecord? {
        try ensureDirectory()
        let url = directoryURL.appendingPathComponent("factory-first-read.json")
        if FileManager.default.fileExists(atPath: url.path) {
            return nil
        }
        let record = BackupRecord(
            label: "First Read (Immutable Factory Snapshot)",
            isFactoryFirstRead: true,
            snapshot: snapshot
        )
        try writeRecord(record, to: url)
        return record
    }

    /// Saves a timestamped pre-write or manual backup atomically.
    @discardableResult
    public func saveBackup(_ snapshot: DeviceStateSnapshot, label: String) throws -> BackupRecord {
        try ensureDirectory()
        let record = BackupRecord(label: label, isFactoryFirstRead: false, snapshot: snapshot)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        let stamp = formatter.string(from: record.createdAt)
            .replacingOccurrences(of: ":", with: "-")
        let shortID = String(record.id.uuidString.prefix(8)).lowercased()
        let url = directoryURL.appendingPathComponent("backup-\(stamp)-\(shortID).json")
        try writeRecord(record, to: url)
        return record
    }

    public func exportBackup(_ record: BackupRecord, to url: URL) throws {
        try writeRecord(record, to: url)
    }

    public func importBackup(from url: URL) throws -> BackupRecord {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(BackupRecord.self, from: data)
        // Re-validate magic trailer immediately on import.
        try SafetyValidator.validateLedBlockStructure(decoded.snapshot.ledBlock)
        guard decoded.snapshot.perKeyRGB.count == PerKeyRGBTable.byteCount else {
            throw AulaError.invalidBlockLength(block: .perKeyRGB, expected: "\(PerKeyRGBTable.byteCount)", actual: decoded.snapshot.perKeyRGB.count)
        }
        guard decoded.snapshot.matrixBase.count >= KeymapTable.dataLength,
              decoded.snapshot.matrixFn.count >= KeymapTable.dataLength else {
            throw AulaError.invalidBlockLength(block: .matrixBase, expected: "≥ \(KeymapTable.dataLength)", actual: decoded.snapshot.matrixBase.count)
        }
        return try saveBackup(decoded.snapshot, label: "Imported: \(decoded.label)")
    }

    private func writeRecord(_ record: BackupRecord, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(record)
        do {
            try data.write(to: url, options: .atomic)
        } catch {
            throw AulaError.backupFailed(error.localizedDescription)
        }
    }
}
