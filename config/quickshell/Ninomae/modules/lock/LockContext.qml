import qs
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam

Scope {
    id: root
    enum ActionEnum { Unlock, Poweroff, Reboot }
    signal shouldReFocus()
    signal unlocked(targetAction: var)

    property string currentText: ""
    property bool unlockInProgress: false
    property bool showFailure: false
    property bool fingerprintsConfigured: false
    property var targetAction: LockContext.ActionEnum.Unlock

    // Ambient clock state (Veil prototype)
    property bool active: false
    property bool clockAwake: false
    property int failedAttempts: 0
    property bool capsLockOn: false

    function wakeClock() {
        root.clockAwake = true
        clockIdle.restart()
    }
    function pokeClock() {
        if (root.clockAwake) clockIdle.restart()
    }

    Timer {
        id: clockIdle
        interval: 20000
        onTriggered: {
            if (root.currentText === "" && !root.unlockInProgress)
                root.clockAwake = false
            else
                clockIdle.restart()
        }
    }

    onActiveChanged: {
        if (active) {
            failedAttempts = 0
            showFailure = false
            currentText = ""
            clockAwake = false
            capsLockOn = false
        } else {
            capsLockOn = false
        }
    }

    function resetTargetAction() { root.targetAction = LockContext.ActionEnum.Unlock; }
    function clearText() { root.currentText = ""; }
    function resetClearTimer() { passwordClearTimer.restart(); }
    function reset() {
        root.resetTargetAction();
        root.clearText();
        root.unlockInProgress = false;
        root.clockAwake = false;
    }

    Timer {
        id: passwordClearTimer
        interval: 10000
        onTriggered: root.reset()
    }

    onCurrentTextChanged: {
        if (currentText.length > 0) {
            showFailure = false;
            GlobalStates.screenUnlockFailed = false;
        }
        GlobalStates.screenLockContainsCharacters = currentText.length > 0;
        passwordClearTimer.restart();
        pokeClock();
    }

    // Caps lock watcher (same pattern as Nebula)
    Process {
        id: capsWatcher
        running: root.active
        command: ["bash", "-c",
            "prev=x; while :; do s=0; " +
            "for f in /sys/class/leds/*::capslock/brightness; do " +
            "[ -r \"$f\" ] || continue; read -r v < \"$f\"; " +
            "[ \"$v\" != 0 ] && s=1; done; " +
            "if [ \"$s\" != \"$prev\" ]; then echo \"$s\"; prev=$s; fi; " +
            "sleep 0.4; done"]
        stdout: SplitParser { onRead: data => root.capsLockOn = data.trim() === "1" }
    }

    function tryUnlock() {
        root.unlockInProgress = true;
        pam.start();
    }
    function tryFingerUnlock() {
        if (root.fingerprintsConfigured) fingerPam.start();
    }
    function stopFingerPam() { fingerPam.abort(); }

    Process {
        running: true
        command: ["sh", "-c", 'command -v fprintd-list >/dev/null || exit 127; exec fprintd-list "$1"', "fprint-check", Quickshell.env("USER")]
        stdout: StdioCollector {
            id: fingerprintOutputCollector
            onStreamFinished: {
                root.fingerprintsConfigured = fingerprintOutputCollector.text.includes("Fingerprints for user");
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0 && exitCode !== 127) {
                console.warn("fprintd-list command exited with error:", exitCode, exitStatus);
                root.fingerprintsConfigured = false;
            } else if (exitCode === 127) {
                root.fingerprintsConfigured = false;
            }
        }
    }

    PamContext {
        id: pam
        onPamMessage: {
            if (this.responseRequired) this.respond(root.currentText);
        }
        onCompleted: result => {
            if (result == PamResult.Success) {
                root.unlocked(root.targetAction);
                stopFingerPam();
            } else {
                root.clearText();
                root.unlockInProgress = false;
                GlobalStates.screenUnlockFailed = true;
                root.showFailure = true;
                root.failedAttempts++;
            }
        }
    }

    PamContext {
        id: fingerPam
        configDirectory: "pam"
        config: "fprintd.conf"
        onCompleted: result => {
            if (result == PamResult.Success) {
                root.unlocked(root.targetAction);
                stopFingerPam();
            } else if (result == PamResult.Error) {
                tryFingerUnlock()
            }
        }
    }
}
