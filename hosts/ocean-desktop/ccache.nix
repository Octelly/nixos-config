{
  nix.settings.extra-sandbox-paths = [ "/nix/var/cache/ccache" ];
  systemd.tmpfiles.rules = [ "d /nix/var/cache/ccache 0770 root nixbld - -" ];

}
