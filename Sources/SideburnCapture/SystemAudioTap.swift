import CoreAudio
import Foundation

/// Reads a stereo mix of everything the Mac plays, while it keeps playing normally.
///
/// The private aggregate device contains only the tap. Adding the output device
/// would also expose the microphone of headsets that combine both.
final class SystemAudioTap {
    let format: AudioStreamBasicDescription
    let tapID: AudioObjectID
    private let uuid: UUID
    private var deviceID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?

    init() throws {
        let description = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
        description.name = "Sideburn"
        description.isPrivate = true
        description.muteBehavior = .unmuted
        uuid = description.uuid

        var tapID = AudioObjectID(kAudioObjectUnknown)
        try check(AudioHardwareCreateProcessTap(description, &tapID), "listen to the Mac's audio")
        self.tapID = tapID
        do {
            format = try tapID.read(
                kAudioTapPropertyFormat, initial: AudioStreamBasicDescription(), action: "read the audio format")
        } catch {
            AudioHardwareDestroyProcessTap(tapID)
            throw error
        }
        let isInterleavedFloatStereo =
            format.mFormatID == kAudioFormatLinearPCM
            && format.mFormatFlags & kAudioFormatFlagIsFloat != 0
            && format.mFormatFlags & kAudioFormatFlagIsNonInterleaved == 0
            && format.mBytesPerFrame == UInt32(MemoryLayout<Float>.size * StereoRing.channels)
        guard isInterleavedFloatStereo else {
            AudioHardwareDestroyProcessTap(tapID)
            throw CaptureError(description: "The Mac is offering audio in an unexpected format")
        }
    }

    /// `handler` runs on Core Audio's real-time thread.
    func start(handler: @escaping (UnsafePointer<AudioBufferList>, AudioTimeStamp) -> Void) throws {
        let aggregate: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Sideburn",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: uuid.uuidString]],
        ]
        try check(
            AudioHardwareCreateAggregateDevice(aggregate as CFDictionary, &deviceID),
            "prepare the recording device")
        try check(
            AudioDeviceCreateIOProcIDWithBlock(&procID, deviceID, nil) { _, input, time, _, _ in
                handler(input, time.pointee)
            },
            "connect the recorder")
        try check(AudioDeviceStart(deviceID, procID), "start recording")
    }

    func stop() {
        if let procID {
            AudioDeviceStop(deviceID, procID)
            AudioDeviceDestroyIOProcID(deviceID, procID)
            self.procID = nil
        }
        if deviceID != kAudioObjectUnknown {
            AudioHardwareDestroyAggregateDevice(deviceID)
            deviceID = AudioObjectID(kAudioObjectUnknown)
        }
    }

    deinit {
        stop()
        AudioHardwareDestroyProcessTap(tapID)
    }
}
