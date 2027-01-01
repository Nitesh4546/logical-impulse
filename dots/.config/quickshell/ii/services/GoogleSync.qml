pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.common.functions

/**
 * Centralized Google Calendar + Google Tasks sync service.
 * All errors stay within this service for Settings -> General -> Google Sync.
 */
Singleton {
    id: root

    property bool hasCredentials: false
    property bool authenticated: false
    property bool authorizing: false
    property string account: ""
    property string setupError: ""

    property bool calendarSyncing: false
    property string calendarLastError: ""
    property string calendarLastErrorTime: ""
    property string calendarLastSyncedAt: ""

    property bool tasksSyncing: false
    property string tasksLastError: ""
    property string tasksLastErrorTime: ""
    property string tasksLastSyncedAt: ""

    readonly property bool mainEnabled: Config.options?.googleSync?.enable ?? true
    readonly property bool calendarEnabled: Config.options?.googleSync?.calendar?.enable ?? true
    readonly property bool tasksEnabled: Config.options?.googleSync?.tasks?.enable ?? true
    readonly property bool canSyncCalendar: root.authenticated && root.mainEnabled && root.calendarEnabled
    readonly property bool canSyncTasks: root.authenticated && root.mainEnabled && root.tasksEnabled

    readonly property string pythonBin: {
        const configured = (Config.options?.googleSync?.pythonPath ?? "").trim();
        if (configured.length > 0) return FileUtils.trimFileProtocol(configured);
        const venv = Quickshell.env("LOGICAL_IMPULSE_VIRTUAL_ENV") || `${Directories.home}/.local/state/quickshell/.venv`;
        return `${FileUtils.trimFileProtocol(venv)}/bin/python`;
    }

    readonly property string scriptPath: {
        const configured = (Config.options?.googleSync?.scriptPath ?? "").trim();
        if (configured.length > 0) return FileUtils.trimFileProtocol(configured);
        return FileUtils.trimFileProtocol(Quickshell.shellPath("scripts/google/gsync.py"));
    }

    property var opQueue: []
    property var activeOp: null
    property var pendingStdin: null

    function formatNowTime() {
        const tf = Config.options?.time?.format ?? "hh:mm";
        return Qt.formatTime(new Date(), tf);
    }

    function _parseError(rawOut, rawErr) {
        const lines = (rawOut || "").split("\n");
        for (let i = lines.length - 1; i >= 0; i--) {
            const line = lines[i].trim();
            if (line.startsWith("ERROR:")) return line.slice(6).trim();
        }
        if (rawErr.length > 0) return rawErr;
        return rawOut.length > 0 ? rawOut : Translation.tr("Unknown error");
    }

    function _notifyError(title, msg) {
        const cleanMsg = (msg || "").trim();
        if (!cleanMsg) return;
        Quickshell.execDetached([
            "notify-send",
            "-a", "Google Sync",
            "-i", "dialog-error",
            title,
            cleanMsg
        ]);
    }

    function _setServiceError(service, msg) {
        const ts = root.formatNowTime();
        if (service === "calendar") {
            const changed = root.calendarLastError !== msg;
            root.calendarLastError = msg;
            root.calendarLastErrorTime = ts;
            if (changed) root._notifyError(Translation.tr("Google Calendar Sync Error"), msg);
        } else if (service === "tasks") {
            const changed = root.tasksLastError !== msg;
            root.tasksLastError = msg;
            root.tasksLastErrorTime = ts;
            if (changed) root._notifyError(Translation.tr("Google Tasks Sync Error"), msg);
        }
    }

    function _clearServiceError(service) {
        const ts = root.formatNowTime();
        if (service === "calendar") {
            root.calendarLastError = "";
            root.calendarLastErrorTime = "";
            root.calendarLastSyncedAt = ts;
        } else if (service === "tasks") {
            root.tasksLastError = "";
            root.tasksLastErrorTime = "";
            root.tasksLastSyncedAt = ts;
        }
    }

    Timer {
        id: autoSyncTimer
        interval: Math.max(1, Config.options?.googleSync?.intervalMinutes ?? 1) * 60 * 1000
        repeat: true
        running: root.authenticated && root.mainEnabled && !(GameMode.active && (Config.options?.gameMode?.pauseServices ?? true))
        onTriggered: {
            if (root.calendarEnabled) root.syncNow("calendar");
            if (root.tasksEnabled) root.syncNow("tasks");
        }
    }

    Process {
        id: gsyncProc
        stdout: StdioCollector {
            id: gsyncStdout
        }
        stderr: StdioCollector {
            id: gsyncStderr
        }
        onRunningChanged: {
            if (gsyncProc.running && root.pendingStdin !== null) {
                gsyncProc.write(root.pendingStdin);
                root.pendingStdin = null;
                gsyncProc.stdinEnabled = false;
            }
        }
        onExited: (exitCode) => {
            const op = root.activeOp;
            root.activeOp = null;
            const rawOut = (gsyncStdout.text || "").trim();
            const rawErr = (gsyncStderr.text || "").trim();

            let parsed = null;
            if (exitCode === 0 && rawOut.length > 0 && !rawOut.startsWith("ERROR:")) {
                try {
                    parsed = JSON.parse(rawOut);
                } catch (e) {
                    parsed = null;
                }
            }

            if (op) {
                if (op.op === "status") {
                    if (parsed) {
                        root.hasCredentials = !!parsed.hasCredentials;
                        root.authenticated = !!parsed.authenticated;
                        root.account = parsed.email || "";
                        if (root.authenticated && root.mainEnabled) {
                            if (root.calendarEnabled) root.syncNow("calendar");
                            if (root.tasksEnabled) root.syncNow("tasks");
                        }
                    }
                } else if (op.op === "setup") {
                    if (parsed && parsed.ok) {
                        root.hasCredentials = true;
                        root.setupError = "";
                        root.startAuth();
                    } else {
                        root.setupError = root._parseError(rawOut, rawErr);
                        root._notifyError(Translation.tr("Google Sync Setup Error"), root.setupError);
                    }
                } else if (op.op === "auth") {
                    root.authorizing = false;
                    if (op.cancelled) {
                        root.setupError = "";
                    } else if (parsed && parsed.ok) {
                        root.authenticated = true;
                        root.account = parsed.email || "";
                        root.setupError = "";
                        root.calendarLastError = "";
                        root.tasksLastError = "";
                        if (root.mainEnabled) {
                            if (root.calendarEnabled) root.syncNow("calendar");
                            if (root.tasksEnabled) root.syncNow("tasks");
                        }
                    } else {
                        root.setupError = root._parseError(rawOut, rawErr);
                        root._notifyError(Translation.tr("Google Sync Auth Error"), root.setupError);
                    }
                } else if (op.op === "account") {
                    if (parsed && parsed.email) {
                        root.account = parsed.email;
                    }
                } else if (op.op === "reset") {
                    root.hasCredentials = false;
                    root.authenticated = false;
                    root.authorizing = false;
                    root.account = "";
                    root.setupError = "";
                    root.calendarSyncing = false;
                    root.calendarLastError = "";
                    root.calendarLastErrorTime = "";
                    root.calendarLastSyncedAt = "";
                    root.tasksSyncing = false;
                    root.tasksLastError = "";
                    root.tasksLastErrorTime = "";
                    root.tasksLastSyncedAt = "";
                    CalendarService.clearSyncedEvents();
                    Todo.clearSyncedTasks();
                } else if (op.op === "cal-sync") {
                    root.calendarSyncing = false;
                    if (parsed && Array.isArray(parsed.events)) {
                        if (parsed.email) root.account = parsed.email;
                        CalendarService.applySyncedEvents(parsed.events);
                        root._clearServiceError("calendar");
                    } else {
                        root._setServiceError("calendar", root._parseError(rawOut, rawErr));
                    }
                } else if (op.op === "cal-add" || op.op === "cal-update") {
                    if (parsed && parsed.googleId) {
                        CalendarService.attachGoogleId(parsed.localId || op.localId, parsed.googleId);
                        root._clearServiceError("calendar");
                    } else {
                        root._setServiceError("calendar", root._parseError(rawOut, rawErr));
                    }
                } else if (op.op === "cal-delete") {
                    if (parsed) {
                        root._clearServiceError("calendar");
                    } else {
                        root._setServiceError("calendar", root._parseError(rawOut, rawErr));
                    }
                } else if (op.op === "tasks-sync") {
                    root.tasksSyncing = false;
                    if (parsed && Array.isArray(parsed.tasks)) {
                        if (parsed.email) root.account = parsed.email;
                        Todo.applySyncedTasks(parsed.tasks);
                        root._clearServiceError("tasks");
                    } else {
                        root._setServiceError("tasks", root._parseError(rawOut, rawErr));
                    }
                } else if (op.op === "tasks-add" || op.op === "tasks-update") {
                    if (parsed && parsed.googleId) {
                        Todo.attachGoogleId(parsed.localId || op.localId, parsed.googleId);
                        root._clearServiceError("tasks");
                    } else {
                        root._setServiceError("tasks", root._parseError(rawOut, rawErr));
                    }
                } else if (op.op === "tasks-delete") {
                    if (parsed) {
                        root._clearServiceError("tasks");
                    } else {
                        root._setServiceError("tasks", root._parseError(rawOut, rawErr));
                    }
                }
            }

            root.processNextOp();
        }
    }

    function enqueueOp(opObj) {
        let q = root.opQueue.slice(0);
        q.push(opObj);
        root.opQueue = q;
        if (!gsyncProc.running && !root.activeOp) {
            root.processNextOp();
        }
    }

    function processNextOp() {
        if (gsyncProc.running || root.activeOp || root.opQueue.length === 0) return;
        let q = root.opQueue.slice(0);
        let op = q.shift();
        root.opQueue = q;

        let cmd = [root.pythonBin, root.scriptPath];
        let stdinPayload = null;

        if (op.op === "status") {
            cmd.push("status");
        } else if (op.op === "setup") {
            cmd.push("setup-credentials", "--path", op.path);
        } else if (op.op === "auth") {
            root.authorizing = true;
            root.setupError = "";
            cmd.push("auth");
        } else if (op.op === "account") {
            cmd.push("account");
        } else if (op.op === "reset") {
            cmd.push("reset");
        } else if (op.op === "cal-sync") {
            root.calendarSyncing = true;
            cmd.push("cal-sync");
            stdinPayload = JSON.stringify(CalendarService.localEvents || []);
        } else if (op.op === "cal-add") {
            const ev = CalendarService.getEventById(op.localId) || op.payload;
            if (!ev) { root.processNextOp(); return; }
            cmd.push("cal-add");
            stdinPayload = JSON.stringify(ev);
        } else if (op.op === "cal-update") {
            const ev = CalendarService.getEventById(op.localId) || op.payload;
            if (!ev) { root.processNextOp(); return; }
            if (!ev.googleId) {
                op = Object.assign({}, op, { op: "cal-add" });
                cmd.push("cal-add");
            } else {
                cmd.push("cal-update", "--google-id", ev.googleId);
            }
            stdinPayload = JSON.stringify(ev);
        } else if (op.op === "cal-delete") {
            const gid = op.googleId || (CalendarService.getEventById(op.localId)?.googleId ?? "");
            if (!gid) { root.processNextOp(); return; }
            cmd.push("cal-delete", "--google-id", gid);
        } else if (op.op === "tasks-sync") {
            if (!Todo.isLoaded) {
                // Re-queue until Todo.json finishes loading so we never send an empty snapshot to Google Sync
                let deferred = root.opQueue.slice(0);
                deferred.push(op);
                root.opQueue = deferred;
                return;
            }
            root.tasksSyncing = true;
            cmd.push("tasks-sync");
            stdinPayload = JSON.stringify(Todo.list || []);
        } else if (op.op === "tasks-add") {
            const task = Todo.getTaskById(op.localId) || op.payload;
            if (!task) { root.processNextOp(); return; }
            cmd.push("tasks-add");
            stdinPayload = JSON.stringify(task);
        } else if (op.op === "tasks-update") {
            const task = Todo.getTaskById(op.localId) || op.payload;
            if (!task) { root.processNextOp(); return; }
            if (!task.googleId) {
                op = Object.assign({}, op, { op: "tasks-add" });
                cmd.push("tasks-add");
            } else {
                cmd.push("tasks-update", "--google-id", task.googleId);
            }
            stdinPayload = JSON.stringify(task);
        } else if (op.op === "tasks-delete") {
            const gid = op.googleId || (Todo.getTaskById(op.localId)?.googleId ?? "");
            if (!gid) { root.processNextOp(); return; }
            cmd.push("tasks-delete", "--google-id", gid);
        } else {
            root.processNextOp();
            return;
        }

        root.activeOp = op;
        root.pendingStdin = stdinPayload;
        gsyncProc.command = cmd;
        gsyncProc.stdinEnabled = (stdinPayload !== null);
        gsyncProc.running = true;
    }

    function refreshStatus() {
        root.enqueueOp({ op: "status" });
    }

    function submitCredentialsPath(path) {
        const trimmed = (path ?? "").trim();
        if (trimmed.length === 0) {
            root.setupError = Translation.tr("Please enter the path to credentials.json");
            return;
        }
        root.setupError = "";
        root.enqueueOp({ op: "setup", path: trimmed });
    }

    function startAuth() {
        if (root.authorizing) return;
        root.enqueueOp({ op: "auth" });
    }

    function load() {
        root.refreshStatus();
    }

    function cancelAuth() {
        if (!root.authorizing) return;
        if (root.activeOp && root.activeOp.op === "auth") {
            root.activeOp.cancelled = true;
            gsyncProc.running = false;
        }
        root.authorizing = false;
        root.setupError = "";
    }

    function syncNow(service) {
        if (!root.authenticated || !root.mainEnabled) return;
        if (service === "calendar") {
            if (!root.calendarEnabled || root.calendarSyncing) return;
            root.enqueueOp({ op: "cal-sync" });
        } else if (service === "tasks") {
            if (!root.tasksEnabled || root.tasksSyncing) return;
            root.enqueueOp({ op: "tasks-sync" });
        }
    }

    function enqueueCrudOp(service, action, localId, payload, googleId) {
        if (service === "calendar") {
            if (!root.canSyncCalendar) return;
            root.enqueueOp({ op: `cal-${action}`, localId: localId, payload: payload, googleId: googleId || "" });
        } else if (service === "tasks") {
            if (!root.canSyncTasks) return;
            root.enqueueOp({ op: `tasks-${action}`, localId: localId, payload: payload, googleId: googleId || "" });
        }
    }

    function reset() {
        root.opQueue = [];
        if (gsyncProc.running) {
            if (root.activeOp) root.activeOp.cancelled = true;
            gsyncProc.running = false;
        }
        root.activeOp = null;
        root.enqueueOp({ op: "reset" });
    }

    Connections {
        target: Todo
        function onIsLoadedChanged() {
            if (Todo.isLoaded && !gsyncProc.running && !root.activeOp && root.opQueue.length > 0) {
                root.processNextOp();
            }
        }
    }

    Component.onCompleted: {
        root.refreshStatus();
    }
}
