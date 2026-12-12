{
  lib,
  inputs,
  pkgs,
  config,
  ...
}:
with config.lib.stylix.colors; let
  waylandCommands = import ../wayland-wm/commands.nix {inherit config lib pkgs;};

  keepassxcWorkspaceWatcher = pkgs.writeShellApplication {
    name = "niri-keepassxc-workspace-watcher";
    runtimeInputs = [pkgs.jq pkgs.unstable.niri];
    text = ''
      set -euo pipefail
      # Inspired by BennetLe/system's KeePassXC dialog-follow approach.
      declare -A handled=()
      niri msg -j event-stream | jq --unbuffered -r '
        .WindowOpenedOrChanged.window // empty
        | select(
            .app_id == "org.keepassxc.KeePassXC"
            and .id != null
            and (
              .title == "Unlock Database - KeePassXC"
              or .title == "KeePassXC - Passkey credentials"
            )
          )
        | "\(.id) \(.workspace_id)"
      ' | while read -r id ws_id; do
        [[ ''${handled[$id]+yes} ]] && continue
        handled[$id]=1

        workspaces=$(niri msg -j workspaces)
        read -r focused_id idx output < <(
          jq -r '([.[] | select(.is_focused)][0] // {}) | [.id // "", .idx // "", .output // ""] | @tsv' <<<"$workspaces"
        )
        [[ -z $focused_id || $ws_id == "$focused_id" ]] && { niri msg action focus-window --id "$id"; continue; }
        window_output=$(jq -r --argjson id "$ws_id" '.[] | select(.id == $id) | .output' <<<"$workspaces")
        if [[ $window_output == "$output" ]]; then
          niri msg action move-window-to-workspace --window-id "$id" --focus false "$idx"
        else
          niri msg action move-window-to-monitor --id "$id" "$output"
        fi
        niri msg action focus-window --id "$id"
      done
    '';
  };

  nirimon = pkgs.unstable.nirimon;

  default-background = base00;
  default-foreground = base05;
  light-foreground = base06;
  light-background = base07;

  binds = {
    suffixes,
    prefixes,
    substitutions ? {},
  }: let
    replacer = lib.replaceStrings (lib.attrNames substitutions) (lib.attrValues substitutions);
    format = prefix: suffix: let
      actual-suffix =
        if lib.isList suffix.action
        then {
          action = lib.head suffix.action;
          args = lib.tail suffix.action;
        }
        else {
          inherit (suffix) action;
          args = [];
        };

      action = replacer "${prefix.action}-${actual-suffix.action}";
    in {
      name = "${prefix.key}+${suffix.key}";
      value.action.${action} = actual-suffix.args;
    };
    pairs = attrs: fn:
      lib.concatMap (
        key:
          fn {
            inherit key;
            action = attrs.${key};
          }
      ) (lib.attrNames attrs);
  in
    lib.listToAttrs (pairs prefixes (prefix: pairs suffixes (suffix: [(format prefix suffix)])));

  azerty = {
    "1" = "ampersand";
    "2" = "eacute";
    "3" = "quotedbl";
    "4" = "apostrophe";
    "5" = "parenleft";
    "6" = "minus";
    "7" = "egrave";
    "8" = "underscore";
    "9" = "ccedilla";
    "0" = "agrave";
  };

  toAzerty = n: set:
    if (builtins.elem n (lib.attrNames set))
    then set.${n}
    else n;
  killall = "${pkgs.killall}/bin/killall";

  swaync-client = "${pkgs.swaynotificationcenter}/bin/swaync-client";
