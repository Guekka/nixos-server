{pkgs, ...}: let
  pluginify = ide: pkgs.jetbrains.plugins.addPlugins ide [pkgs.github-copilot-intellij-agent];
in {
  home.packages = with pkgs.jetbrains;
  with pkgs; [
    # CLion 2026.2.4.1 is marked insecure in nixpkgs; add it back once patched.
    # (pluginify clion)
    (pluginify intellij-idea)

    qtcreator

    gcc # always have a C compiler ready
    # and a Python interpreter with some default packages
    (python3.withPackages (ps: [ps.numpy]))
    uv
  ];

  myHome.impermanence.passthrough."/persist/nobackup" = {
    directories = [
      ".cache/JetBrains"
      ".config/JetBrains"
      ".local/share/JetBrains"

      ".config/github-copilot"
    ];
  };

  home.file."idea.properties".text = ''
    # See <https://github.com/NixOS/nixpkgs/pull/318358>
    idea.filewatcher.executable.path = ${pkgs.fsnotifier}/bin/fsnotifier
  '';
}
