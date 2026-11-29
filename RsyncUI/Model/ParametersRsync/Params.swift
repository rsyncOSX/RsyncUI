//
//  Params.swift
//  RsyncUI
//
//  Created by Thomas Evensen on 20/11/2025.
//

import Foundation
import RsyncArguments

@MainActor
struct Params {
    func params(
        config: SynchronizeConfiguration,
        restorePath: String? = nil
    ) -> Parameters {
        var rsyncdaemon = false
        var deleteExtraneous = false

        if config.rsyncdaemon == 1 {
            rsyncdaemon = true
        }
        if config.parameter4 != nil {
            deleteExtraneous = true
        }

        return Parameters(
            task: config.task,
            basicParameters: BasicRsyncParameters(
                archiveMode: DefaultRsyncParameters.archiveMode.rawValue,
                verboseOutput: DefaultRsyncParameters.verboseOutput.rawValue,
                compressionEnabled: DefaultRsyncParameters.compressionEnabled.rawValue,
                deleteExtraneous: deleteExtraneous ? DefaultRsyncParameters.deleteExtraneous.rawValue : ""
            ),
            optionalParameters: OptionalRsyncParameters(parameter8: config.parameter8,
                                                        parameter9: config.parameter9,
                                                        parameter10: config.parameter10,
                                                        parameter11: config.parameter11,
                                                        parameter12: config.parameter12,
                                                        parameter13: config.parameter13,
                                                        parameter14: config.parameter14),

            sshParameters: SSHParams().sshparams(config: config),
            paths: PathConfiguration(
                localCatalog: config.localCatalog,
                offsiteCatalog: config.offsiteCatalog,
                sharedPathForRestore: restorePath ?? SharedReference.shared.pathforrestore ?? ""
            ),
            // Only snapshot tasks have a snapshot number, ignore a number left on other tasks
            snapshotNumber: config.task == SharedReference.shared.snapshot ? config.snapshotnum : nil,
            isRsyncDaemon: rsyncdaemon, // Use Bool instead of -1/1
            rsyncVersion3: SharedReference.shared.rsyncversion3
        )
    }
}
