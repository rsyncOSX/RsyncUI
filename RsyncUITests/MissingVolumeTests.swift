import Foundation
@testable import RsyncUI
import Testing

struct MissingVolumeTests {
    @Test func volumeRootOnlyForVolumesPaths() {
        #expect(MissingVolume.volumeRoot("/Volumes/Backup/photos/") == "/Volumes/Backup")
        #expect(MissingVolume.volumeRoot("/Volumes/Backup") == "/Volumes/Backup")
        #expect(MissingVolume.volumeRoot("/Volumes") == nil)
        #expect(MissingVolume.volumeRoot("/Users/me/Documents") == nil)
        #expect(MissingVolume.volumeRoot("~/Documents") == nil)
    }

    @Test func missingLocalDestinationIsFound() {
        var config = SynchronizeConfiguration()
        config.localCatalog = NSHomeDirectory() + "/"
        config.offsiteCatalog = "/Volumes/RsyncUI-not-mounted-\(UUID().uuidString)/backup/"
        #expect(MissingVolume.path(for: config) == MissingVolume.volumeRoot(config.offsiteCatalog))
    }

    @Test func remoteDestinationIsNotChecked() {
        var config = SynchronizeConfiguration()
        config.localCatalog = NSHomeDirectory() + "/"
        config.offsiteCatalog = "/Volumes/RsyncUI-not-mounted-\(UUID().uuidString)/backup/"
        config.offsiteServer = "server.example"
        #expect(MissingVolume.path(for: config) == nil)
    }

    @Test func missingLocalSourceIsFound() {
        var config = SynchronizeConfiguration()
        config.localCatalog = "/Volumes/RsyncUI-not-mounted-\(UUID().uuidString)/data/"
        config.offsiteCatalog = "backup/"
        config.offsiteServer = "server.example"
        #expect(MissingVolume.path(for: config) != nil)
    }
}
