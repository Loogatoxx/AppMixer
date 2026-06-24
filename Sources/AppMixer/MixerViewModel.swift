import SwiftUI
import CoreAudio
import Combine

/// État d'une appli dans le mélangeur (slider + mute).
struct MixerChannelState: Identifiable {
    let process: AudioProcess
    var id: AudioObjectID { process.id }
    var volume: Double      // 0.0 ... 1.0
    var muted: Bool
    var controlled: Bool    // true = on intercepte le son de cette appli
}

@available(macOS 14.2, *)
@MainActor
final class MixerViewModel: ObservableObject {
    @Published var channels: [MixerChannelState] = []
    @Published var outputDevices: [OutputDevice] = []
    @Published var selectedOutput: OutputDevice?
    @Published var lastError: String?
    @Published var engineActive: Bool = false
    /// Niveau capté par appli (0...1), pour le VU-mètre.
    @Published var levels: [AudioObjectID: Float] = [:]
    /// N'afficher que les applis qui émettent du son (ou qu'on contrôle).
    @Published var showOnlyActive: Bool = false

    /// Volume maximum (2.0 = boost 200%).
    static let maxVolume: Double = 2.0

    private let engine = ProcessTapEngine()
    private var refreshTimer: Timer?
    private var meterTimer: Timer?

    init() {
        refreshDevices()
        refreshProcesses()
        // Rafraîchit la liste des applis régulièrement (apparition/disparition).
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshProcesses() }
        }
        // VU-mètre : lit les niveaux captés ~12 fois/s.
        meterTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.engineActive else { return }
                self.levels = self.engine.peakByProcess()
            }
        }
    }

    func refreshDevices() {
        outputDevices = OutputDevices.all()
        if selectedOutput == nil || !outputDevices.contains(where: { $0.uid == selectedOutput?.uid }) {
            selectedOutput = OutputDevices.systemDefault().flatMap { def in
                outputDevices.first(where: { $0.uid == def.uid })
            } ?? outputDevices.first
        }
    }

    func refreshProcesses() {
        let live = AudioProcessMonitor.current()
        // On fusionne en gardant l'état (volume/mute/controlled) des applis déjà connues.
        var merged: [MixerChannelState] = []
        for p in live {
            if let existing = channels.first(where: { $0.id == p.id }) {
                merged.append(MixerChannelState(process: p, volume: existing.volume,
                                                muted: existing.muted, controlled: existing.controlled))
            } else {
                merged.append(MixerChannelState(process: p, volume: 1.0, muted: false, controlled: false))
            }
        }
        channels = merged
    }

    /// Active/désactive l'interception d'une appli, puis reconstruit le moteur.
    func setControlled(_ controlled: Bool, for id: AudioObjectID) {
        guard let idx = channels.firstIndex(where: { $0.id == id }) else { return }
        channels[idx].controlled = controlled
        applyEngine()
    }

    func setVolume(_ value: Double, for id: AudioObjectID) {
        guard let idx = channels.firstIndex(where: { $0.id == id }) else { return }
        channels[idx].volume = value
        if channels[idx].controlled {
            engine.setGain(Float(value), muted: channels[idx].muted, for: id)
        }
    }

    func setMuted(_ muted: Bool, for id: AudioObjectID) {
        guard let idx = channels.firstIndex(where: { $0.id == id }) else { return }
        channels[idx].muted = muted
        if channels[idx].controlled {
            engine.setGain(Float(channels[idx].volume), muted: muted, for: id)
        }
    }

    func selectOutput(_ device: OutputDevice) {
        selectedOutput = device
        applyEngine()
    }

    /// Remet tous les volumes à 100 % et désactive tous les mutes.
    func resetAll() {
        for i in channels.indices {
            channels[i].volume = 1.0
            channels[i].muted = false
            if channels[i].controlled {
                engine.setGain(1.0, muted: false, for: channels[i].id)
            }
        }
    }

    /// Applis affichées selon le filtre "actives seulement".
    var visibleChannels: [MixerChannelState] {
        guard showOnlyActive else { return channels }
        return channels.filter { $0.process.isPlayingOutput || $0.controlled }
    }

    /// Reconstruit le moteur de tap à partir des applis contrôlées.
    private func applyEngine() {
        guard let output = selectedOutput else { return }
        let controlled = channels.filter { $0.controlled }
        let processes = controlled.map { $0.process }
        let gains = Dictionary(uniqueKeysWithValues: controlled.map { ($0.id, Float($0.volume)) })
        let mutes = Dictionary(uniqueKeysWithValues: controlled.map { ($0.id, $0.muted) })
        do {
            try engine.rebuild(processes: processes, gains: gains, mutes: mutes, outputDevice: output.id)
            engineActive = !processes.isEmpty
            lastError = nil
        } catch {
            engineActive = false
            lastError = error.localizedDescription
            NSLog("AppMixer: \(error)")
        }
    }
}
