# The "share" volume on fair's internal disk, mounted at /share by both of
# fair's macOS installs: the Fermilab-managed one (account bauerdic) and the
# private second boot lair (account latb), both uid 6170 (2026-11-29).
#
# Why a volume of its own: each boot keeps its own home and its own ~/Library
# (iCloud, keychain and file-provider state are per install and break when
# two installs share them), and fair's Data volume is FileVault-locked while
# lair runs. Only the data lives here — the syncthing folders, the syncthing
# config, ~/aiws and ~/dotfiles — and each home links to it.
#
# Why /share and not /Volumes/share: the Claude app refuses to trust a repo
# whose path starts with /Volumes, /home, /net, … (seen on fstu 2026-11-02),
# and ~/aiws resolves to /share/aiws.
#
# Encrypted APFS; the passphrase is in each boot's System keychain (account and
# service "share"), the same way the Lix installer unlocks the Nix Store. Each
# boot needs by hand, once: `share` in /etc/synthetic.conf, the keychain item,
# and an fstab line `UUID=<uuid> /share apfs rw,noauto` that keeps Disk
# Arbitration from mounting it under /Volumes. Steps:
# workstation/macs/setup-lair.md, part A (fair) and C (lair).

{ lib, ... }:
let
  mountPoint = "/share";
  volume = "share";
  logFile = "/Library/Logs/share-mount.log";
  mounted = ''/sbin/mount | /usr/bin/grep -q " on ${mountPoint} ("'';
in
{
  # Unlock and mount at boot (before login: the System keychain is readable once
  # FileVault has unlocked the boot volume). A missing volume or keychain item
  # leaves /share an empty, read-only mount point — syncthing then stops the
  # folders (no .stfolder marker) instead of syncing an empty tree.
  launchd.daemons.share-mount = {
    script = ''
      ${mounted} && exit 0
      /usr/bin/security find-generic-password -a ${volume} -s ${volume} -w /Library/Keychains/System.keychain \
        | /usr/sbin/diskutil apfs unlockVolume ${volume} -mountpoint ${mountPoint} -stdinpassphrase \
        || { echo "$(/bin/date) unlock of ${volume} failed"; exit 1; }
      ${mounted} && echo "$(/bin/date) ${volume} mounted on ${mountPoint}"
    '';
    serviceConfig = {
      RunAtLoad = true;
      StandardOutPath = logFile;
      StandardErrorPath = logFile;
    };
  };
}
