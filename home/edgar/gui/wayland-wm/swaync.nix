{
  config,
  pkgs,
  ...
}:
with config.lib.stylix.colors; let
  background = "#" + base00;
  cardBackground = "#" + base01;
  selBackground = "#" + base02;
  text = "#" + base05;
  disabledText = "#" + base04;
  urgent = "#" + base08;
  border = "#" + base03;
  accent = "#" + base0D;
in {
  services.swaync = {
    enable = true;
    settings = {
      "positionX" = "right";
      "positionY" = "top";
      "layer" = "overlay";
      "control-center-layer" = "top";
      "layer-shell" = true;
      "cssPriority" = "user";
      "control-center-margin-top" = 10;
      "control-center-margin-bottom" = 10;
      "control-center-margin-right" = 10;
      "control-center-margin-left" = 10;
      "notification-2fa-action" = true;
      "notification-inline-replies" = true;
      "notification-icon-size" = 48;
      "notification-body-image-height" = 100;
      "notification-body-image-width" = 200;
      "timeout" = 10;
      "timeout-low" = 5;
      "timeout-critical" = 0;
      "text-empty" = "No Notifications";
      "fit-to-screen" = true;
      "relative-timestamps" = true;
      "control-center-width" = 440;
      "control-center-height" = 620;
      "notification-window-width" = 420;
      "keyboard-shortcuts" = true;
      "image-visibility" = "when-available";
      "transition-time" = 200;
      "hide-on-clear" = true;
      "hide-on-action" = true;
      "script-fail-notify" = true;

      "notification-visibility" = {
        "sonixd" = {
          "state" = "muted";
          "urgency" = "Low";
          "app-name" = "Sonixd";
        };
      };
      "widgets" = [
        /*
          "inhibitors",
        "dnd",
         "volume",
        "buttons-grid",
        */
        "title"
        "notifications"
      ];
      "widget-config" = {
        "inhibitors" = {
          "text" = "Inhibitors";
          "button-text" = "Clear All";
          "clear-all-button" = true;
        };
        "title" = {
          "text" = "Notifications";
          "clear-all-button" = true;
          "button-text" = "󰆴 Clear All";
        };
        "dnd" = {
          "text" = "";
        };
        "volume" = {
          "show-per-app" = true;
          "show-per-app-label" = true;
        };
        "buttons-grid" = {
          "actions" = [
            {
              "label" = "󰌾";
              "command" = "${pkgs.swaylock-effects}/bin/swaylock";
            }
            {
              "label" = "󰍃";
              "command" = "${pkgs.wlogout}/bin/wlogout";
            }
            {
              "label" = "󰕾";
              "command" = "${pkgs.ponymix}/bin/ponymix toggle";
            }
            {
              "label" = "󰖩";
              "command" = "${pkgs.alacritty}/bin/alacritty -e ${pkgs.networkmanager}/bin/nmtui";
            }
            {
              "label" = "󰂯";
              "command" = "${pkgs.blueman}/bin/blueman-manager";
            }
          ];
        };
      };
    };
    style = ''
      @define-color noti-border-color ${border};
      @define-color noti-bg ${cardBackground};
      @define-color noti-bg-darker ${background};
      @define-color noti-bg-hover ${selBackground};
      @define-color noti-bg-focus ${selBackground};
      @define-color noti-bg-alt ${selBackground};
      @define-color noti-close-bg ${cardBackground};
      @define-color noti-close-bg-hover ${selBackground};
      @define-color noti-accent ${accent};

      @define-color text-color ${text};
      @define-color text-color-disabled ${disabledText};

      @define-color bg-selected ${selBackground};

      .notification-row {
        outline: none;
        background: transparent;
      }

      .notification-row:focus,
      .notification-row:hover {
        background: transparent;
      }

      .notification-row .notification-background {
        background: transparent;
        box-shadow: none;
      }

      .notification-row .notification-background .notification {
        background: @noti-bg;
        border: 1px solid @noti-border-color;
        border-radius: 12px;
        box-shadow: none;
        margin: 6px 12px;
        padding: 0;
      }

      /* Uncomment to enable specific urgency colors
      .low {
        background: yellow;
        padding: 6px;
        border-radius: 12px;
      }

      .normal {
        background: {};
        padding: 6px;
        border-radius: 12px;
      }
      */

      .notification-row .notification-background .notification.critical {
        background: @noti-bg;
        border-left: 4px solid ${urgent};
        padding: 6px;
        border-radius: 12px;
      }

      .notification-row .notification-background .notification .notification-default-action .notification-content {
        background: transparent;
        border: none;
        box-shadow: none;
        padding: 6px;
        border-radius: 12px;
      }

      .close-button {
        background: @noti-close-bg;
        color: @text-color;
        text-shadow: none;
        padding: 0;
        border-radius: 100%;
        margin-top: 10px;
        margin-right: 16px;
        box-shadow: none;
        border: none;
        min-width: 24px;
        min-height: 24px;
      }

      .close-button:hover {
        box-shadow: none;
        background: @noti-close-bg-hover;
        transition: all 0.15s ease-in-out;
        border: none;
      }

      .notification-row .notification-background .notification .notification-default-action,
      .notification-row .notification-background .notification .notification-action {
        padding: 4px;
        margin: 0;
        box-shadow: none;
        background: transparent;
        border: none;
        color: @text-color;
        transition: all 0.15s ease-in-out;
      }

      .notification-row .notification-background .notification .notification-default-action:hover,
      .notification-row .notification-background .notification .notification-default-action:focus,
      .notification-row .notification-background .notification .notification-default-action:active {
        background: transparent;
        color: @text-color;
        outline: none;
        box-shadow: none;
      }

      .notification-row .notification-background .notification .notification-action:hover,
      .notification-row .notification-background .notification .notification-action:focus,
      .notification-row .notification-background .notification .notification-action:active {
        background: transparent;
        color: @text-color;
        outline: none;
        box-shadow: none;
      }

      .notification-row .notification-background .notification .notification-action > button:hover,
      .notification-row .notification-background .notification .notification-action > button:focus,
      .notification-row .notification-background .notification .notification-action > button:active {
        -gtk-icon-effect: none;
        background: @noti-bg-hover;
        color: @text-color;
        outline: none;
      }

      .notification-row .notification-background .notification .notification-action > button {
        background: @noti-bg;
        border: 1px solid @noti-border-color;
        border-radius: 0px;
        box-shadow: none;
        color: @text-color;
        text-shadow: none;
      }

      .notification-row .notification-background .notification .notification-default-action {
        border-radius: 12px;
      }

      /* When alternative actions are visible */
      .notification-row .notification-background .notification .notification-default-action:not(:only-child) {
        border-bottom-left-radius: 0px;
        border-bottom-right-radius: 0px;
      }

      .notification-row .notification-background .notification .notification-action {
        border-radius: 0px;
        border: none;
      }

      /* add bottom border radius to eliminate clipping */
      .notification-row .notification-background .notification .notification-action:first-child > button {
        border-bottom-left-radius: 10px;
      }

      .notification-row .notification-background .notification .notification-action:last-child > button {
        border-bottom-right-radius: 10px;
        border-right: 1px solid @noti-border-color;
      }

      .inline-reply {
        margin-top: 8px;
      }
      .inline-reply-entry {
        background: @noti-bg-darker;
        color: @text-color;
        caret-color: @text-color;
        border: 1px solid @noti-border-color;
        border-radius: 12px;
      }
      .inline-reply-button {
        margin-left: 4px;
        background: @noti-bg;
        border: 1px solid @noti-border-color;
        border-radius: 12px;
        color: @text-color;
      }
      .inline-reply-button:disabled {
        background: initial;
        color: @text-color-disabled;
        border: 1px solid transparent;
      }
      .inline-reply-button:hover {
        background: @noti-bg-hover;
      }

      .image {
      }

      .body-image {
        margin-top: 6px;
        background-color: white;
        border-radius: 12px;
      }

      .summary {
        font-size: 16px;
        font-weight: bold;
        background: transparent;
        color: @text-color;
        text-shadow: none;
      }

      .time {
        font-size: 16px;
        font-weight: bold;
        background: transparent;
        color: @text-color;
        text-shadow: none;
        margin-right: 18px;
      }

      .body {
        font-size: 15px;
        font-weight: normal;
        background: transparent;
        color: @text-color;
        text-shadow: none;
      }

      .control-center {
        background: @noti-bg-darker;
        border: 1px solid @noti-border-color;
        border-radius: 16px;
        padding: 8px;
      }

      .control-center-list {
        background: @noti-bg-darker;
      }

      .control-center-list-placeholder {
        opacity: 1;
        color: @text-color-disabled;
        font-family: "Fira Sans", "Noto Color Emoji";
      }

      .floating-notifications {
        background: transparent;
      }

      /* Window behind control center and on all other monitors */
      .blank-window {
        background: alpha(black, 0.25);
      }

      /*** Widgets ***/

      /* Title widget */
      .widget-title {
        margin: 8px;
        font-size: 1.5rem;
        font-weight: bold;
        color: @noti-accent;
      }
      .widget-title > button {
        font-size: initial;
        color: @text-color;
        text-shadow: none;
        background: @noti-bg;
        border: 1px solid @noti-border-color;
        box-shadow: none;
        border-radius: 12px;
      }
      .widget-title > button:hover {
        background: @noti-bg-hover;
      }

      /* DND widget */
      .widget-dnd {
        margin: 8px;
        font-size: 1.1rem;
      }
      .widget-dnd > switch {
        font-size: initial;
        border-radius: 12px;
        background: @noti-bg;
        border: 1px solid @noti-border-color;
        box-shadow: none;
      }
      .widget-dnd > switch:checked {
        background: @bg-selected;
      }
      .widget-dnd > switch slider {
        background: @noti-bg-hover;
        border-radius: 12px;
      }

      /* Label widget */
      .widget-label {
        margin: 8px;
      }
      .widget-label > label {
        font-size: 1.1rem;
      }

      /* Mpris widget */
      .widget-mpris {
        /* The parent to all players */
      }
      .widget-mpris-player {
        padding: 8px;
        margin: 8px;
      }
      .widget-mpris-title {
        font-weight: bold;
        font-size: 1.25rem;
      }
      .widget-mpris-subtitle {
        font-size: 1.1rem;
      }

      /* Buttons widget */
      .widget-buttons-grid {
        font-size: x-large;
        padding: 5px;
        margin: 10px 10px 5px 10px;
        border-radius: 5px;
        background-color: @noti-bg;
      }

      .widget-buttons-grid>flowbox>flowboxchild>button{
        background: @noti-bg;
        border-radius: 12px;
      }

      /* style given to the active toggle button */
      .widget-buttons-grid>flowbox>flowboxchild>button.toggle:checked {
      }

      .widget-buttons-grid>flowbox>flowboxchild>button:hover {
      }

      /* Menubar widget */
      .widget-menubar>box>.menu-button-bar>button {
        border: none;
        background: transparent;
      }

      /* .AnyName { Name defined in config after #
        background-color: @noti-bg;
        padding: 8px;
        margin: 8px;
        border-radius: 12px;
      }

      .AnyName>button {
        background: transparent;
        border: none;
      }

      .AnyName>button:hover {
        background-color: @noti-bg-hover;
      } */

      .topbar-buttons>button { /* Name defined in config after # */
        border: none;
        background: transparent;
      }

      /* Volume widget */

      .widget-volume {
        background-color: @noti-bg;
        padding: 8px;
        margin: 8px;
        border-radius: 12px;
      }

      .widget-volume>box>button {
        background: transparent;
        border: none;
      }

      .per-app-volume {
        background-color: @noti-bg-alt;
        padding: 4px 8px 8px 8px;
        margin: 0px 8px 8px 8px;
        border-radius: 12px;
      }

      /* Backlight widget */
      .widget-backlight {
        background-color: @noti-bg;
        padding: 8px;
        margin: 8px;
        border-radius: 12px;
      }

      /* Title widget */
      .widget-inhibitors {
        margin: 8px;
        font-size: 1.5rem;
      }
      .widget-inhibitors > button {
        font-size: initial;
        color: @text-color;
        text-shadow: none;
        background: @noti-bg;
        border: 1px solid @noti-border-color;
        box-shadow: none;
        border-radius: 12px;
      }
      .widget-inhibitors > button:hover {
        background: @noti-bg-hover;
      }
    '';
  };
}
