{ lib, config, pkgs, ... }:
{
  services.podman.enable = lib.mkDefault true;
  programs.distrobox = {
    enable = true;
    settings = {
      container_manager = lib.mkIf config.services.podman.enable "podman";
      container_image_default = "archlinux:latest";
    };
  };
  home.packages = [ pkgs.distroshelf ];
}
