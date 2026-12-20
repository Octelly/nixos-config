{
  users.groups.hermesShared = { };

  users.users.octelly = {
    extraGroups = [ "hermesShared" ];
    homeMode = "0710"; # `hermesShared` can traverse to known paths, cannot list ~
  };

  users.users.hermesdev = {
    isNormalUser = true;
    extraGroups = [ "hermesShared" ]; # and nothing else — no wheel, no docker
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEj0vCDWietHlqu+YtMh8GbP0IzpwZhiGcMoxErwsmID hermes-agent@docker"
    ];
  };

  systemd.tmpfiles.rules = [
    "d /home/octelly/hermes-projects 2770 octelly hermesShared - -"
  ];

  services.openssh.extraConfig = ''
    Match User hermesdev
      AuthenticationMethods publickey
      AllowTcpForwarding yes
      AllowAgentForwarding no
      PermitTunnel no
      X11Forwarding no
      PermitUserRC no
  '';
}
