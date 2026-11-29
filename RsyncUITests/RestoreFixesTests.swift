//
//  RestoreFixesTests.swift
//  RsyncUITests
//

import Foundation
@testable import RsyncUI
import RsyncArguments
import Testing

@MainActor
@Suite("Restore: file list, output and paths")
struct RestoreFixesTests {
    private func remoteConfig(task: String = "synchronize", offsiteCatalog: String) -> SynchronizeConfiguration {
        var config = SynchronizeConfiguration()
        config.task = task
        config.offsiteCatalog = offsiteCatalog
        config.offsiteServer = "example.invalid"
        config.offsiteUsername = "backup"
        return config
    }

    private func withDestination(_ body: (String) throws -> Void) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try body(directory.path)
    }

    // MARK: - File list parsing

    @Test("List entries are kept, also names with bytes, speedup and spaces")
    func listEntries() {
        let output = [
            "receiving incremental file list",
            "drwxr-xr-x          4,096 2026/11/29 07:51:07 .",
            "-rw-r--r--          1,234 2026/11/29 07:51:07 bytes.csv",
            "drwxr-xr-x          4,096 2026/11/29 07:51:07 speedup",
            "-rw-r--r--             12 2026/11/29 07:51:07 speedup/notes.txt",
            "-rw-r--r--             12 2026/11/29 07:51:07 My  Documents/a file.txt",
            "-rw-r--r--          6,148 2026/11/29 07:51:07 Documents/.DS_Store",
            "",
            "sent 20 bytes  received 1,234 bytes  2,508.00 bytes/sec",
            "total size is 1,246  speedup is 0.99",
        ]
        #expect(TrimOutputForRestore(output).trimmeddata == [
            "./.", "./bytes.csv", "./speedup", "./speedup/notes.txt", "./My  Documents/a file.txt",
        ])
    }

    // MARK: - Output kept apart from the file list

    @Test("A preview does not replace the file list")
    func previewKeepsFileList() {
        let restore = ObservableRestore()
        restore.selectedconfig = remoteConfig(offsiteCatalog: "/backup/")
        restore.restorefilelist = [RsyncOutputData(record: "./a.txt")]
        restore.filestorestore = "./a.txt"
        restore.processTermination(stringoutputfromrsync: ["receiving incremental file list", "a.txt"],
                                   hiddenID: nil, outcome: .success)
        #expect(restore.restorefilelist.map(\.record) == ["./a.txt"])
        #expect(restore.restoreoutput.map(\.record) == ["receiving incremental file list", "a.txt"])
        #expect(restore.filestorestore == "./a.txt")
        #expect(restore.presentrestorelist)
    }

    // MARK: - Paths

    @Test("Restore everything copies the folder contents also without a trailing slash")
    func fullRestoreAddsSlash() throws {
        try withDestination { destination in
            let restore = ObservableRestore()
            restore.selectedconfig = remoteConfig(offsiteCatalog: "/backup/Documents")
            restore.filestorestore = "./."
            restore.pathforrestore = destination
            let arguments = try restore.restoreArguments(forDisplay: false)
            #expect(arguments.contains("backup@example.invalid:/backup/Documents/"))
        }
    }

    @Test("A snapshot number left on a synchronize task is ignored")
    func staleSnapshotNumberIgnored() throws {
        try withDestination { destination in
            var config = remoteConfig(offsiteCatalog: "/backup/Documents/")
            config.snapshotnum = 5
            let restore = ObservableRestore()
            restore.selectedconfig = config
            restore.pathforrestore = destination

            restore.filestorestore = "./a.txt"
            let fileArguments = try restore.restoreArguments(forDisplay: false)
            #expect(fileArguments.contains("backup@example.invalid:/backup/Documents/a.txt"))

            restore.filestorestore = "./."
            let fullArguments = try restore.restoreArguments(forDisplay: false)
            #expect(fullArguments.contains("backup@example.invalid:/backup/Documents/"))
            #expect(Params().params(config: config).snapshotNumber == nil)
        }
    }

    @Test("A file in a snapshot is restored from that snapshot")
    func snapshotFileRestore() throws {
        try withDestination { destination in
            var config = remoteConfig(task: "snapshot", offsiteCatalog: "/backup/snaps/")
            config.snapshotnum = 8
            let restore = ObservableRestore()
            restore.selectedconfig = config
            restore.selectedSnapshot = "./3"
            restore.pathforrestore = destination
            restore.filestorestore = "./a.txt"
            let arguments = try restore.restoreArguments(forDisplay: false)
            #expect(arguments.contains("backup@example.invalid:/backup/snaps/3/a.txt"))
        }
    }

    // MARK: - Snapshot number in the Add/Edit form

    @Test("Selecting a synchronize task after a snapshot task clears the snapshot number")
    func formClearsSnapshotNumber() {
        let form = ObservableAddConfigurations()
        var snapshot = remoteConfig(task: "snapshot", offsiteCatalog: "/backup/snaps/")
        snapshot.snapshotnum = 8
        form.updateview(snapshot)
        #expect(form.snapshotnum == "8")
        form.updateview(remoteConfig(offsiteCatalog: "/backup/Documents/"))
        #expect(form.snapshotnum.isEmpty)
    }

    @Test("Verify drops a snapshot number for other task types")
    func verifyDropsSnapshotNumber() throws {
        let data = NewTask("synchronize", "/Users/test/Documents", "/backup/Documents/",
                           nil, nil, "Test", 3, 8)
        let result = try #require(VerifyConfiguration().verify(data))
        #expect(result.snapshotnum == nil)
    }
}
