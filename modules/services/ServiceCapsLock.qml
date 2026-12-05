pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool capsLock: false
    property bool ready: false
    property string ledPath: ""

    Process {
        id: discover
        command: ["sh", "-c", "ls -1 /sys/class/leds/*capslock*/brightness 2>/dev/null | head -1"]
        stdout: SplitParser {
            onRead: line => {
                const p = line.trim()
                if (p !== "")
                    root.ledPath = p
            }
        }
        onExited: {
            if (root.ledPath !== "") {
                reader.command = ["cat", root.ledPath]
                reader.running = true
                pollTimer.start()
            }
        }
    }

    Timer {
        id: pollTimer
        interval: 200
        repeat: true
        onTriggered: {
            if (root.ledPath !== "" && !reader.running)
                reader.running = true
        }
    }

    Process {
        id: reader
        command: ["cat", "/dev/null"]
        stdout: SplitParser {
            onRead: line => {
                const v = line.trim() === "1"
                if (!root.ready) {
                    root.capsLock = v
                    root.ready = true
                    return
                }
                if (root.capsLock !== v)
                    root.capsLock = v
            }
        }
    }

    Component.onCompleted: discover.running = true
}
