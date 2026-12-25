import AppKit

/// « J'aime » le morceau en cours.
/// Musique le fait par script. Spotify n'ouvre aucune porte pour ça : il passe devant un court instant, reçoit son propre raccourci (⌥⇧B), puis tout revient en place.
@MainActor
enum Like {
    enum Answer { case liked, unliked, sent, refused, unknown }
    private static var busy = false

    static func press(_ app: String, _ done: @escaping @MainActor (Answer) -> Void) {
        switch app {
        case "com.apple.Music": music(done)
        case "com.spotify.client": spotify(done)
        default: done(.unknown)
        }
    }

    private static func music(_ done: @escaping @MainActor (Answer) -> Void) {
        let script = """
        with timeout of 60 seconds
        tell application id "com.apple.Music"
            set now to not (favorited of current track)
            set favorited of current track to now
            return now
        end tell
        end timeout
        """
        let process = Process(), output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript"); process.arguments = ["-e", script]
        process.standardOutput = output; process.standardError = FileHandle.nullDevice
        process.terminationHandler = { ended in
            let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self), fine = ended.terminationStatus == 0
            DispatchQueue.main.async { MainActor.assumeIsolated { done(!fine ? .refused : text.contains("true") ? .liked : .unliked) } }
        }
        do { try process.run() } catch { done(.refused) }
    }

    /// press : faux pour un essai, qui fait l'aller-retour sans toucher aux favoris.
    static func spotify(press: Bool = true, _ done: @escaping @MainActor (Answer) -> Void) {
        guard AXIsProcessTrusted() else { return done(.refused) }
        guard !busy, let player = NSRunningApplication.runningApplications(withBundleIdentifier: "com.spotify.client").first, let url = player.bundleURL, let key = Letters.code("b") else { return done(.unknown) }
        busy = true
        let before = NSWorkspace.shared.frontmostApplication, away = before != player
        // Rangée dans le Dock, ou masquée : elle y retournera.
        let hidden = player.isHidden, small = Windows.minimized(player.processIdentifier)
        Task {
            defer { busy = false }
            if away || !small.isEmpty {
                _ = try? await NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
                small.forEach { Windows.minimize($0, false) }
                for _ in 0..<30 where !player.isActive { try? await Task.sleep(for: .milliseconds(50)) }
                // Une page qui sort du Dock met un instant à écouter le clavier.
                try? await Task.sleep(for: .milliseconds(small.isEmpty && !hidden ? 180 : 650))
            }
            // Quelqu'un est passé devant entre-temps : la touche irait ailleurs.
            guard NSWorkspace.shared.frontmostApplication == player else { return done(.unknown) }
            if press { Run.press(key, [.maskAlternate, .maskShift]) }
            try? await Task.sleep(for: .milliseconds(220))
            small.forEach { Windows.minimize($0, true) }
            if hidden { player.hide() }
            // Seulement si l'on n'est pas déjà parti ailleurs.
            if away, let back = before?.bundleURL, player.isActive || !small.isEmpty || hidden { _ = try? await NSWorkspace.shared.openApplication(at: back, configuration: NSWorkspace.OpenConfiguration()) }
            done(.sent)
        }
    }
}
