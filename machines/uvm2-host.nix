# umac's side of the VM uvm, which libvirt calls uvm2 (guest: machines/uvm.nix, hardware/uvm.nix).
# The disk is made once by hand, see ~/Notes/Claude/2026-12-31-uvm-to-umac.md; without it
# the service does nothing. A change here reaches the VM when it is shut down and started.
{ config, lib, pkgs, ... }:
let
  name = "uvm2";
  disk = "/var/lib/libvirt/images/${name}.qcow2";
  # Where this machine's syncthing keeps the folders: in latb's home, or on the pools once
  # the disks are here (machines/usrv.nix; one dataset, z3/s/syncthing).
  onPools = config.homeServer.pools != [ ];
  root = if onPools then "/sync/syncthing" else "/home/latb";
  shares = {
    notes = "${root}/Notes";
    aiws = "${root}/aiws";
    clutter = "${root}/Sync/clutter";
    albums = "${root}/Sync/AlbumsPlayed";
  };
  domain = pkgs.writeText "${name}.xml" ''
    <domain type='kvm'>
      <name>${name}</name>
      <uuid>6b1f0c52-3c0e-4c1b-9d0a-7f5e2a61c8d4</uuid>
      <memory unit='GiB'>8</memory>
      <vcpu>4</vcpu>
      <!-- shared memory: virtiofs needs it -->
      <memoryBacking><source type='memfd'/><access mode='shared'/></memoryBacking>
      <os firmware='efi'>
        <type arch='x86_64' machine='q35'>hvm</type>
        <firmware><feature enabled='no' name='secure-boot'/></firmware>
        <boot dev='hd'/>
      </os>
      <features><acpi/><apic/></features>
      <cpu mode='host-passthrough'/>
      <clock offset='utc'/>
      <on_poweroff>destroy</on_poweroff>
      <on_reboot>restart</on_reboot>
      <on_crash>restart</on_crash>
      <devices>
        <disk type='file' device='disk'>
          <driver name='qemu' type='qcow2' discard='unmap'/>
          <source file='${disk}'/>
          <target dev='vda' bus='virtio'/>
        </disk>
        ${lib.concatStrings (lib.mapAttrsToList (tag: dir: ''
          <filesystem type='mount' accessmode='passthrough'>
            <driver type='virtiofs'/>
            <source dir='${dir}'/>
            <target dir='${tag}'/>
          </filesystem>
        '') shares)}
        <interface type='bridge'>
          <mac address='52:54:00:6b:1f:02'/>
          <source bridge='br0'/>
          <model type='virtio'/>
        </interface>
        <serial type='pty'/>
        <console type='pty'/>
        <channel type='unix'><target type='virtio' name='org.qemu.guest_agent.0'/></channel>
        <rng model='virtio'><backend model='random'>/dev/urandom</backend></rng>
      </devices>
    </domain>
  '';
in {
  virtualisation.libvirtd = {
    enable = true;
    onShutdown = "shutdown"; # not "suspend": a VM with virtiofs can't be saved
    qemu.vhostUserPackages = [ pkgs.virtiofsd ];
  };

  # The VM is a machine of its own on the home LAN: clutter must reach the players. The
  # bridge has the Ethernet port's address, so the router gives umac the same IP as before.
  networking.bridges.br0.interfaces = [ "enp4s0f0" ];
  networking.interfaces.br0 = { useDHCP = true; macAddress = "ac:87:a3:11:4b:b0"; };
  networking.interfaces.enp4s0f0.useDHCP = false;

  # the shared folders exist before syncthing fills them, and belong to latb. Not on the
  # pools: an empty folder made there before the mount would be in its way.
  systemd.tmpfiles.rules = lib.optionals (!onPools) (map (d: "d ${d} 0755 latb users -")
    ([ "${root}/Sync" ] ++ lib.attrValues shares));

  systemd.services."vm-${name}" = {
    description = "define and start the VM ${name}";
    wantedBy = [ "multi-user.target" ];
    requires = [ "libvirtd.service" ];
    after = [ "libvirtd.service" "network-online.target" "systemd-tmpfiles-setup.service" ]
      ++ lib.optional onPools "zfs-mount.service";
    wants = [ "network-online.target" ];
    path = [ config.virtualisation.libvirtd.package pkgs.gnugrep pkgs.util-linux ];
    serviceConfig = { Type = "oneshot"; RemainAfterExit = true; };
    script = ''
      if [ ! -e ${disk} ]; then
        echo "no disk yet: ${disk}"
        exit 0
      fi
      ${lib.optionalString onPools ''
        # without the pools the VM would work in empty folders
        mountpoint -q ${root} || { echo "${root} is not mounted"; exit 1; }
      ''}virsh define ${domain}
      virsh autostart ${lib.optionalString onPools "--disable "}${name}
      virsh list --name | grep -qx ${name} || virsh start ${name}
    '';
  };
}
