# Set up ltop (LATB's own MacBook Pro)

MacBook Pro 14" PROLED, M5 Pro 18/20-core, 48 GB / 1 TB, bought 2026-12-29. Private: no MDM, nothing managed by Fermilab. Accounts: `btal` (first admin, uid 501) and `latb` (uid **6170**, group 80, home `/Users/latb`), as on lmini. Config `darwinConfigurations.ltop` (`machines/ltop-darwin.nix`).

Run the blocks one at a time, in Terminal. Step 1 runs as `btal`, everything after it as `latb`. Steps 1–6 are one evening; 7–12 can wait until the return period no longer matters.

Steps 1–6 follow `restore-lmini.md` and `setup-fair.md`, which have both been run. Marked ⚠️ **untested**: what is new here.

## 0. Setup Assistant: btal

- Set up as new. **No migration** from another Mac: fair would bring Fermilab's settings along.
- Account name **`btal`**. Skip the Apple Account; that belongs to latb.
- FileVault **on**. Keep the recovery key in the password manager.
- Install macOS updates and restart. The `disbar` app in our config needs macOS 27.

## 1. Create latb (as btal)

`-adminUser btal` gives latb a secure token, so latb can unlock FileVault and install macOS updates.

```bash
sudo sysadminctl -addUser latb -fullName "LATBauerdick" -UID 6170 -GID 80 -shell /bin/zsh -home /Users/latb -admin -password - -adminUser btal -adminPassword -
```

It asks for sudo, then latb's new password, then btal's.

```bash
sudo createhomedir -c -u latb
```

```bash
dscl . -read /Users/latb UniqueID PrimaryGroupID NFSHomeDirectory UserShell; sysadminctl -secureTokenStatus latb; sudo fdesetup list
```

**Go on only if** it shows `6170`, `80`, `/Users/latb`, secure token **ENABLED**, and latb in the FileVault list. If the token is disabled:

```bash
sudo sysadminctl -secureTokenOn latb -password - -adminUser btal -adminPassword -
```

Log out, log in as **latb**, sign in with the private Apple Account. Leave **iCloud Photos off** (step 9).

## 2. Name and starting point (from here on as latb)

`make darwin` picks the config by hostname.

```bash
for k in ComputerName LocalHostName HostName; do sudo scutil --set $k ltop; done
```

```bash
id -un; id -u; echo $HOME; hostname -s; uname -m; sw_vers -productVersion; profiles status -type enrollment
```

Expect `latb`, `6170`, `/Users/latb`, `ltop`, `arm64`, 27.x, and "No" for both enrollment lines.

## 3. Tools, Homebrew, Nix

```bash
xcode-select --install          # finish the dialog before going on
```

```bash
sudo softwareupdate --install-rosetta --agree-to-license
```

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

```bash
curl -sSf -L https://install.lix.systems/lix | sh -s -- install
```

Open a **new terminal tab**, then:

```bash
eval "$(/opt/homebrew/bin/brew shellenv)"; nix --version; brew --version
```

## 4. dotfiles and the first switch

Over https, since there is no ssh key yet; the remote goes back to ssh right away.

```bash
git clone https://github.com/LATBauerdick/dotfiles.git ~/dotfiles && git -C ~/dotfiles remote set-url origin git@github.com:LATBauerdick/dotfiles.git; ls ~/dotfiles/machines/ltop-darwin.nix
```

**The font first.** The build stops without the licensed Minion Pro zip, which normally arrives with syncthing. AirDrop `~/Sync/_software/fonts/minion-pro-font.zip` from lmini or fair; Safari and AirDrop must leave it zipped, with that exact name.

```bash
nix-store --add-fixed sha256 ~/Downloads/minion-pro-font.zip
```

nix-darwin does not replace `/etc` files it does not know:

