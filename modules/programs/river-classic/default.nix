{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.programs.river-classic;

  # the session's DesktopNames=, and XDG_CURRENT_DESKTOP
  desktopNames = [ "river" ];

  exec = config.providers.services.user.sessionCommand {
    payload = [
      (lib.getExe cfg.package)
    ]
    ++ lib.optionals (cfg.init != "") [
      "-c"
      (lib.getExe (pkgs.writeShellScriptBin "river-init" cfg.init))
    ];
    sessionEnv = config.providers.services.user.waylandSessionEnv;
    inherit desktopNames;
    log = "river";
  };

  sessionFile = pkgs.writeTextDir "share/wayland-sessions/river.desktop" ''
    [Desktop Entry]
    Comment=River Classic Wayland compositor
    DesktopNames=${lib.concatStringsSep ";" desktopNames}
    Exec=${exec}
    Name=River Classic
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
  options.programs.river-classic = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable [river-classic](${pkgs.river-classic.meta.homepage}).
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.river-classic.override overrideAttrs;
      defaultText = lib.literalExpression "pkgs.river-classic";
      description = ''
        The package to use for `river-classic`.
      '';
    };

    init = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = ''
        Shell script run when river starts. If empty, river runs
        $XDG_CONFIG_HOME/river/init.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # both ship bin/river and share the river.desktop session name
    assertions = [
      {
        assertion = !(config.programs.river.enable or false);
        message = "programs.river and programs.river-classic cannot both be enabled.";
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
