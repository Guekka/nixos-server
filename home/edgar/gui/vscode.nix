{
  lib,
  pkgs,
  ...
}: {
  programs.vscode = {
    enable = true;
    # Copilot's proxy TLS parser needs native OpenSSL libraries at runtime.
    package = pkgs.unstable.vscode.overrideAttrs (old: {
      preFixup =
        (old.preFixup or "")
        + lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
          gappsWrapperArgs+=(
            --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [pkgs.unstable.openssl]}
          )
        '';
    });

    mutableExtensionsDir = true;

    profiles.default = {
      enableExtensionUpdateCheck = false;
      enableUpdateCheck = false;
      # I love immutability, but sometimes need editable settings and one-off extensions.
      mutableUserSettings = true;

      extensions = with pkgs.vscode-extensions; [
        #   arrterian.nix-env-selector
        github.copilot
        github.copilot-chat
        #   jnoortheen.nix-ide
        ms-python.python
        ms-python.vscode-pylance
        #   ms-toolsai.jupyter
        #   ms-vscode.makefile-tools
        #   rust-lang.rust-analyzer
        pkief.material-icon-theme
        robocorp.robotframework-lsp
        # ]
        # ++ pkgs.vscode-utils.extensionsFromVscodeMarketplace [
        #   {
        #     name = "aw-watcher-vscode";
        #     publisher = "activitywatch";
        #     version = "0.5.0";
        #     sha256 = "sha256-OrdIhgNXpEbLXYVJAx/jpt2c6Qa5jf8FNxqrbu5FfFs=";
        #   }
      ];

      userSettings = {
        "chat.tools.terminal.terminalProfile.linux" = {
          "path" = "bash";
        };

        "cmake.configureOnOpen" = true;

        "editor.formatOnSave" = true;

        # Indent
        "editor.detectIndentation" = false;
        "editor.indentSize" = 4;
        "editor.insertSpaces" = true;
        "editor.tabSize" = 4;

        "editor.inlineSuggest.enabled" = true;

        # Font
        "editor.fontLigatures" = true;

        "editor.unicodeHighlight.nonBasicASCII" = false;
        # Word wrap
        "editor.wordWrap" = true;

        "explorer.confirmDragAndDrop" = false;

        "files.eol" = "\n";
        "files.exclude" = {
          "**/.devenv" = true;
          "**/.direnv" = true;
        };
        "files.insertFinalNewline" = true;
        "files.trimTrailingWhitespace" = true;

        "git.autofetch" = true;
        "git.confirmSync" = false;

        "github.copilot.enable" = {
          "*" = true;
          "plaintext" = true;
          "markdown" = true;
        };

        "workbench.iconTheme" = "material-icon-theme";

        "nix.enableLanguageServer" = true;
        "nix.serverPath" = "${pkgs.nil}/bin/nil";
        "nix.formatterPath" = "${pkgs.alejandra}/bin/alejandra";
        "nix.serverSettings" = {
          nil = {
            formatting = {
              command = ["${pkgs.alejandra}/bin/alejandra"];
            };
            nix = {
              maxMemoryMB = 4096;
              flake = {
                autoEvalInputs = true;
              };
            };
          };
        };

        "python.analysis.typeCheckingMode" = "strict";

        "rust-analyzer.check.command" = "clippy";
        "rust-analyzer.checkOnSave" = true;
      };
    };
  };

  myHome.impermanence.passthrough."/persist/nobackup".directories = [
    ".config/Code"
  ];
}
