import Foundation
import UIKit

enum TestHarness {
    static func startIfRequested(presentLyrics: @escaping () -> Void = {}) {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-autoTest") {
            writeResult(mode: "autotest")
            finish()
        } else if arguments.contains("-autoSmoke") {
            // SpringBoard on a freshly booted, slow CI runner can leave the
            // launched app behind the home screen; the marker chain firing
            // then captures the home screen instead of the app (the runner's
            // re-launch activation does not always win the race). Hold the
            // chain until the scene is actually active.
            waitForForeground { runSmokeChain(presentLyrics: presentLyrics) }
        }
        #endif
    }

    private static func waitForForeground(retries: Int = 120, then run: @escaping () -> Void) {
        if UIApplication.shared.applicationState == .active || retries <= 0 {
            run()
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            waitForForeground(retries: retries - 1, then: run)
        }
    }

    private static func runSmokeChain(presentLyrics: @escaping () -> Void) {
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
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                            // Late presentation probe: run 46869700868 proved
                            // the sheet was up at +0.3s yet absent from the
                            // capture with the binding never flipping false,
                            // so re-check UIKit at the capture instant to tell
                            // a torn-down presentation from a stale screenshot.
                            logPresentation(stage: "03-capture")
                            writeMarker(mode: "smoke", name: "03-lyrics")
                            // The runner re-activates the app and waits 3s
                            // before each capture; exit(0) any earlier would
                            // send the device back to SpringBoard first.
                            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
                                writeResult(mode: "smoke")
                                finish()
                            }
                        }
                    }
                }
            }
    }
    static func logPresentation(stage: String) {
        let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
        for window in scene?.windows ?? [] {
            let presented = window.rootViewController?.presentedViewController
            print("HARNESS probe[\(stage)] key=\(window.isKeyWindow) hidden=\(window.isHidden) presented=\(presented != nil ? String(describing: type(of: presented!)) : "nil")"); fflush(stdout)
        }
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