```bash
for f in /etc/zshrc /etc/bashrc /etc/zshenv; do [ -f "$f" ] && [ ! -L "$f" ] && sudo mv "$f" "$f.before-nix-darwin"; done; ls /etc/*.before-nix-darwin
```

The switch takes long: nixpkgs, every app, home-manager. It asks for the password now and then.

```bash
cd ~/dotfiles && sudo nix --extra-experimental-features 'nix-command flakes' run nix-darwin/master#darwin-rebuild -- switch --flake .#ltop
```

If it stops on `/etc/nix/nix.conf`, move it aside and run the switch again:

```bash
sudo mv /etc/nix/nix.conf /etc/nix/nix.conf.before-nix-darwin
```

From now on it is `make darwin` in `~/dotfiles`. On this Mac only pull: dotfiles are edited on uvm.

⚠️ The switch installs DEVONthink. **Do not open it** before step 8.

```bash
sudo shutdown -r now
```

## 5. Tailscale, ssh key, GitHub

1. Tailscale admin console: if an old **`ltop`** is still listed, delete it first, or this one becomes `ltop-1`.
2. Open the Tailscale app and log in. Turn on Start at login, Install CLI, Allow local network access. Do **not** offer an exit node: a node that offers one cannot use one.
3. Admin console: disable key expiry for ltop.

One key per machine:

```bash
ssh-keygen -t ed25519 -C "latb@ltop $(date +%Y-%m-%d)"
```

```bash
gh auth login --hostname github.com --git-protocol ssh --web --skip-ssh-key
```

```bash
gh auth refresh -h github.com -s admin:public_key
```

```bash
gh ssh-key list | grep -i ltop      # the old ltop's key, if any: note its ID
```

```bash
gh ssh-key delete OLD-ID            # only the old ltop key
```

```bash
gh ssh-key add ~/.ssh/id_ed25519.pub --title "ltop ($(date +%Y-%m-%d))"; ssh -T git@github.com
```

**lmini** takes keys only, and only from the tailnet. Copy the new public key on ltop:

```bash
pbcopy < ~/.ssh/id_ed25519.pub && pbpaste
```

Then **on lmini** (at the console or by Screen Sharing). The first line drops the old ltop key and keeps a backup; it must print a few keys and none of ltop:

```bash
cd ~/.ssh && cp -p authorized_keys authorized_keys.bak-ltop && grep -v 'latb@ltop' authorized_keys.bak-ltop > authorized_keys; awk '{print $NF}' authorized_keys
```

```bash
printf '\n%s\n' 'PASTE-THE-LINE-HERE' >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys
```

Back on ltop:

```bash
ssh lmini hostname                  # lmini
```

Remote Login on ltop itself stays **off**: nothing needs to log in to a laptop that travels.

## 6. Syncthing

`aiws` needs its `.stignore` before the folder is accepted; syncthing never syncs that file.

```bash
mkdir -p ~/aiws ~/Sync ~/Notes ~/Data ~/MyBooks ~/Databases && scp lmini:aiws/.stignore ~/aiws/.stignore && cat ~/aiws/.stignore
```

```bash
brew services start syncthing; sleep 5; syncthing device-id || syncthing --device-id
```

ltop has its **own** device ID. On umini (the master) and on lmini: add it as `ltop`, remove an old `ltop` if one is listed, and share the folders. On ltop, at <http://127.0.0.1:8384>, accept them and check each path before saving:

| Folder | Path on ltop | Size on fair | When |
|---|---|---|---|
| Sync | `~/Sync` | 4 GB | now |
| Notes | `~/Notes` | 0.2 GB | now |
| aiws | `~/aiws` | 0.3 GB | now |
| Data | `~/Data` | 5 GB | now |
| Arturia Prefs | `~/Arturia Prefs` | small | with step 10 |
| MyBooks | `~/MyBooks` | 21 GB | later |
| Screensaver | `~/Pictures/Screensaver` | 7 GB | later |
| PIn | `~/Pictures/PIn` | 30 GB | later |
| sJPEGs | `~/Pictures/sJPEGs` | 74 GB | later |
| DTPsync, DTsync | `~/Databases/…` | 48 / 33 GB | step 8 |

