import CoreAudio
import AudioToolbox
import AppKit

/// Un process audio repéré par Core Audio (= une appli qui peut jouer du son).
struct AudioProcess: Identifiable, Hashable {
    let id: AudioObjectID      // l'AudioObjectID du process (utilisé pour créer le tap)
    let pid: pid_t
    let bundleID: String?
    var name: String
    var isPlayingOutput: Bool

    var icon: NSImage? {
        guard let app = NSRunningApplication(processIdentifier: pid) else { return nil }
        return app.icon
    }
}

enum AudioProcessMonitor {
    /// Liste les process audio actuellement connus du système.
    static func current() -> [AudioProcess] {
        let ids: [AudioObjectID]
        do {
            ids = try AudioObjectID.system.readArray(kAudioHardwarePropertyProcessObjectList)
        } catch {
            NSLog("AppMixer: impossible de lire la liste des process: \(error)")
            return []
        }

        let mapped = ids.compactMap { objID -> AudioProcess? in
            let pid: pid_t = (try? objID.read(kAudioProcessPropertyPID, default: pid_t(-1))) ?? -1
            guard pid > 0 else { return nil }
            let bundleID = objID.readString(kAudioProcessPropertyBundleID)
            let runningOutput: UInt32 = (try? objID.read(kAudioProcessPropertyIsRunningOutput, default: UInt32(0))) ?? 0

            let name = displayName(pid: pid, bundleID: bundleID)
            return AudioProcess(id: objID,
                                pid: pid,
                                bundleID: bundleID,
                                name: name,
                                isPlayingOutput: runningOutput != 0)
        }
        // On garde uniquement les vraies applis (avec un bundle id ou un nom lisible),
        // triées avec celles qui jouent du son en premier.
        let filtered = mapped
            .filter { ($0.bundleID?.isEmpty == false) || NSRunningApplication(processIdentifier: $0.pid)?.localizedName != nil }
            .sorted { lhs, rhs in
                if lhs.isPlayingOutput != rhs.isPlayingOutput { return lhs.isPlayingOutput }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
        return filtered
    }

    private static func displayName(pid: pid_t, bundleID: String?) -> String {
        if let app = NSRunningApplication(processIdentifier: pid), let n = app.localizedName {
            return n
        }
        if let bundleID { return bundleID.components(separatedBy: ".").last ?? bundleID }
        return "PID \(pid)"
    }
}
