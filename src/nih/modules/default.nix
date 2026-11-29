{ lib, ... }:
{
  imports = [
    ./audio
    ./bluetooth.nix
    ./console.nix
    ./dev
    ./graphical-session
    ./locale.nix
    ./login.nix
    ./net.nix
    ./nixos.nix
    ./power.nix
    ./programs
    ./services.nix
    ./sources
    ./style.nix
    ./sync.nix
    ./user.nix
    ./xdg
  ];
  options.nih = {
    enable = lib.mkEnableOption "NIH";
  };
}
