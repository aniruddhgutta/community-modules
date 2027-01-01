{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.programs.river;

  # the session's DesktopNames=, and XDG_CURRENT_DESKTOP
  desktopNames = [ "river" ];

  exec = config.providers.services.user.sessionCommand {
    payload = [
      (lib.getExe cfg.package)
      "-c"
      (lib.getExe (pkgs.writeShellScriptBin "river-init" cfg.init))
    ];
    sessionEnv = config.providers.services.user.waylandSessionEnv;
    inherit desktopNames;
    log = "river";
  };

  sessionFile = pkgs.writeTextDir "share/wayland-sessions/river.desktop" ''
    [Desktop Entry]
    Comment=River Wayland compositor
    DesktopNames=${lib.concatStringsSep ";" desktopNames}
    Exec=${exec}
    Name=River
    Type=Application
  '';

  udevApi = config.providers.devices.libudev;

  overrideAttrs = lib.optionalAttrs (udevApi != null) rec {
    udev = udevApi;

    libinput = pkgs.libinput.override {
      udev = udevApi;
      wacomSupport = false;
    };

    wlroots_0_20 = pkgs.wlroots_0_20.override {
      inherit libinput;
    };
  };
in
{
  options.programs.river = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable [river](${pkgs.river.meta.homepage}).
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.river.override overrideAttrs;
      defaultText = lib.literalExpression "pkgs.river";
      description = ''
        The package to use for `river`.
      '';
    };

    init = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = ''
        Shell script run when river starts. It should start a river-compatible
        window manager and any other session programs.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.init != "";
        message = "programs.river.init must be set when river is enabled.";
      }
    ];

    environment.systemPackages = [
      cfg.package

      # override wayland session with one that includes absolute paths + the session launcher
      (lib.hiPrio sessionFile)
    ];

    # river needs a GL context
    hardware.graphics.enable = lib.mkDefault true;
  };
}
