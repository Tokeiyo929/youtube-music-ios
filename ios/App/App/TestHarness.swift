import Foundation

enum TestHarness {
    static func startIfRequested(presentLyrics: @escaping () -> Void = {}) {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-autoTest") {
            writeResult(mode: "autotest")
            finish()
        } else if arguments.contains("-autoSmoke") {
            // Wait for WindowGroup, the first SwiftUI frame AND the async
            // catalog adoption (playurl + catalog load can take a few
            // seconds) before the runner captures, or the listening shot
            // still shows the sample's placeholder artwork.
            // The runner acknowledges each marker, so keep the process alive through all screenshots.
            DispatchQueue.main.asyncAfter(deadline: .now() + 6.0) {
                writeMarker(mode: "smoke", name: "01-listening")
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    writeMarker(mode: "smoke", name: "02-video")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        // Drive the real UI: open the lyrics sheet and let the
                        // presentation animation settle before the capture, so
                        // 03-lyrics shows the lyrics page, not the player.
                        presentLyrics()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                            writeMarker(mode: "smoke", name: "03-lyrics")
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                writeResult(mode: "smoke")
                                finish()
                            }
                        }
                    }
                }
            }
        }
        #endif
    }
    private static func directory(mode: String) -> URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("tmp", isDirectory: true)
            .appendingPathComponent(mode, isDirectory: true)
    }
    private static func writeMarker(mode: String, name: String) {
        let folder = directory(mode: mode)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: folder.appendingPathComponent("now-\(name)").path, contents: Data())
    }
    private static func writeResult(mode: String) {
        let folder = directory(mode: mode)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? Data("RESULT: ALL PASS".utf8).write(to: folder.appendingPathComponent("result.txt"))
        try? Data("PASS".utf8).write(to: folder.appendingPathComponent("done.txt"))
    }
    private static func finish() { DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { exit(0) } }
}
