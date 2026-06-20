//
//  MIDIInputEngine.swift
//  pianofy
//
//  CoreMIDI wrapper that listens to every connected MIDI source and reports
//  note-on / note-off events. Callbacks fire on a CoreMIDI thread, so the
//  consumer (AppModel) hops to the main actor before touching UI state.
//

import CoreMIDI

final class MIDIInputEngine {
    private var client = MIDIClientRef()
    private var inputPort = MIDIPortRef()

    /// (note, velocity)
    var onNoteOn: ((Int, Int) -> Void)?
    var onNoteOff: ((Int) -> Void)?
    /// Number of currently connected input sources changed.
    var onSourcesChanged: ((Int) -> Void)?

    func start() {
        MIDIClientCreateWithBlock("PianofyClient" as CFString, &client) { [weak self] _ in
            // Setup changed (device plugged/unplugged) — reconnect everything.
            self?.connectAllSources()
        }

        MIDIInputPortCreateWithBlock(client, "PianofyInput" as CFString, &inputPort) { [weak self] packetList, _ in
            self?.handle(packetList)
        }

        connectAllSources()
    }

    var sourceCount: Int { MIDIGetNumberOfSources() }

    private func connectAllSources() {
        let count = MIDIGetNumberOfSources()
        for i in 0..<count {
            MIDIPortConnectSource(inputPort, MIDIGetSource(i), nil)
        }
        onSourcesChanged?(count)
    }

    private func handle(_ packetListPtr: UnsafePointer<MIDIPacketList>) {
        let packetList = packetListPtr.pointee
        var packet = packetList.packet
        for _ in 0..<packetList.numPackets {
            let length = Int(packet.length)
            let bytes = withUnsafeBytes(of: packet.data) { Array($0.prefix(length)) }
            parse(bytes)
            packet = MIDIPacketNext(&packet).pointee
        }
    }

    /// Parse a stream of MIDI 1.0 channel-voice messages (assumes 3-byte note messages).
    private func parse(_ bytes: [UInt8]) {
        var i = 0
        while i < bytes.count {
            let status = bytes[i] & 0xF0
            switch status {
            case 0x90 where i + 2 < bytes.count:  // Note On
                let note = Int(bytes[i + 1])
                let velocity = Int(bytes[i + 2])
                if velocity == 0 {
                    onNoteOff?(note)            // running-status note-off
                } else {
                    onNoteOn?(note, velocity)
                }
                i += 3
            case 0x80 where i + 2 < bytes.count:  // Note Off
                onNoteOff?(Int(bytes[i + 1]))
                i += 3
            default:
                i += 1
            }
        }
    }
}
