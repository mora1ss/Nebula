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
    property bool capsLockState: false
    readonly property bool capsLockOn: capsLockState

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
        }
        capsLockState = false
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

    Process {
        id: capsLockProc
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    const keyboards = data.keyboards ?? [];
                    const main = keyboards.find(kb => kb.main === true);
                    root.capsLockState = main?.capsLock === true;
                } catch (e) {
                    // Keep previous state on transient read/parse errors.
                }
            }
        }
    }

    Timer {
        interval: 400
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!capsLockProc.running)
                capsLockProc.running = true;
        }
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
