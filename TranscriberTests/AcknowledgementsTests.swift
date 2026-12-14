import Testing
import Foundation
@testable import Transcriber

/// The in-app MIT notices must follow the pinned package versions: a bump
/// without updating `ThirdPartyNotice.all` fails here.
struct AcknowledgementsTests {
    @Test func noticesMatchThePinnedPackages() throws {
        let project = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Transcriber.xcodeproj/project.pbxproj")
        let pbxproj = try String(contentsOf: project, encoding: .utf8)
        let notices = Dictionary(uniqueKeysWithValues: ThirdPartyNotice.all.map { ($0.name, $0.version) })
        #expect(notices["ThinkingOrbs"] == "1.1.0")
        #expect(pbxproj.contains("version = \(notices["ThinkingOrbs"] ?? "?");"))
        #expect(pbxproj.contains("revision = \(notices["WhisperKit"] ?? "?")"))
    }
}
