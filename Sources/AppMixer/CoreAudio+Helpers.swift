import CoreAudio
import AudioToolbox
import Foundation

/// Petites erreurs Core Audio lisibles.
struct CAError: LocalizedError {
    let status: OSStatus
    let context: String
    var errorDescription: String? {
        "Core Audio error \(status) (\(fourCC(status))) — \(context)"
    }
}

/// Convertit un OSStatus en code "four char" quand c'est imprimable (ex: 'who?', 'nope').
func fourCC(_ value: OSStatus) -> String {
    let n = UInt32(bitPattern: value)
    let bytes = [UInt8((n >> 24) & 0xFF), UInt8((n >> 16) & 0xFF),
                 UInt8((n >> 8) & 0xFF), UInt8(n & 0xFF)]
    if bytes.allSatisfy({ $0 >= 0x20 && $0 < 0x7F }) {
        return "'" + String(bytes: bytes, encoding: .ascii)! + "'"
    }
    return String(value)
}

extension AudioObjectID {
    static let system = AudioObjectID(kAudioObjectSystemObject)
    static let unknown = AudioObjectID(kAudioObjectUnknown)
    var isValid: Bool { self != .unknown }

    func hasProperty(_ selector: AudioObjectPropertySelector,
                     scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                     element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain) -> Bool {
        var addr = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
        return AudioObjectHasProperty(self, &addr)
    }

    /// Lit une valeur scalaire (type fixe) d'une propriété.
    func read<T>(_ selector: AudioObjectPropertySelector,
                 scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                 element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain,
                 default defaultValue: T) throws -> T {
        var addr = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
        var size = UInt32(MemoryLayout<T>.size)
        var value = defaultValue
        let status = AudioObjectGetPropertyData(self, &addr, 0, nil, &size, &value)
        guard status == noErr else { throw CAError(status: status, context: "read \(fourCC(OSStatus(bitPattern: selector)))") }
        return value
    }

    /// Lit un tableau de valeurs (ex: liste de devices / process).
    func readArray<T>(_ selector: AudioObjectPropertySelector,
                      scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                      element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain,
                      of type: T.Type = T.self) throws -> [T] {
        var addr = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
        var size: UInt32 = 0
        var status = AudioObjectGetPropertyDataSize(self, &addr, 0, nil, &size)
        guard status == noErr else { throw CAError(status: status, context: "size \(fourCC(OSStatus(bitPattern: selector)))") }
        let count = Int(size) / MemoryLayout<T>.stride
        guard count > 0 else { return [] }
        let raw = UnsafeMutableRawPointer.allocate(byteCount: Int(size),
                                                   alignment: MemoryLayout<T>.alignment)
        defer { raw.deallocate() }
        status = AudioObjectGetPropertyData(self, &addr, 0, nil, &size, raw)
        guard status == noErr else { throw CAError(status: status, context: "readArray \(fourCC(OSStatus(bitPattern: selector)))") }
        let typed = raw.bindMemory(to: T.self, capacity: count)
        return Array(UnsafeBufferPointer(start: typed, count: count))
    }

    /// Lit une propriété CFString (bundle id, nom de device...).
    func readString(_ selector: AudioObjectPropertySelector,
                    scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                    element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain) -> String? {
        var addr = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
        var size = UInt32(MemoryLayout<CFString?>.size)
        var cf: Unmanaged<CFString>?
        let status = AudioObjectGetPropertyData(self, &addr, 0, nil, &size, &cf)
        guard status == noErr, let cf else { return nil }
        return cf.takeRetainedValue() as String
    }
}
