import CoreAudio
import AudioToolbox
import Foundation

/// Un périphérique de sortie matériel (haut-parleurs, casque, etc.).
struct OutputDevice: Identifiable, Hashable {
    let id: AudioObjectID
    let name: String
    let uid: String
}

enum OutputDevices {
    static func all() -> [OutputDevice] {
        let ids = (try? AudioObjectID.system.readArray(kAudioHardwarePropertyDevices, of: AudioObjectID.self)) ?? []
        return ids.compactMap { id -> OutputDevice? in
            // Garder uniquement les devices qui ont des canaux de sortie.
            var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreamConfiguration,
                                                  mScope: kAudioObjectPropertyScopeOutput,
                                                  mElement: kAudioObjectPropertyElementMain)
            var size: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(id, &addr, 0, nil, &size) == noErr, size > 0 else { return nil }
            let bufPtr = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: 16)
            defer { bufPtr.deallocate() }
            guard AudioObjectGetPropertyData(id, &addr, 0, nil, &size, bufPtr) == noErr else { return nil }
            let list = bufPtr.assumingMemoryBound(to: AudioBufferList.self)
            let buffers = UnsafeMutableAudioBufferListPointer(list)
            let channels = buffers.reduce(0) { $0 + Int($1.mNumberChannels) }
            guard channels > 0 else { return nil }

            let name = id.readString(kAudioObjectPropertyName) ?? "Sortie \(id)"
            guard let uid = id.readString(kAudioDevicePropertyDeviceUID) else { return nil }
            // Exclure nos propres devices virtuels.
            guard !uid.contains("com.appmixer") else { return nil }
            return OutputDevice(id: id, name: name, uid: uid)
        }
    }

    static func systemDefault() -> OutputDevice? {
        guard let id = try? AudioObjectID.system.read(kAudioHardwarePropertyDefaultOutputDevice,
                                                      default: AudioObjectID.unknown),
              id.isValid else { return nil }
        let name = id.readString(kAudioObjectPropertyName) ?? "Sortie par défaut"
        let uid = id.readString(kAudioDevicePropertyDeviceUID) ?? ""
        return OutputDevice(id: id, name: name, uid: uid)
    }
}
