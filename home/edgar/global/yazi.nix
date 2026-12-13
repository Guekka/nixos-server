{
  inputs,
  pkgs,
  ...
}: {
  home.packages = with pkgs; [
    exiftool
    glow
    mediainfo
    miller
    mpv
    pandoc
    poppler-utils
    ripdrag
    sqlite
    xlsx2csv
  ]; # Yazi previewers and file actions

  stylix.targets.yazi.enable = false; # status bar unreadable

  programs.yazi = {
    enable = true;
    package = pkgs.unstable.yazi;
    shellWrapperName = "yy"; # keep legacy default (stateVersion < 26.05)

    theme.flavor = {
      light = "flexoki-light";
      dark = "flexoki-dark";
    };

    flavors = {
      flexoki-light = inputs.yazi-flexoki-light;
      flexoki-dark = inputs.yazi-flexoki-dark;
    };

    enableBashIntegration = true;
    enableFishIntegration = true;

    plugins = {
      chmod = "${inputs.yazi-plugins}/chmod.yazi";
      compress = "${inputs.yazi-compress}";
      git = "${inputs.yazi-plugins}/git.yazi";
      hexyl = "${inputs.yazi-hexyl}";
      toggle-pane = "${inputs.yazi-plugins}/toggle-pane.yazi";
      mount = "${inputs.yazi-plugins}/mount.yazi";
      piper = "${inputs.yazi-plugins}/piper.yazi";
      smart-paste = "${inputs.yazi-plugins}/smart-paste.yazi";
      smart-filter = "${inputs.yazi-plugins}/smart-filter.yazi";
      what-size = "${inputs.yazi-what-size}";
      zoom = "${inputs.yazi-plugins}/zoom.yazi";
    };

    initLua = ''
      -- Makes yazi update the zoxide database on navigation
      require("zoxide"):setup
      {
        update_db = true,
      }
    '';

    keymap = {
      mgr.prepend_keymap = [
        {
          on = "F";
          run = "plugin smart-filter";
          desc = "Smart filter files";
        }
        {
          on = "p";
          run = "plugin smart-paste";
          desc = "Smart paste yanked files";
        }
        {
          on = ["c" "a"];
          run = "plugin compress";
          desc = "Compress file";
        }
        {
          on = ["c" "m"];
          run = "plugin chmod";
          desc = "Change file permissions";
        }
        {
          on = ["M"];
          run = "plugin mount";
          desc = "Mount mgr";
        }
        {
          on = ["T"];
          run = "plugin toggle-pane max-preview";
          desc = "Maximize or restore preview";
        }
        {
          on = "+";
          run = "plugin zoom 1";
          desc = "Zoom in image preview";
        }
        {
          on = "=";
          run = "plugin zoom -1";
          desc = "Zoom out image preview";
        }
        {
          on = ["." "s"];
          run = "plugin what-size --args='--clipboard'";
          desc = "Calc size of selection or cwd";
        }
        {
          on = "C-n";
          run = ''shell -- ripdrag -xna "$1"'';
          desc = "ripdrag";
        }
      ];
    };

    settings = {
      tasks = {
        image_bound = [10000 10000];
      };
      mgr = {
        show_hidden = true;
        sort_dir_first = false;
      };
      preview = {
        max_width = 2560;
        max_height = 1440;
      };
      plugin = {
        prepend_previewers = [
          {
            url = "*.{md,markdown,mdown}";
            run = ''piper -- CLICOLOR_FORCE=1 glow --style=auto --width="$w" "$1"'';
          }
          {
            url = "*.csv";
            run = ''piper -- mlr --icsv --opprint cat "$1"'';
          }
          {
            url = "*.tsv";
            run = ''piper -- mlr --itsv --opprint cat "$1"'';
          }
          {
            url = "*.{docx,odt,epub,rtf}";
            run = ''piper -- pandoc --to=plain --wrap=none "$1"'';
          }
          {
            url = "*.{xlsx,xlsm,xltx}";
            run = ''piper -- xlsx2csv "$1"'';
          }
          {
            url = "*.{sqlite,sqlite3}";
            run = ''piper -- sqlite3 "$1" ".schema --indent"'';
          }
          {
            mime = "audio/*";
            run = ''piper -- mediainfo "$1"'';
          }
        ];
        append_previewers = [
          {
            url = "*";
            run = "hexyl";
          }
        ];
      };
    };
  };

  # not yet integrated in HM
  xdg.configFile."yazi/vfs.toml".source = (pkgs.formats.toml {}).generate "yazi-vfs" {
    sftp = let
      mkSftp = host: user: {
        inherit host user;
        kind = "sftp";
        port = 22;
      };
      mkEdgarSftp = host: mkSftp host "edgar";
    in {
      horus = mkEdgarSftp "horus";
      pluto = mkEdgarSftp "pluto";
      domino = mkSftp "domino.zdimension.fr" "guekka";
    };
  };
}
