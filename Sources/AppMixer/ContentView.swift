import SwiftUI

@available(macOS 14.2, *)
struct ContentView: View {
    @ObservedObject var model: MixerViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            if model.visibleChannels.isEmpty {
                emptyState
            } else {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach($model.channels) { $channel in
                            if !model.showOnlyActive || channel.process.isPlayingOutput || channel.controlled {
                                ChannelRow(channel: $channel, model: model)
                                Divider().opacity(0.4)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }
                // Une ScrollView n'a pas de hauteur intrinsèque : dans une fenêtre
                // MenuBarExtra (auto-dimensionnée) il faut lui en imposer une, sinon
                // elle s'effondre à 0 et les lignes deviennent invisibles.
                .frame(height: min(CGFloat(model.visibleChannels.count) * 60 + 12, 460))
            }
            Divider()
            footer
        }
        .frame(width: 340)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "slider.vertical.3")
                .foregroundStyle(.tint)
            Text("AppMixer").font(.headline)
            Spacer()
            Button {
                model.showOnlyActive.toggle()
            } label: {
                Image(systemName: model.showOnlyActive ? "waveform.circle.fill" : "waveform.circle")
                    .foregroundStyle(model.showOnlyActive ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            }
            .buttonStyle(.borderless)
            .help(model.showOnlyActive ? "Afficher toutes les applis" : "N'afficher que les applis qui jouent du son")

            Button {
                model.resetAll()
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help("Réinitialiser tous les volumes à 100 %")

            Circle()
                .fill(model.engineActive ? Color.green : Color.secondary.opacity(0.4))
                .frame(width: 8, height: 8)
                .help(model.engineActive ? "Mélangeur actif" : "Inactif")
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
    }

    private var emptyState: some View {
        Text("Aucune application audio détectée.\nLance une vidéo, un appel FaceTime…")
            .font(.callout)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(24)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let err = model.lastError {
                Label(err, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption2).foregroundStyle(.orange).lineLimit(2)
            }
            HStack(spacing: 6) {
                Image(systemName: "hifispeaker")
                    .foregroundStyle(.secondary)
                Picker("", selection: Binding(
                    get: { model.selectedOutput?.uid ?? "" },
                    set: { uid in
                        if let dev = model.outputDevices.first(where: { $0.uid == uid }) {
                            model.selectOutput(dev)
                        }
                    })) {
                    ForEach(model.outputDevices) { dev in
                        Text(dev.name).tag(dev.uid)
                    }
                }
                .labelsHidden()
                Spacer()
                Button { NSApp.terminate(nil) } label: {
                    Image(systemName: "power")
                }
                .buttonStyle(.borderless)
                .help("Quitter")
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
    }
}

@available(macOS 14.2, *)
struct ChannelRow: View {
    @Binding var channel: MixerChannelState
    let model: MixerViewModel

    var body: some View {
        HStack(spacing: 10) {
            appIcon
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(channel.process.name)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                    if channel.process.isPlayingOutput {
                        Image(systemName: "waveform")
                            .font(.system(size: 9))
                            .foregroundStyle(.green)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { channel.controlled },
                        set: { model.setControlled($0, for: channel.id) }))
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .help("Intercepter le son de cette appli")
                }
                HStack(spacing: 8) {
                    Button {
                        model.setMuted(!channel.muted, for: channel.id)
                    } label: {
                        Image(systemName: channel.muted ? "speaker.slash.fill" : "speaker.fill")
                            .foregroundStyle(channel.muted ? .red : .secondary)
                    }
                    .buttonStyle(.borderless)
                    .disabled(!channel.controlled)

                    Slider(value: Binding(
                        get: { channel.volume },
                        set: { model.setVolume($0, for: channel.id) }),
                        in: 0...MixerViewModel.maxVolume)
                        .tint(channel.volume > 1.0 ? .orange : nil)
                        .disabled(!channel.controlled || channel.muted)

                    Text("\(Int(channel.volume * 100))%")
                        .font(.system(size: 10, weight: channel.volume > 1.0 ? .bold : .regular, design: .monospaced))
                        .foregroundStyle(channel.volume > 1.0 ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                        .frame(width: 40, alignment: .trailing)
                }
                .opacity(channel.controlled ? 1 : 0.45)

                if channel.controlled {
                    LevelMeter(level: model.levels[channel.id] ?? 0)
                        .frame(height: 3)
                        .padding(.leading, 22).padding(.trailing, 34)
                }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 4)
    }

    @ViewBuilder private var appIcon: some View {
        if let icon = channel.process.icon {
            Image(nsImage: icon).resizable().frame(width: 26, height: 26)
        } else {
            Image(systemName: "app.dashed").resizable().frame(width: 22, height: 22)
                .foregroundStyle(.secondary)
        }
    }
}

/// Petit VU-mètre horizontal : montre le niveau audio capté par le tap.
struct LevelMeter: View {
    let level: Float   // 0...1

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.18))
                Capsule()
                    .fill(level > 0.85 ? Color.red : Color.green)
                    .frame(width: geo.size.width * CGFloat(min(max(level, 0), 1)))
                    .animation(.linear(duration: 0.06), value: level)
            }
        }
    }
}
