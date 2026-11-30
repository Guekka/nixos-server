import unittest
from unittest.mock import call, patch

from keepassxc_workspace_watcher import (
    KEEPASSXC_APP_ID,
    WindowTracker,
    _move_to_focused_workspace,
)


def make_window(window_id, app_id=KEEPASSXC_APP_ID, is_floating=False):
    return {
        "id": window_id,
        "app_id": app_id,
        "is_floating": is_floating,
        "workspace_id": 4,
    }


class WindowTrackerTests(unittest.TestCase):
    def test_moves_only_new_floating_keepassxc_windows_once(self):
        tracker = WindowTracker()
        moved = []
        main_window = make_window(1)

        tracker.handle_event(
            {"WindowsChanged": {"windows": [main_window]}},
            moved.append,
        )
        tracker.handle_event(
            {"WindowOpenedOrChanged": {"window": main_window}},
            moved.append,
        )
        tracker.handle_event(
            {"WindowOpenedOrChanged": {"window": make_window(2)}},
            moved.append,
        )
        tracker.handle_event(
            {"WindowOpenedOrChanged": {"window": make_window(3, "other.app", True)}},
            moved.append,
        )

        tracker.handle_event(
            {"WindowOpenedOrChanged": {"window": make_window(4, None, True)}},
            moved.append,
        )
        popup = make_window(4, KEEPASSXC_APP_ID, True)
        tracker.handle_event(
            {"WindowOpenedOrChanged": {"window": popup}},
            moved.append,
        )
        tracker.handle_event(
            {"WindowOpenedOrChanged": {"window": popup}},
            moved.append,
        )

        self.assertEqual(moved, [popup])

    @patch("keepassxc_workspace_watcher._send_request")
    def test_moves_popup_to_the_current_focused_workspace(self, send_request):
        popup = make_window(34, KEEPASSXC_APP_ID, True)
        send_request.side_effect = [
            {"Workspaces": [{"id": 9, "is_focused": True}]},
            "Handled",
        ]

        _move_to_focused_workspace(popup)

        self.assertEqual(
            send_request.call_args_list,
            [
                call("Workspaces"),
                call(
                    {
                        "Action": {
                            "MoveWindowToWorkspace": {
                                "window_id": 34,
                                "reference": {"Id": 9},
                                "focus": True,
                            }
                        }
                    }
                ),
            ],
        )


if __name__ == "__main__":
    unittest.main()
