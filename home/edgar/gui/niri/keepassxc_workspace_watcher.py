"""Move newly opened floating KeePassXC windows to the focused Niri workspace."""

import json
import logging
import os
import socket


KEEPASSXC_APP_ID = "org.keepassxc.KeePassXC"


def _read_reply(reader):
    line = reader.readline()
    if not line:
        raise RuntimeError("Niri closed the IPC connection without a reply")

    reply = json.loads(line)
    if not isinstance(reply, dict):
        raise RuntimeError(f"Unexpected Niri IPC reply: {reply!r}")
    if "Err" in reply:
        raise RuntimeError(f"Niri IPC request failed: {reply['Err']}")
    if "Ok" not in reply:
        raise RuntimeError(f"Unexpected Niri IPC reply: {reply!r}")
    return reply["Ok"]


def _send_request(request):
    socket_path = os.environ.get("NIRI_SOCKET")
    if not socket_path:
        raise RuntimeError("NIRI_SOCKET is not set")

    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as connection:
        connection.connect(socket_path)
        with connection.makefile("r", encoding="utf-8") as reader:
            connection.sendall((json.dumps(request) + "\n").encode())
            return _read_reply(reader)


def _event_stream():
    socket_path = os.environ.get("NIRI_SOCKET")
    if not socket_path:
        raise RuntimeError("NIRI_SOCKET is not set")

    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as connection:
        connection.connect(socket_path)
        with connection.makefile("r", encoding="utf-8") as reader:
            connection.sendall((json.dumps("EventStream") + "\n").encode())
            _read_reply(reader)

            for line in reader:
                event = json.loads(line)
                if not isinstance(event, dict):
                    raise RuntimeError(f"Unexpected Niri event: {event!r}")
                yield event


def _focused_workspace_id():
    response = _send_request("Workspaces")
    if not isinstance(response, dict) or not isinstance(response.get("Workspaces"), list):
        raise RuntimeError(f"Unexpected Niri workspaces reply: {response!r}")

    focused = [
        workspace
        for workspace in response["Workspaces"]
        if isinstance(workspace, dict) and workspace.get("is_focused") is True
    ]
    if len(focused) != 1 or not isinstance(focused[0].get("id"), int):
        raise RuntimeError(f"Could not identify the focused Niri workspace: {focused!r}")
    return focused[0]["id"]


def _move_to_focused_workspace(window):
    window_id = window.get("id")
    if not isinstance(window_id, int):
        raise RuntimeError(f"Unexpected KeePassXC window ID: {window_id!r}")

    workspace_id = _focused_workspace_id()
    if window.get("workspace_id") == workspace_id:
        return

    _send_request(
        {
            "Action": {
                "MoveWindowToWorkspace": {
                    "window_id": window_id,
                    "reference": {"Id": workspace_id},
                    "focus": True,
                }
            }
        }
    )
    logging.info("Moved KeePassXC window %s to focused workspace %s", window_id, workspace_id)


class WindowTracker:
    def __init__(self):
        self.window_ids = set()
        self.pending_ids = set()
        self.initialized = False

    def handle_event(self, event, move_window):
        if "WindowsChanged" in event:
            windows = event["WindowsChanged"].get("windows")
            if not isinstance(windows, list):
                raise RuntimeError(f"Unexpected Niri windows event: {event!r}")

            current_windows = {
                window["id"]: window
                for window in windows
                if isinstance(window, dict) and isinstance(window.get("id"), int)
            }
            if not self.initialized:
                self.window_ids = set(current_windows)
                self.initialized = True
                return

            new_ids = set(current_windows) - self.window_ids
            self.window_ids = set(current_windows)
            self.pending_ids.intersection_update(self.window_ids)
            for window_id, window in current_windows.items():
                if window_id in new_ids:
                    self.pending_ids.add(window_id)
                if window_id in self.pending_ids:
                    self._handle_new_window(window, move_window)
            return

        if "WindowClosed" in event:
            window_id = event["WindowClosed"].get("id")
            self.window_ids.discard(window_id)
            self.pending_ids.discard(window_id)
            return

        if "WindowOpenedOrChanged" not in event or not self.initialized:
            return

        window = event["WindowOpenedOrChanged"].get("window")
        if not isinstance(window, dict) or not isinstance(window.get("id"), int):
            raise RuntimeError(f"Unexpected Niri window event: {event!r}")

        window_id = window["id"]
        if window_id not in self.window_ids:
            self.window_ids.add(window_id)
            self.pending_ids.add(window_id)
        if window_id in self.pending_ids:
            self._handle_new_window(window, move_window)

    def _handle_new_window(self, window, move_window):
        app_id = window.get("app_id")
        if app_id is None:
            return

        window_id = window["id"]
        if app_id == KEEPASSXC_APP_ID and window.get("is_floating") is True:
            move_window(window)
        self.pending_ids.discard(window_id)


def main():
    logging.basicConfig(level=logging.INFO, format="%(levelname)s: %(message)s")
    tracker = WindowTracker()
    for event in _event_stream():
        try:
            tracker.handle_event(event, _move_to_focused_workspace)
        except (OSError, RuntimeError, ValueError) as error:
            logging.error("Could not place KeePassXC window on the focused workspace: %s", error)

    raise RuntimeError("Niri event stream closed unexpectedly")


if __name__ == "__main__":
    main()
