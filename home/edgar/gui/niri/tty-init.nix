{
  # This is already a login shell; -l prevents niri-session from re-entering this hook.
  programs = {
    fish.loginShellInit = ''
      if test (tty) = "/dev/tty1"
        exec niri-session -l
      end
    '';
    zsh.loginExtra = ''
      if [ "$(tty)" = "/dev/tty1" ]; then
        exec niri-session -l
      fi
    '';
    zsh.profileExtra = ''
      if [ "$(tty)" = "/dev/tty1" ]; then
        exec niri-session -l
      fi
    '';
  };
}