in {
  imports = [
    inputs.niri.homeModules.stylix
    ./albert.nix
    ../wayland-wm
    ./tty-init.nix
    ./ydotool.nix
  ];

  home.packages = [nirimon];
  programs.niri.package = pkgs.unstable.niri;
  # Home Manager writes a local niri.service for these overrides, shadowing the
  # unit shipped by the Niri package. Keep its session ordering and readiness.
  systemd.user.services.niri = {
    Unit = {
      Description = "A scrollable-tiling Wayland compositor";
      # Keep the active compositor running through Home Manager switches.
      X-SwitchMethod = "keep-old";
      BindsTo = ["graphical-session.target"];
      Before = ["graphical-session.target" "xdg-desktop-autostart.target"];
      Wants = ["graphical-session-pre.target" "xdg-desktop-autostart.target"];
      After = ["graphical-session-pre.target"];
    };
    Service = {
      Slice = "session.slice";
      Type = "notify";
      ExecStart = lib.mkForce "${lib.getExe config.programs.niri.package} --session";
    };
  };
  programs.niri.settings = {
    input = {
      keyboard = {
        xkb.layout = "fr,fr";
        numlock = true;
      };
      focus-follows-mouse.enable = true;
      warp-mouse-to-focus.enable = true;
    };

    screenshot.path = "~/Pictures/Screenshots/%Y-%m-%dT%H:%M:%S.png";
    cursor.hide-when-typing = true;
    binds = with config.lib.niri.actions; let
      sh = spawn "sh" "-c";
    in
      lib.attrsets.mergeAttrsList [
        {
          # Apps
          "Mod+Return".action = spawn waylandCommands.terminal;
          "Mod+Shift+M".action = spawn waylandCommands.terminal (lib.getExe nirimon);
          "Mod+D".action = sh waylandCommands.albertToggle;
          "Mod+X".action = sh "${killall} -SIGUSR1 .waybar-wrapped";
          "Mod+C".action = sh waylandCommands.clipboardHistory;
          "Mod+W".action = sh "${swaync-client} -t";
          "Mod+B".action = sh waylandCommands.browser;
          "Mod+Shift+T".action = sh waylandCommands.darkmanToggle;
          "Mod+Backspace".action = spawn waylandCommands.lock;
        }
        {
          # Functions
          "XF86AudioPlay".action = sh waylandCommands.media.playPause;
          "XF86AudioRaiseVolume".action = sh waylandCommands.audio.volumeUp;
          "XF86AudioLowerVolume".action = sh waylandCommands.audio.volumeDown;
          "XF86AudioMute".action = sh waylandCommands.audio.muteSink;

          "XF86MonBrightnessUp".action = sh waylandCommands.brightness.up;
          "XF86MonBrightnessDown".action = sh waylandCommands.brightness.down;

          "Print".action.screenshot = [];
          "Mod+Print".action.screenshot-window = [];
          "Alt+Print".action.screenshot-window = [];
        }
        {
          # Other
          "Mod+colon".action = show-hotkey-overlay;
          "Mod+Shift+Q".action = close-window;
        }
        # Window binds
        (binds {
          suffixes = {
            "Left" = "column-left";
            "Down" = "window-down";
            "Up" = "window-up";
            "Right" = "column-right";
            "H" = "column-left";
            "J" = "window-down";
            "K" = "window-up";
            "L" = "column-right";
          };

          prefixes = {
            "Mod" = "focus";
            "Mod+Shift" = "move";
            "Mod+Alt" = "focus-monitor";
            "Mod+Shift+Alt" = "move-window-to-monitor";
          };
          substitutions = {
            "monitor-column" = "monitor";
            "monitor-window" = "monitor";
          };
        })
        {
          "Mod+V".action = switch-focus-between-floating-and-tiling;
          "Mod+Shift+V".action = toggle-window-floating;
        }
        (binds {
          suffixes = {
            "Home" = "first";
            "End" = "last";
          };
          prefixes = {
            "Mod" = "focus-column";
            "Mod+Shift" = "move-column-to";
          };
        })
        (binds {
          suffixes = {
            "U" = "workspace-down";
            "Page_Down" = "workspace-down";
            "WheelScrollDown" = "workspace-down";
            "I" = "workspace-up";
            "WheelScrollUp" = "workspace-up";
            "Page_Up" = "workspace-up";
          };
          prefixes = {
            "Mod" = "focus";
            "Mod+Ctrl" = "move-window-to";
            "Mod+Shift" = "move";
          };
        })
        (binds {
          suffixes = builtins.listToAttrs (
            map (n: {
              name = toString (toAzerty (toString n) azerty);
              value = [
                "workspace"
                n
              ];
            }) (lib.range 1 9)
          );
          prefixes = {
            "Mod" = "focus";
            "Mod+Shift" = "move-window-to";
          };
        })
        {
          # Move columns
          "Mod+Comma".action = consume-window-into-column;
          "Mod+semicolon".action = expel-window-from-column;
          "Mod+Space".action = toggle-column-tabbed-display;
          "Mod+Shift+C".action = center-column;

          # Resize columns
          "Mod+R".action = switch-preset-column-width;
          "Mod+Shift+R".action = switch-preset-window-height;
          "Mod+Ctrl+R".action = reset-window-height;
          "Mod+Ctrl+F".action = expand-column-to-available-width;
          "Mod+F".action = maximize-column;
          "Mod+Shift+F".action = fullscreen-window;

          "Mod+KP_Subtract".action = set-column-width "-10%";
          "Mod+KP_Add".action = set-column-width "+10%";
          "Mod+Shift+KP_Subtract".action = set-window-height "-10%";
          "Mod+Shift+KP_Add".action = set-window-height "+10%";

          "Mod+A".action = toggle-overview;
          "Mod+Shift+Escape".action = toggle-keyboard-shortcuts-inhibit;
          "Mod+Shift+E".action = quit;
          "Mod+Shift+P".action = power-off-monitors;

          "Mod+Shift+Ctrl+T".action = toggle-debug-tint;
        }
      ];
    layout = {
      gaps = 4;
      struts = {
        top = -8; # removes gap
        bottom = -8;
        left = 20;
        right = 20;
      };
      always-center-single-column = true;
      center-focused-column = "on-overflow";
      empty-workspace-above-first = false;
      background-color = "#000000";

      preset-column-widths = [
        {proportion = 1.0 / 3.0;}
        {proportion = 1.0 / 2.0;}
        {proportion = 2.0 / 3.0;}
      ];
      default-column-width = {
        proportion = 1.0 / 2.0;
      };
      border = {
        enable = true;
        width = 6;
        active = {
          gradient = {
            from = default-foreground;
            to = light-foreground;
            angle = 45;
            relative-to = "workspace-view";
          };
        };
        inactive = {
          gradient = {
            from = default-background;
            to = light-background;
            angle = 45;
            relative-to = "workspace-view";
          };
        };
      };

      tab-indicator = {
        position = "top";
        gaps-between-tabs = 10;
        place-within-column = true;
      };
    };
    overview = {
      backdrop-color = "#000000";
    };
    outputs = builtins.listToAttrs (
      map (m: {
        inherit (m) name;
        value = with m; {
          enable = enabled;
          layout.background-color = "#000000";
          mode = {
            inherit width;
            inherit height;
            refresh = refreshRate;
          };
          variable-refresh-rate =
            if vrr
            then "on-demand"
            else false;
          position = {
            inherit x;
            inherit y;
          };
          inherit scale;
        };
      })
      config.monitors
    );

    window-rules = let
      albert-matcher = {title = "Albert";};
      beeper-matcher = {title = "Beeper";};
    in [
      {
        matches = [];
        geometry-corner-radius = {
          bottom-left = 12.0;
          bottom-right = 12.0;
          top-left = 12.0;
          top-right = 12.0;
        };
        clip-to-geometry = true;
      }
      {
        matches = [
          albert-matcher
        ];
        border.enable = false;
      }
      {
        matches = [
          beeper-matcher
        ];
        open-on-workspace = "utils";
      }
    ];

    workspaces =
      {
        utils = {};
      }
      // builtins.listToAttrs (
        map
        (monitor: {
          name = monitor.workspace;
          value.open-on-output = monitor.name;
        })
        (lib.filter (monitor: monitor.workspace != null) config.monitors)
      );

    environment = {
      DISPLAY = ":0";
      NIXOS_OZONE_WL = "1";
    };

    xwayland-satellite.path = lib.getExe pkgs.unstable.xwayland-satellite;

    spawn-at-startup = let
      withCommand = command-to-run: {
        command = [
          command-to-run
        ];
      };
    in [
      (withCommand (lib.getExe keepassxcWorkspaceWatcher))
      (withCommand (lib.getExe config.services.albert.package))
      (withCommand (lib.getExe pkgs.keepassxc))
      (withCommand config.home.sessionVariables.BEEPER_LINKS_LAUNCHER)
      (withCommand (lib.getExe pkgs.xwayland-satellite))
      (withCommand (lib.getExe pkgs.waybar))
    ];
  };

  xdg.portal = {
    enable = true;
    config.common.default = ["gtk" "gnome"];
    extraPortals = [
      pkgs.xdg-desktop-portal-gnome
      pkgs.xdg-desktop-portal-gtk
    ];
  };
}
