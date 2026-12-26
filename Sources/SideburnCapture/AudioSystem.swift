import CoreAudio
import Foundation

/// What the Mac is playing through, and which apps are playing.
enum AudioSystem {
    static func outputDevice() throws -> (id: AudioObjectID, name: String) {
        let device = try AudioObjectID.system.read(
            kAudioHardwarePropertyDefaultOutputDevice,
            initial: AudioObjectID(kAudioObjectUnknown),
            action: "find the current output device")
        return (device, device.readString(kAudioObjectPropertyName) ?? "unknown device")
    }

    static func sampleRate(of device: AudioObjectID) throws -> Double {
        try device.read(
            kAudioDevicePropertyNominalSampleRate, initial: Double(0), action: "read the output sample rate")
    }

    static func appsPlayingAudio() -> [String] {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        return AudioObjectID.system.readObjectIDs(kAudioHardwarePropertyProcessObjectList).compactMap { process in
            let isPlaying = try? process.read(
                kAudioProcessPropertyIsRunningOutput, initial: UInt32(0), action: "read app activity")
            let pid = try? process.read(kAudioProcessPropertyPID, initial: pid_t(0), action: "read app")
            guard isPlaying == 1, let pid, pid != ownPID else { return nil }
            let bundleID = process.readString(kAudioProcessPropertyBundleID) ?? ""
            return bundleID.isEmpty ? "process \(pid)" : bundleID
        }
    }
}
