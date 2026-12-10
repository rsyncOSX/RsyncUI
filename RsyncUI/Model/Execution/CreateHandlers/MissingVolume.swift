//
//  MissingVolume.swift
//  RsyncUI
//

import Foundation

/// rsync discovers that a source or destination is missing. When it fails, this
/// tells whether the cause is a local volume under /Volumes that is not mounted.
enum MissingVolume {
    /// The missing volume (/Volumes/<name>) used by the task, or nil.
    /// Remote paths are not checked: only localCatalog, and offsiteCatalog for local tasks.
    static func path(for config: SynchronizeConfiguration) -> String? {
        var paths = [config.localCatalog]
        if config.offsiteServer.isEmpty {
            paths.append(config.offsiteCatalog)
        }
        for path in paths {
            if let volume = volumeRoot(path), !FileManager.default.fileExists(atPath: volume) {
                return volume
            }
        }
        return nil
    }

    static func volumeRoot(_ path: String) -> String? {
        let components = (path as NSString).expandingTildeInPath.split(separator: "/")
        guard components.count >= 2, components[0] == "Volumes" else { return nil }
        return "/Volumes/" + components[1]
    }
}

/// One message after estimate or execute listing the tasks that were skipped.
struct MissingVolumeNotice: LocalizedError {
    /// Task name and missing volume
    let tasks: [(name: String, volume: String)]

    var errorDescription: String? {
        let count = tasks.count
        return "\(count) task\(count == 1 ? " was" : "s were") not synchronized because the volume is not mounted"
    }

    var recoverySuggestion: String? {
        tasks.map { "\($0.name) (\($0.volume))" }.joined(separator: "\n")
    }

    static func entry(_ config: SynchronizeConfiguration, volume: String) -> (name: String, volume: String) {
        (config.backupID.isEmpty ? "#\(config.hiddenID)" : config.backupID, volume)
    }
}
