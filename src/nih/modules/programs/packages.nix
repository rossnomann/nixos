{
  pkgs,
  cfgSources,
}:
{
  inherit (pkgs)
    alacritty
    anki-bin
    ardour
    deadbeef
    exiftool
    fd
    file
    fretboard
    goldendict-ng
    htop
    imagemagick
    inkscape
    lame
    libreoffice
    loupe
    lshw
    luciole
    macchina
    mpv
    nvtop
    overskride
    pciutils
    restic
    rofi
    scrcpy
    simple-scan
    slack
    syncplay
    telegram-desktop
    transmission_4-gtk
    trash-cli
    unrar
    usbutils
    vial
    vifm
    wiremix
    xarchiver
    zathura
    ;
  firefox =
    let
      extraPolicies = import ./resources/firefox-policies.nix;
    in
    pkgs.firefox.override { inherit extraPolicies; };
  gimp = pkgs.gimp3-with-plugins.override {
    plugins = [ pkgs.gimp3Plugins.gmic ];
  };
  mpvCatppuccin =
    let
      src = cfgSources.catppuccin-mpv;
    in
    pkgs.stdenvNoCC.mkDerivation {
      inherit src;
      pname = "catppuccin-mpv";
      version = src.revision;
      installPhase = ''
        runHook preInstall
        mkdir -p $out
        find themes/*.conf -type f -exec sed -i "s/^background-color=.*$/background-color=\'#000000\'/g" {} +
        cp -a themes/* $out
        runHook postInstall
      '';
    };
  nohupXdgOpen = pkgs.writeShellScriptBin "nohup-xdg-open" ''
    ${pkgs.coreutils}/bin/nohup ${pkgs.xdg-utils}/bin/xdg-open "$@" >/dev/null 2>&1 &
  '';
  obsidian =
    let
      obsidianHook = pkgs.writeTextFile {
        name = "obsidian-hook";
        text = builtins.readFile ./resources/obsidian-hook;
        executable = true;
      };
    in
    pkgs.obsidian.overrideAttrs (_: {
      postInstall = ''
        sed -i '1 a ${obsidianHook}' $out/bin/obsidian
      '';
    });
}