When Sync, Notes and aiws are "Up to Date":

```bash
bash ~/aiws/scripts/syncthing-stignore.sh apply
```

Run it again after adding the later folders, and exclude the big ones from Time Machine **before** they fill up (step 11).

## 7. Apps and permissions

- Finicky as default browser: System Settings › Desktop & Dock
- Karabiner: driver extension and Input Monitoring
- Accessibility: PopClip, LaunchBar, Leader Key
- Rex: not in the dotfiles. Download it from <https://www.superlogical.com/rex>, one copy in `/Applications`, and open it once as latb; it registers its own server
- Mail: add the private accounts.
- Claude: `cd ~/aiws && claude`, then log in. Its private memory starts empty here. The hooks and scheduled jobs belong to lmini; install none. Don't run Claude in `~/aiws` on two machines at once: they share the daily log.
- API keys: none by default. If one is needed: `~/.config/aiws/secrets.env` (folder 700, file 600).

App Store apps with known ids; the rest is under Purchased (list in `setup-fair.md`, step 16):

```bash
for i in 1055511498 775737590 1136220934 1464122853 6720708363 1529448980 1491071483; do mas install $i; done   # Day One, iA Writer, Infuse, NextDNS, Obsidian Web Clipper, Reeder, Tot
```

## 8. DEVONthink

A new peer gets its databases by **copying them from lmini**, never by downloading them from a sync store. This is how fair was done; only the direction of the copy is new (ltop pulls, because it takes no ssh). uvm cannot read DEVONthink while it is closed on lmini.

The steps below are for the private group: Books, Reads, Records, Papers (about 56 GB, plus the 48 GB store `DTPsync`). The other group (Work, Create, Fermilab, Interim: about 20 GB, plus the 33 GB store `DTsync`) goes the same way if wanted; decide that first, see `MEMORY.md` in the workspace.

1. On ltop, accept the syncthing folder `DTPsync` at `~/Databases/DTPsync` and wait for "Up to Date".
2. **On lmini**, quit DEVONthink and clone the databases. All eight, since a clone takes no extra space and DEVONthink then has to be quit only once. `/bin/cp`, because the nix `cp` that comes first in the PATH cannot clone:

```bash
osascript -e 'quit app "DEVONthink"'; sleep 15; pgrep -x DEVONthink && echo "STILL RUNNING - stop here" || echo "closed, go on"
```

```bash
mkdir -p /Volumes/dt/ltop-seed && for d in Books Reads Records Papers Work Create Fermilab Interim; do /bin/cp -c -R /Volumes/dt/Databases/$d.dtBase2 /Volumes/dt/ltop-seed/ && echo "ok $d"; done; ls /Volumes/dt/ltop-seed; open -a DEVONthink
```

3. **On ltop**, DEVONthink still closed. ⚠️ **Untested** in this direction:

```bash
for d in Books Reads Records Papers; do /usr/bin/rsync -a latb@lmini:/Volumes/dt/ltop-seed/$d.dtBase2 ~/Databases/ && echo "ok $d"; done
```

If it says "Operation not permitted", turn on "Allow full disk access for remote users" on lmini (System Settings › General › Sharing › Remote Login), repeat, and turn it off again.

4. Compare on both sides; the numbers must match:

```bash
for d in Books Reads Records Papers; do echo "$d $(find ~/Databases/$d.dtBase2 -type f | wc -l)"; done                    # on ltop
```

```bash
for d in Books Reads Records Papers; do echo "$d $(find /Volumes/dt/ltop-seed/$d.dtBase2 -type f | wc -l)"; done     # on lmini
```

