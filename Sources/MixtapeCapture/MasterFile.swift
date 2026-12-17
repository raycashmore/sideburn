import AudioToolbox
import Foundation

/// The lossless master: 32-bit float stereo in a CAF container, which stays
/// readable if the recorder dies before closing it.
final class MasterFile {
    let sampleRate: Double
    private(set) var framesWritten: Int64 = 0
    private var file: ExtAudioFileRef?

    init(url: URL, sampleRate: Double) throws {
        self.sampleRate = sampleRate
        var format = AudioStreamBasicDescription(
            mSampleRate: sampleRate,
            mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked,
            mBytesPerPacket: 8, mFramesPerPacket: 1, mBytesPerFrame: 8,
            mChannelsPerFrame: 2, mBitsPerChannel: 32, mReserved: 0)
        // No erase flag: an existing recording must never be overwritten.
        try check(
            ExtAudioFileCreateWithURL(url as CFURL, kAudioFileCAFType, &format, nil, 0, &file),
            "create \(url.lastPathComponent)")
    }

    /// Audio arriving at another sample rate is converted to the master's rate.
    func accept(_ format: AudioStreamBasicDescription) throws {
        guard let file else { return }
        var format = format
        try check(
            ExtAudioFileSetProperty(
                file, kExtAudioFileProperty_ClientDataFormat,
                UInt32(MemoryLayout<AudioStreamBasicDescription>.size), &format),
            "match the audio format")
    }

    func write(_ samples: UnsafeMutableBufferPointer<Float>) throws {
        guard let file else { return }
        let channels = StereoRing.channels
        var buffers = AudioBufferList(
            mNumberBuffers: 1,
            mBuffers: AudioBuffer(
                mNumberChannels: UInt32(channels),
                mDataByteSize: UInt32(samples.count * MemoryLayout<Float>.size),
                mData: samples.baseAddress))
        try check(ExtAudioFileWrite(file, UInt32(samples.count / channels), &buffers), "save audio")
        try check(ExtAudioFileTell(file, &framesWritten), "read the recording length")
    }

    func close() throws {
        guard let file else { return }
        self.file = nil
        try check(ExtAudioFileDispose(file), "finish the recording")
    }
}
