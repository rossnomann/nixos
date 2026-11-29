{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.nih;
  cfgUser = cfg.user;
in
{
  config = lib.mkIf cfg.enable {
    environment.sessionVariables =
      let
        makeLv2Path = pkg: "${pkg}/lib/lv2";
        pluginsLv2 = [
          pkgs.airwindows-lv2
          pkgs.calf
          pkgs.drumgizmo
          pkgs.gxplugins-lv2
          pkgs.lsp-plugins
          pkgs.noise-repellent
          pkgs.sfizz
          pkgs.x42-avldrums
        ];
      in
      {
        LV2_PATH = lib.concatStringsSep ":" (map makeLv2Path pluginsLv2);
      };
    environment.systemPackages = [ pkgs.alsa-utils ];
    security.pam.loginLimits = [
      {
        domain = "@audio";
        item = "memlock";
        type = "-";
        value = "unlimited";
      }
      {
        domain = "@audio";
        item = "rtprio";
        type = "-";
        value = "99";
      }
      {
        domain = "@audio";
        item = "nofile";
        type = "soft";
        value = "99999";
      }
      {
        domain = "@audio";
        item = "nofile";
        type = "hard";
        value = "99999";
      }
    ];
    security.rtkit.enable = true;
    services.pipewire = {
      alsa = {
        enable = true;
        support32Bit = true;
      };
      audio.enable = true;
      enable = true;
      extraConfig.pipewire = {
        "10-clock-rate" = {
          "context.properties" = {
            "default.clock.allowed-rates" = [
              44100
              48000
            ];
          };
        };
        "20-combine-stream" = {
          "context.modules" = [
            {
              "name" = "libpipewire-module-combine-stream";
              "args" = {
                "combine.mode" = "sink";
                "node.name" = "distributed_stereo";
                "node.description" = "Distributed Stereo";
                "combine.latency-compensate" = true;
                "combine.props" = {
                  "audio.position" = [
                    "FL"
                    "FR"
                  ];
                  "priority.session" = 1;
                };
                "stream.props" = {
                  "stream.dont-remix" = true;
                };
                "stream.rules" = [
                  {
                    "matches" = [
                      {
                        "media.class" = "Audio/Sink";
                        "node.name" = "~alsa_output[.]pci*";
                      }
                    ];
                    "actions" = {
                      "create-stream" = {
                        "combine.audio.position" = [ "FL" ];
                        "audio.position" = [
                          "FL"
                          "FR"
                        ];
                      };
                    };
                  }
                  {
                    "matches" = [
                      {
                        "media.class" = "Audio/Sink";
                        "node.name" = "~bluez_output.*";
                      }
                    ];
                    "actions" = {
                      "create-stream" = {
                        "combine.audio.position" = [ "FR" ];
                        "audio.position" = [ "MONO" ];
                      };
                    };
                  }
                ];
              };
            }
          ];
        };
      };
      pulse.enable = true;
      wireplumber = {
        enable = true;
        extraConfig."90-custom-settings" = {
          "monitor.alsa.rules" = [
            {
              "matches" = [ { "node.name" = "~alsa_output[.]usb.*"; } ];
              "actions"."update-props" = {
                "priority.session" = 1400;
              };
            }
            {
              "matches" = [ { "node.name" = "~alsa_output[.]pci.*"; } ];
              "actions"."update-props" = {
                "priority.session" = 1000;
              };
            }
          ];
          "monitor.bluez.rules" = [
            {
              "matches" = [ { "device.name" = "~bluez_card.*"; } ];
              "actions"."update-props" = {
                "device.routes.default-sink-volume" = 0.000001;
              };
            }
          ];
          "wireplumber.settings" = {
            "linking.allow-moving-streams" = true;
            "linking.follow-default-target" = true;
          };
          "wireplumber.components" = [
            {
              "name" = "selector.lua";
              "type" = "script/lua";
              "provides" = "hooks.custom.selector";
            }
          ];
          "wireplumber.profiles".main = {
            "hooks.custom.selector" = "required";
          };
        };
        extraScripts."selector.lua" = builtins.readFile ./wireplumber-selector.lua;
      };
    };
    users.users.${cfgUser.name}.extraGroups = [ "audio" ];
  };
}