5. Open DEVONthink on ltop and activate the license (check that a seat is free). Open the four databases from `~/Databases`. Settings › Sync: add the Local Sync Store `~/Databases/DTPsync` with its passphrase and tick the four. Expect about zero items added or deleted; **if it wants to add or delete many, stop** and ask Claude.
6. When the sync has settled, run this on both Macs and compare:

```bash
osascript -e 'set r to ""' -e 'tell application id "DNtp"' -e 'repeat with d in databases' -e 'set r to r & (name of d) & " " & (count of contents of d) & linefeed' -e 'end repeat' -e 'end tell' -e 'return r'
```

7. Then move `/Volumes/dt/ltop-seed` on lmini to the Trash.

Leave the Global Inbox **out of iCloud sync**, as on fair. Joining needs an empty Inbox and is a separate step to do with Claude. ⚠️ Never use Clean Location.

## 9. Photos

The old iCloud library's 30 days ended about 2026-12-28. **lmini uploads first**, then the others join (vault note `Claude/2026-11-14-icloud-photos-reset.md`, steps 5 and 6).

1. Check on icloud.com/photos that the old library is gone.
2. lmini: iCloud Photos on, Download Originals. About 91 GB; wait for "Synced", which takes days.
3. Only then on ltop: open Photos with its new, **empty** library, turn on iCloud Photos and choose **Download Originals**. Expect up to 185 GB on disk.

Don't copy lmini's library over and connect it: a second full library is what flooded the albums on 11-06.

sJPEGs, PIn and Screensaver come through syncthing (step 6).

## 10. Music

Install from the makers' own managers, not by copying plug-ins: they register their licenses and paths. Check for a free seat **before** installing, and release one on lmini if needed.

| What | How |
|---|---|
| Ableton Live 12 | ableton.com account |
| Arturia | Arturia Software Center; presets come with `Arturia Prefs` |
| Native Instruments | Native Access; the old lair gave its copy up by uninstalling |
| Universal Audio, LUNA | UA Connect, iLok License Manager |
| Brainworx | Plugin Alliance Installation Manager |
| Pianoteq, Melodyne, WaveLab, SpectraLayers, REAPER | the makers' installers |
| Logic, MainStage | App Store (Creator Studio) |

Projects are in `~/Sync/_Audio/Ableton Live`. Plug-ins and presets stay in the backup; exclude each large factory sample library with `sudo tmutil addexclusion -p "/path"`. Install sample libraries one at a time and watch the disk: lmini keeps its loops and presets on an external drive.

```bash
df -h /System/Volumes/Data
```

## 11. Backup

Time Machine to umini's share `tm-ltop` (dataset `z1/tm-ltop`, capped at 500 GB; `machines/umini.nix`). First exclude what is kept elsewhere (Photos: iCloud and lmini; the rest: syncthing, lmini, the dotfiles):

```bash
mkdir -p ~/Pictures/{sJPEGs,PIn,Screensaver} && sudo tmutil addexclusion -p ~/Databases ~/MyBooks ~/Pictures/{sJPEGs,PIn,Screensaver} "$HOME/Pictures/Photos Library.photoslibrary"
```

`/nix` is a volume of its own, which Time Machine skips by itself. A folder that does not exist yet shows as `[UNKNOWN]` in `tmutil isexcluded`: run the line again once it is there.

System Settings › General › Time Machine › Add Backup Disk › `tm-ltop` on umini, user `latb` with the Samba password, **Encrypt Backup** on, its password in the password manager. First run on a cable.

```bash
tmutil destinationinfo; tmutil status | grep -E 'Running|Percent|BackupPhase'
```

## 12. When it all works

- Fleet row in `MEMORY.md`, the ssh key in the inventory note `Claude/2026-10-19-ssh-key-inventory.md`: Claude, on uvm.
- AppleCare+: normally within 60 days of the purchase, so by about 2027-02-27.
- Work from ltop for a week and see how lmini does as a server only.
