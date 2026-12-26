import CoreAudio
import Foundation

/// Calls back when a Core Audio property changes, for as long as it is retained.
final class PropertyListener {
    private let object: AudioObjectID
    private let queue: DispatchQueue
    private var address: AudioObjectPropertyAddress
    private let block: AudioObjectPropertyListenerBlock

    init(
        object: AudioObjectID, selector: AudioObjectPropertySelector, queue: DispatchQueue,
        onChange: @escaping () -> Void
    ) throws {
        self.object = object
        self.queue = queue
        address = .global(selector)
        block = { _, _ in onChange() }
        try check(AudioObjectAddPropertyListenerBlock(object, &address, queue, block), "watch for audio changes")
    }

    deinit { AudioObjectRemovePropertyListenerBlock(object, &address, queue, block) }
}
