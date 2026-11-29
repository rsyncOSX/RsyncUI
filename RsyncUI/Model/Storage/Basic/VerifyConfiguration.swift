//
//  VerifyConfiguration.swift
//  RsyncSwiftUI
//
//  Created by Thomas Evensen on 25/02/2021.
//

import Foundation
import OSLog
import ProcessCommand

enum ValidateInputError: LocalizedError {
    case localcatalog
    case offsiteusername
    case notconnected
    case offsiteserver
    case snapshotnum
    case rsyncversion2

    var errorDescription: String? {
        switch self {
        case .localcatalog:
            String(localized: "Either local or remote cannot be empty")
        case .offsiteusername:
            String(localized: "Username cannot be empty")
        case .notconnected:
            String(localized: "Not connected, cannot create task")
        case .offsiteserver:
            String(localized: "Servername cannot be empty")
        case .snapshotnum:
            String(localized: "Snapshot number must be 1 or higher")
        case .rsyncversion2:
            String(localized: "Snapshot and syncremote require rsync ver3.x")
        }
    }
}

@MainActor
final class VerifyConfiguration: Connected {
    /// Verify parameters for a new or an updated config.
    /// When updating, pass the saved task as `existing`: the result then keeps the
    /// settings the form does not show, such as the SSH port and the snapshot plan.
    func verify(_ data: NewTask, existing: SynchronizeConfiguration? = nil) -> SynchronizeConfiguration? {
        var newconfig = existing ?? SynchronizeConfiguration()
        newconfig.task = data.newtask
        newconfig.backupID = data.newbackupID ?? ""
        newconfig.localCatalog = data.newlocalCatalog
        newconfig.offsiteCatalog = data.newoffsiteCatalog
        newconfig.offsiteServer = data.newoffsiteServer ?? ""
        newconfig.offsiteUsername = data.newoffsiteUsername ?? ""
        if existing == nil {
            newconfig.parameter4 = nil
            newconfig.dateRun = ""
        }
        if let hiddenID = data.hiddenID {
            newconfig.hiddenID = hiddenID
        }
        guard data.newlocalCatalog.isEmpty == false, data.newoffsiteCatalog.isEmpty == false else {
            propagateError(error: ValidateInputError.localcatalog)
            return nil
        }

        // Updating a snapshot task: never fall back to 1, that would make the
        // next run write into the existing first snapshot.
        if existing != nil, data.newtask == SharedReference.shared.snapshot,
           (data.snapshotnum ?? 0) < 1 {
            propagateError(error: ValidateInputError.snapshotnum)
            return nil
        }
        // Only snapshot tasks have a snapshot number
        newconfig.snapshotnum = data.newtask == SharedReference.shared.snapshot &&
            (data.snapshotnum ?? 0) > 0 ? data.snapshotnum : nil

        handleSnapshotAndSyncRemote(data: data, newconfig: &newconfig)

        do {
            let validated = try validateInput(config: newconfig)
            guard validated == true else { return nil }
        } catch {
            propagateError(error: error)
            return nil
        }

        if shouldCreateRemoteSnapshot(data: data, newconfig: newconfig) {
            snapshotcreateremotecatalog(config: newconfig)
        }

        return newconfig
    }

    private func handleSnapshotAndSyncRemote(data: NewTask, newconfig: inout SynchronizeConfiguration) {
        if data.newtask == SharedReference.shared.snapshot, newconfig.snapshotnum == nil {
            newconfig.task = SharedReference.shared.snapshot
            newconfig.snapshotnum = 1
        }
        if data.newtask == SharedReference.shared.syncremote {
            newconfig.task = SharedReference.shared.syncremote
        }
    }

    private func shouldCreateRemoteSnapshot(data: NewTask, newconfig: SynchronizeConfiguration) -> Bool {
        data.newtask == SharedReference.shared.snapshot && newconfig.snapshotnum == 1
    }

    /// Create remote snapshot catalog
    private func snapshotcreateremotecatalog(config: SynchronizeConfiguration) {
        guard config.offsiteServer.isEmpty == false else { return }
        let args = ArgumentsSnapshotCreateCatalog(config: config)

        let handlers = CreateCommandHandlers().createcommandhandlers(
            processTermination: { _, _ in }
        )

        let process = ProcessCommand(command: args.getCommand(),
                                     arguments: args.getArguments(),
                                     handlers: handlers)
        do {
            try process.executeProcess()
        } catch let err {
            let error = err
            SharedReference.shared.errorobject?.alert(error: error)
        }
    }

    /// Validate input, throws errors
    private func validateInput(config: SynchronizeConfiguration) throws -> Bool {
        guard config.localCatalog.isEmpty == false,
              config.offsiteCatalog.isEmpty == false
        else {
            throw ValidateInputError.localcatalog
        }
        if config.offsiteServer.isEmpty == false {
            guard config.offsiteUsername.isEmpty == false else {
                throw ValidateInputError.offsiteusername
            }
        }
        if config.offsiteUsername.isEmpty == false {
            guard config.offsiteServer.isEmpty == false else {
                throw ValidateInputError.offsiteserver
            }
        }

        if config.task == SharedReference.shared.snapshot {
            try validateSnapshotTask(config: config)
        }

        if config.task == SharedReference.shared.syncremote {
            try validateSyncRemoteTask(config: config)
        }
        return true
    }

    private func validateSnapshotTask(config: SynchronizeConfiguration) throws {
        guard SharedReference.shared.rsyncversion3 else {
            Logger.process.warning("VerifyConfiguration: snapshots requiere version 3.x of rsync.")
            throw ValidateInputError.rsyncversion2
        }
        guard connected(server: config.offsiteServer, port: Self.sshPort(for: config)) else {
            Logger.process.warning("VerifyConfiguration: not connected to remote server.")
            throw ValidateInputError.notconnected
        }
    }

    private func validateSyncRemoteTask(config: SynchronizeConfiguration) throws {
        guard SharedReference.shared.rsyncversion3 else {
            Logger.process.warning("VerifyConfiguration: syncremote requiere version 3.x of rsync.")
            throw ValidateInputError.rsyncversion2
        }

        guard config.offsiteServer.isEmpty == false, config.offsiteUsername.isEmpty == false else {
            throw ValidateInputError.offsiteusername
        }
    }

    func propagateError(error: Error) {
        SharedReference.shared.errorobject?.alert(error: error)
    }
}

protocol Connected {
    func connected(server: String?, port: Int) -> Bool
}

extension VerifyConfiguration {
    /// The SSH port the task connects to: its own port, else the global port, else 22.
    static func sshPort(for config: SynchronizeConfiguration,
                        globalPort: Int? = SharedReference.shared.sshport) -> Int {
        if let port = config.sshport, port != -1 { return port }
        if let globalPort, globalPort != -1 { return globalPort }
        return 22
    }
}

extension Connected {
    func connected(server: String?, port: Int) -> Bool {
        if let server {
            if server.isEmpty == false {
                let tcpconnection = TCPconnections()
                return tcpconnection.verifyTCPconnection(server, port: port, timeout: 1)
            } else {
                return true
            }
        }
        return false
    }
}
