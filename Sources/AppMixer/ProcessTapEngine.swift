import CoreAudio
import AudioToolbox
import Foundation

/// Moteur de mixage : pour chaque appli "contrôlée", on crée un process tap
/// (qui coupe la sortie d'origine de l'appli et nous donne son audio), puis on
/// agrège tous ces taps + le vrai périphérique de sortie dans un seul
/// "aggregate device". Un IOProc temps réel applique le gain de chaque slider
/// et somme le tout vers les haut-parleurs.
@available(macOS 14.2, *)
final class ProcessTapEngine: @unchecked Sendable {

    struct Channel {
        let process: AudioProcess
        var tapID: AudioObjectID
        var tapUID: String
        var gain: Float          // 0.0 ... 1.0 (au-delà = boost)
        var muted: Bool
    }

    private(set) var channels: [Channel] = []
    private var aggregateID: AudioObjectID = .unknown
    private var ioProcID: AudioDeviceIOProcID?
    private var outputDeviceID: AudioObjectID = .unknown

    /// Tableau de gains effectifs, lu par le thread temps réel. Aligné sur l'ordre des taps.
    private let gains = UnsafeMutablePointer<Float>.allocate(capacity: 64)
    private var liveChannelCount: Int32 = 0

    init() {
        gains.initialize(repeating: 1.0, count: 64)
    }

    deinit {
        teardown()
        gains.deallocate()
    }

    // MARK: - API publique

    /// (Re)construit le moteur pour la liste de process donnée, en sortie sur `outputDeviceID`.
    func rebuild(processes: [AudioProcess], gains gainMap: [AudioObjectID: Float],
                 mutes: [AudioObjectID: Bool], outputDevice: AudioObjectID) throws {
        teardown()
        outputDeviceID = outputDevice
        guard !processes.isEmpty else { return }

        var newChannels: [Channel] = []
        for p in processes {
            guard let (tapID, tapUID) = try? createTap(for: p) else { continue }
            newChannels.append(Channel(process: p, tapID: tapID, tapUID: tapUID,
                                       gain: gainMap[p.id] ?? 1.0,
                                       muted: mutes[p.id] ?? false))
        }
        guard !newChannels.isEmpty else { return }
        channels = newChannels
        syncGains()

        try buildAggregate()
        try start()
    }

    /// Met à jour le gain d'une appli sans tout reconstruire (temps réel safe).
    func setGain(_ value: Float, muted: Bool, for processID: AudioObjectID) {
        guard let idx = channels.firstIndex(where: { $0.process.id == processID }) else { return }
        channels[idx].gain = value
        channels[idx].muted = muted
        syncGains()
    }

    func teardown() {
        if aggregateID.isValid {
            if let ioProcID {
                AudioDeviceStop(aggregateID, ioProcID)
                AudioDeviceDestroyIOProcID(aggregateID, ioProcID)
            }
            AudioHardwareDestroyAggregateDevice(aggregateID)
        }
        ioProcID = nil
        aggregateID = .unknown
        for ch in channels { AudioHardwareDestroyProcessTap(ch.tapID) }
        channels = []
        liveChannelCount = 0
    }

    // MARK: - Construction

    private func createTap(for process: AudioProcess) throws -> (AudioObjectID, String) {
        let desc = CATapDescription(stereoMixdownOfProcesses: [process.id])
        desc.name = "AppMixer - \(process.name)"
        desc.isPrivate = true
        desc.muteBehavior = .mutedWhenTapped   // l'appli est muette tant qu'on la tape; on la rejoue nous-mêmes
        var tapID = AudioObjectID.unknown
        let status = AudioHardwareCreateProcessTap(desc, &tapID)
        guard status == noErr, tapID.isValid else {
            throw CAError(status: status, context: "createTap \(process.name)")
        }
        return (tapID, desc.uuid.uuidString)
    }

    private func outputDeviceUID() throws -> String {
        guard let uid = outputDeviceID.readString(kAudioDevicePropertyDeviceUID) else {
            throw CAError(status: -1, context: "UID du périphérique de sortie introuvable")
        }
        return uid
    }

