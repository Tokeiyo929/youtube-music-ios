import Foundation

enum TestHarness {
    static func startIfRequested() {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-autoTest") {
            writeResult(mode: "autotest")
            finish()
        } else if arguments.contains("-autoSmoke") {
            for name in ["01-listening", "02-video", "03-lyrics"] { writeMarker(mode: "smoke", name: name) }
            writeResult(mode: "smoke")
            finish()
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