    private func buildAggregate() throws {
        let outUID = try outputDeviceUID()
        let tapList: [[String: Any]] = channels.map { ch in
            [kAudioSubTapUIDKey: ch.tapUID,
             kAudioSubTapDriftCompensationKey: true]
        }
        let description: [String: Any] = [
            kAudioAggregateDeviceNameKey: "AppMixer Output",
            kAudioAggregateDeviceUIDKey: "com.appmixer.aggregate",
            kAudioAggregateDeviceMainSubDeviceKey: outUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outUID]],
            kAudioAggregateDeviceTapListKey: tapList,
            kAudioAggregateDeviceTapAutoStartKey: true,
        ]
        var aggID = AudioObjectID.unknown
        let status = AudioHardwareCreateAggregateDevice(description as CFDictionary, &aggID)
        guard status == noErr, aggID.isValid else {
            throw CAError(status: status, context: "createAggregateDevice")
        }
        aggregateID = aggID
    }

    private func start() throws {
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        var procID: AudioDeviceIOProcID?
        var status = AudioDeviceCreateIOProcID(aggregateID, ioProc, selfPtr, &procID)
        guard status == noErr, let procID else {
            throw CAError(status: status, context: "createIOProc")
        }
        ioProcID = procID
        status = AudioDeviceStart(aggregateID, procID)
        guard status == noErr else { throw CAError(status: status, context: "AudioDeviceStart") }
    }

    // MARK: - Gains (pont thread principal -> thread temps réel)

    private func syncGains() {
        for (i, ch) in channels.enumerated() where i < 64 {
            gains[i] = ch.muted ? 0.0 : ch.gain
        }
        liveChannelCount = Int32(min(channels.count, 64))
    }

    /// Appelé depuis l'IOProc (thread temps réel). Ne fait QUE de la lecture/copie.
    fileprivate func render(input: UnsafePointer<AudioBufferList>,
                            output: UnsafeMutablePointer<AudioBufferList>) {
        let inList = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        let outList = UnsafeMutableAudioBufferListPointer(output)

        // 1) on vide la sortie
        for ob in outList {
            if let data = ob.mData {
                memset(data, 0, Int(ob.mDataByteSize))
            }
        }
        guard let firstOut = outList.first, let outData = firstOut.mData else { return }
        let outFloats = outData.assumingMemoryBound(to: Float.self)
        let outCount = Int(firstOut.mDataByteSize) / MemoryLayout<Float>.size

        // 2) on somme chaque tap (un buffer d'entrée par appli) avec son gain
        let n = Int(liveChannelCount)
        for (i, ib) in inList.enumerated() where i < n {
            let g = gains[i]
            guard g != 0, let inData = ib.mData else { continue }
            let inFloats = inData.assumingMemoryBound(to: Float.self)
            let count = min(outCount, Int(ib.mDataByteSize) / MemoryLayout<Float>.size)
            var s = 0
            while s < count {
                outFloats[s] += inFloats[s] * g
                s += 1
            }
        }
    }
}

/// IOProc C : pont vers l'instance ProcessTapEngine.
@available(macOS 14.2, *)
private func ioProc(_ inDevice: AudioObjectID,
                    _ inNow: UnsafePointer<AudioTimeStamp>,
                    _ inInputData: UnsafePointer<AudioBufferList>,
                    _ inInputTime: UnsafePointer<AudioTimeStamp>,
                    _ outOutputData: UnsafeMutablePointer<AudioBufferList>,
                    _ inOutputTime: UnsafePointer<AudioTimeStamp>,
                    _ inClientData: UnsafeMutableRawPointer?) -> OSStatus {
    guard let inClientData else { return noErr }
    let engine = Unmanaged<ProcessTapEngine>.fromOpaque(inClientData).takeUnretainedValue()
    engine.render(input: inInputData, output: outOutputData)
    return noErr
}
