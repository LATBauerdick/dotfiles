# Set up lair, the private second boot on fair

> **Status 2026-12-29.** Whether fair gets a second boot is undecided. Meanwhile the `lair` config is a placeholder for a future personal laptop (set that up with `setup-fair.md`), and `machines/lair-darwin.nix` no longer mounts `/share`: to go on with the second boot, first put `imports = [ ./share-volume.nix ];` back there.

lair is a second macOS install on fair's internal disk (MacBook Air M5, FNAL property 149207), next to Fermilab's MDM-managed one, and not enrolled in MDM. Account `latb`, uid **6170** — the same uid as `bauerdic` in the Fermilab boot. Config `darwinConfigurations.lair` (`machines/lair-darwin.nix`). Written 2026-11-29.

**Layout.** Each boot keeps its own home (`/Users/bauerdic`, `/Users/latb`) and its own `~/Library`: iCloud, the keychain and the file-provider databases are per install, and sharing them between two installs is what broke iCloud with the old shared `/home`. Fair's Data volume is FileVault-locked while lair runs, so lair cannot reach anything in bauerdic's home anyway. The data both boots need lives on a third, encrypted volume **`share`**, mounted at **`/share`** by a boot-time daemon in both systems (`machines/share-volume.nix`):

| `/share/…` | what | `~` link in each home |
|---|---|---|
| `Sync`, `Notes`, `aiws`, `Data` | syncthing folders | `~/Sync`, `~/Notes`, `~/aiws`, `~/Data` |
| `Databases` | DEVONthink databases + the `DTsync`/`DTPsync` syncthing stores | `~/Databases` |
| `MyBooks` | syncthing folder (calibre library `MyBooks/MyBooks`, `Books`) — was on the unencrypted `sync` volume until 2026-11-29 | `~/MyBooks`, `~/Books` (into the folder) |
| `dotfiles` | the one checkout both boots build from | `~/dotfiles` |
| `syncthing` | syncthing's config, keys and index | `~/Library/Application Support/Syncthing` |

The syncthing folders point at `/share/…` directly — the same path in both boots; the `~` links are for people and scripts. Because the config is shared, **both boots are the one syncthing device `fair`** (`KT7YHD5…`); only one runs at a time, so that is safe, and no peer needs a second device. MyBooks moved too (A8b), so the unencrypted `sync` volume is left empty. `~/Applications` is **not** shared: on fair it links to the `apps` volume, on lair it stays in the home, because each boot's Homebrew installs its own casks.

Why `/share` and not `/Volumes/share`: the Claude app refuses to trust a repo under `/Volumes`, `/home`, `/net`, … (fstu, 2026-11-02), and `~/aiws` resolves to `/share/aiws`.

Run the blocks one at a time, in Terminal, at the console. Each block is safe to re-run unless it says otherwise.

## Part A — on fair (Fermilab boot, as bauerdic)

### A0. Before you start

The dotfiles commit that adds `share-volume.nix` and `.#lair` must be pushed from lmini. Then on fair:

```bash
git -C ~/dotfiles pull && ls ~/dotfiles/machines/share-volume.nix
```

Pick the passphrase for the `share` volume and put it in your password manager. It goes into each boot's System keychain once (A3, C4).

### A1. Mount point /share

```bash
grep -qx share /etc/synthetic.conf || printf 'share\n' | sudo tee -a /etc/synthetic.conf; cat /etc/synthetic.conf
```

```bash
sudo /System/Library/Filesystems/apfs.fs/Contents/Resources/apfs.util -t; ls -ld /share
```

If `/share` does not appear, reboot instead.

### A2. The share volume

Encrypted, in the same container as everything else (so it shares the free space). The volume `beta` made this morning stays for lair (Part B).

```bash
CONT=$(diskutil info / | awk -F': *' '/APFS Container:/{print $2}'); echo "$CONT"      # disk3
```

```bash
diskutil apfs addVolume "$CONT" APFS share -passprompt
```

Enter the passphrase. It mounts at `/Volumes/share` for now.

### A3. Passphrase into the System keychain

Name the System keychain explicitly: plain `sudo` keeps your `HOME`, so without a path the item lands in your login keychain (happened 2026-11-29; remove it with `security delete-generic-password -a share -s share ~/Library/Keychains/login.keychain-db`), and root has no default keychain to fall back on. With a keychain path `-w` cannot prompt, so the passphrase is read into a variable first (zsh `read`; kept out of the history):

```bash
read -rs "P?share passphrase: "; echo; sudo security add-generic-password -a share -s share -U -w "$P" /Library/Keychains/System.keychain; unset P
```

```bash
sudo security find-generic-password -a share -s share /Library/Keychains/System.keychain | grep keychain:      # /Library/Keychains/System.keychain
```

### A4. fstab, so the volume never lands under /Volumes

```bash
U=$(diskutil info share | awk '/Volume UUID/{print $3}'); echo "$U"; grep -q "$U" /etc/fstab || echo "UUID=$U /share apfs rw,noauto" | sudo tee -a /etc/fstab; cat /etc/fstab
```

Write the UUID down: lair needs the same line (C4).

### A5. Mount at /share through the daemon

```bash
diskutil unmount share; cd ~/dotfiles && make darwin
```

The switch loads `org.nixos.share-mount`, which unlocks and mounts the volume. Then:

```bash
mount | grep ' on /share '; cat /Library/Logs/share-mount.log; sudo chown bauerdic /share; ls -ld /share
```

### A6. Reboot test

```bash
sudo shutdown -r now
```

After logging in:

```bash
mount | grep ' on /share '; tail -3 /Library/Logs/share-mount.log
```

Do not go on until `/share` comes back by itself.

### A7. Move the data

Quit DEVONthink, Obsidian and the Claude app first; nothing may write to these folders during the copy. Stop syncthing:

```bash
brew services stop syncthing
```

Copy (about 150 GB, mostly `Databases`; a copy, not a move — same container, different volume):

```bash
for d in dotfiles aiws Notes Sync Data Databases; do [ -L ~/"$d" ] && continue; ditto ~/"$d" /share/"$d" && echo "$d copied"; done
```

Compare entry counts and sizes; every line must match left and right:

```bash
for d in dotfiles aiws Notes Sync Data Databases; do printf '%-10s %9s %9s %12s %12s\n' "$d" "$(find ~/"$d"/ | wc -l)" "$(find /share/"$d"/ | wc -l)" "$(du -sk ~/"$d"/ | cut -f1)" "$(du -sk /share/"$d" | cut -f1)"; done
```

Swap the folders for links (the originals stay as `*.pre-share`):

```bash
for d in dotfiles aiws Notes Sync Data Databases; do [ -L ~/"$d" ] || { mv ~/"$d" ~/"$d".pre-share && ln -s /share/"$d" ~/"$d"; }; done; ls -l ~ | grep -- '-> /share'
```

Syncthing's config:

```bash
ST="$HOME/Library/Application Support/Syncthing"; [ -L "$ST" ] || { ditto "$ST" /share/syncthing && mv "$ST" "$ST.pre-share" && ln -s /share/syncthing "$ST"; }; ls -l "$(dirname "$ST")" | grep Syncthing
```

### A8. Point the syncthing folders at /share

```bash
brew services start syncthing; sleep 10; syncthing cli show system | grep -m1 myID      # KT7YHD5-…
```

```bash
for f in default:Sync 3kwz9-vvs4w:Notes aiws:aiws fnaqf-vwtfa:Data zdjao-dvxjy:Databases/DTsync eagjw-fxtkh:Databases/DTPsync; do syncthing cli config folders "${f%%:*}" path set "/share/${f#*:}"; echo "${f%%:*} → $(syncthing cli config folders "${f%%:*}" path get)"; done
```

In the web UI (<http://127.0.0.1:8384>) every folder should rescan and settle on **Up to Date** with no local changes listed.

### A8b. MyBooks too

It sat on the unencrypted `sync` volume. Before the move, fair's `~/Books`, `~/MyBooks` and calibre's library path pointed at lmini's `/Volumes/syncthing/MyBooks/…`, which does not exist on fair. Quit calibre first.

```bash
brew services stop syncthing
```

```bash
ditto /Volumes/sync/MyBooks /share/MyBooks && echo copied
```

```bash
printf '%9s %9s %12s %12s\n' "$(find /Volumes/sync/MyBooks/ | wc -l)" "$(find /share/MyBooks/ | wc -l)" "$(du -sk /Volumes/sync/MyBooks/ | cut -f1)" "$(du -sk /share/MyBooks | cut -f1)"
```

```bash
mv /Volumes/sync/MyBooks /Volumes/sync/MyBooks.pre-share; brew services start syncthing; sleep 10; syncthing cli config folders mfgcu-9r6wj path set /share/MyBooks; syncthing cli config folders mfgcu-9r6wj path get
```

```bash
ln -sfh /share/MyBooks/Books ~/Books; ln -sfh /share/MyBooks/MyBooks ~/MyBooks; ls -l ~/Books ~/MyBooks
```

Calibre's library path (Apple's `sed`: GNU sed is first on the PATH):

```bash
/usr/bin/sed -i '' 's|/Volumes/syncthing/MyBooks|/share/MyBooks|g' ~/Library/Preferences/calibre/global.py.json ~/Library/Preferences/calibre/gui.json; grep -o '"/share/MyBooks[^"]*"' ~/Library/Preferences/calibre/global.py.json | sort -u
```

### A9. Check, then clean up later

- DEVONthink opens every database from `~/Databases`, and its sync runs.
- The Claude app opens `~/aiws` (it will show as `/share/aiws`). Claude Code files fair's sessions under a new project key, `-share-aiws`; the old `-Users-bauerdic-aiws` one can be merged or left.
- Hermes still starts (`~/.hermes` links go through `~/Sync`).

After a few days without trouble:

```bash
trash ~/*.pre-share "$HOME/Library/Application Support/Syncthing.pre-share"
```

## Part B — install lair (from fair)

### B1. The target volume

```bash
diskutil rename beta lair; diskutil info lair | grep -E 'Volume Name|FileVault|Mount Point'
```

### B2. Run the installer

Get the full installer (same version as fair is simplest; a different one works too):

```bash
softwareupdate --list-full-installers | head -5
```

```bash
softwareupdate --fetch-full-installer --full-installer-version 27.2.1
```

Open *Install macOS* from `/Applications`, choose **Show All Disks**, pick **lair**. It asks for a volume owner's password — bauerdic's. It reboots into lair's Setup Assistant when done.

⚠️ On 2026-11-29 this installer, run from fair's Fermilab boot, demanded bauerdic's **smartcard PIN** and rejected it (and installing onto a fresh volume behaved the same). If that happens, **install from Recovery** instead: hold the power button → Options, sign in as bauerdic with a *password* (stop if it asks for a PIN), choose Reinstall macOS onto the lair volume.

### B3. Get past Remote Management without breaking volume ownership

fair is registered for Fermilab's automated enrollment, so lair's Setup Assistant will show **Remote Management**. **Do not** use `workstation/skipmdm.sh` to get past it: that script creates the account by hand with `dscl` (no Secure Token) and touches `.AppleSetupDone` (skips Setup Assistant), which is exactly what left lair with no volume owner on 2026-11-29 — Software Update, FileVault and Startup Security then reject latb's password, and there is no fix from inside lair.

⚠️ **Updated 2026-11-30 (lair, macOS 26) — web search clarified why the old method broke:**
- The **"My computer does not connect to the Internet"** option was removed from Setup Assistant around **macOS 15 Sequoia** (single user report, but it matches lair; Big Sur docs show it working). So the "stay offline" step that worked for ltop on ftop broke with a macOS version bump — it wasn't a mistake.
- More decisive: Apple states an **erased, ABM-registered Mac requires a network connection to activate**, and the **Remote Management pane cannot be skipped** for a device in Apple Business Manager. A forum user confirmed offline setup only began working **after the org removed the Mac from ABM** (not just from MDM). So on macOS 26 the offline / dead-network trick most likely **won't** fall through to a local setup — it stalls at activation.
- lair **shares fair's ABM-registered serial**, so the one *supported* fix (ABM removal) would de-manage fair too — not an option.
- `skipmdm-nouser.sh`'s host-block (DEP hosts → `0.0.0.0`) makes Setup Assistant **hang** on the dead host. **Don't run it as-is.**

Bypasses, least-bad first — all unofficial, **none verified on macOS 26**, reassess with LATB before repeated install attempts:

1. **Block the DEP config hosts at the network/router level** (not `/etc/hosts`, which hangs): on upstream DNS or a firewall, blackhole `iprofiles.apple.com`, `deviceenrollment.apple.com`, `mdmenrollment.apple.com` while leaving Apple **activation** hosts reachable. Setup Assistant activates, the DEP config fetch fails, and it *may* fall through to account creation → `latb` gets a Secure Token. It may instead stall on Remote Management (ABM says the pane can't be skipped), so this is a gamble.
2. The old `.AppleSetupDone` route (`skipmdm.sh`) reliably skips enrollment but creates **no token owner** — the original bug. Not a fix.

If neither works, a token-owning *personal* boot on fair's hardware may not be achievable without Fermilab releasing the serial from ABM (which de-manages fair).

### B4. Setup Assistant

- Account: name `latb`. It becomes lair's first admin and volume owner.
- Apple ID: yours. lair is its own iCloud device; nothing of iCloud is shared with the Fermilab boot.
- FileVault: on (laptop). Keep its recovery key in your password manager — Fermilab's escrow covers only the Fermilab boot.

**Check before Part C** — latb must be a volume owner, or Software Update, FileVault and Startup Security will reject its password:

```bash
sysadminctl -secureTokenStatus latb; diskutil apfs listCryptoUsers /System/Volumes/Data; fdesetup status
```

Want: token ENABLED, latb's GeneratedUID listed as a Volume Owner, FileVault On. On 2026-11-29 the first install (with `skipmdm.sh`) left only an *Installer User* as owner (latb: no token, FileVault Off, `sysadminctl -secureTokenOn` refused with "No existing SEP credential") — there is no fix from inside lair; erase the lair volume and redo Part B, this time via B3's bypass options.

**2026-11-30:** in-place fixes confirmed exhausted. The sole volume owner is the ghost *Installer User* (`BF6F8EF2-…`, no login account, so it cannot authorize `secureTokenOn`), and Recovery **Reset Password** did **not** bootstrap a token for latb. Reinstall per B3 is required.

To switch boots: hold the power button at startup. Set each boot's default under System Settings › General › Startup Disk.

## Part C — on lair (as latb)

### C0. uid 6170

Same procedure as `setup-fair.md` step 0 — give Terminal Full Disk Access, quit other apps, then:

```bash
id -u; dscl . -list /Users UniqueID | grep -w 6170      # current uid; the grep must print nothing
```

```bash
sudo -s
```

```bash
OLD=$(id -u latb); echo $OLD; dscl . -change /Users/latb UniqueID $OLD 6170
```

```bash
find /System/Volumes/Data -xdev -user $OLD -exec chown -h 6170 {} +; stat -f %u /Users/latb      # 6170
```

Primary group 80 (admin), as bauerdic on fair and latb on lmini, so files on `/share` carry the same group from either boot. latb stays in the admin *member list* too (Setup Assistant puts it there; the installer and System Settings only count that list):

```bash
dscl . -change /Users/latb PrimaryGroupID 20 80; dscl . -read /Users/latb PrimaryGroupID; dscl . -read /Groups/admin GroupMembership
```

```bash
shutdown -r now
```

After logging in again (silence from the second command is the good result):

```bash
id -u; find ~ -xdev \( -path ~/Library/Mobile\ Documents -o -path ~/Library/CloudStorage \) -prune -o ! -user 6170 -print 2>/dev/null | head
```

### C1. Hostname

```bash
sudo scutil --set ComputerName lair; sudo scutil --set LocalHostName lair; sudo scutil --set HostName lair; hostname -s
```

`make darwin` picks `.#lair` by this name (`DARWIN_HOSTS` in the Makefile).

### C2. Command Line Tools, Rosetta, Homebrew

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
eval "$(/opt/homebrew/bin/brew shellenv)"
```

### C3. Nix — its own store, under another name

Fair's encrypted "Nix Store" volume is in the same container, and its daemon unlocks it **by name**. lair's must have a different one:

```bash
curl -sSf -L https://install.lix.systems/lix | sh -s -- install macos --volume-label "Nix Store lair"
```

```bash
diskutil info "Nix Store lair" | grep -E 'Volume Name|Mount Point'; plutil -p /Library/LaunchDaemons/org.nixos.darwin-store.plist | grep unlockVolume
```

The second line must say `"Nix Store lair"`. Open a new terminal tab and re-run the `brew shellenv` line.

### C4. /share on lair

```bash
grep -qx share /etc/synthetic.conf || printf 'share\n' | sudo tee -a /etc/synthetic.conf; sudo /System/Library/Filesystems/apfs.fs/Contents/Resources/apfs.util -t; ls -ld /share
```

The same passphrase as on fair, into the System keychain (see A3):

```bash
read -rs "P?share passphrase: "; echo; sudo security add-generic-password -a share -s share -U -w "$P" /Library/Keychains/System.keychain; unset P
```

```bash
sudo security find-generic-password -a share -s share /Library/Keychains/System.keychain | grep keychain:      # /Library/Keychains/System.keychain
```

The same fstab line as on fair (A4):

```bash
U=$(diskutil info share | awk '/Volume UUID/{print $3}'); echo "$U"; grep -q "$U" /etc/fstab || echo "UUID=$U /share apfs rw,noauto" | sudo tee -a /etc/fstab; cat /etc/fstab
```

Mount it once by hand (the dotfiles needed for the daemon are on it):

```bash
sudo sh -c 'security find-generic-password -a share -s share -w /Library/Keychains/System.keychain | diskutil apfs unlockVolume share -mountpoint /share -stdinpassphrase'; mount | grep ' on /share '
```

### C5. The links in latb's home

```bash
for d in dotfiles aiws Notes Sync Data Databases; do [ -e ~/"$d" ] || ln -s /share/"$d" ~/"$d"; done; ln -sfh /share/MyBooks/Books ~/Books; ln -sfh /share/MyBooks/MyBooks ~/MyBooks; ls -l ~ | grep -- '-> /share'
```

```bash
ls ~/dotfiles/machines/lair-darwin.nix ~/aiws/CLAUDE.md
```

### C6. Move stock /etc files aside, first nix-darwin switch

```bash
for f in /etc/zshrc /etc/bashrc /etc/zshenv; do [ -f "$f" ] && [ ! -L "$f" ] && sudo mv "$f" "$f.before-nix-darwin"; done; ls /etc/*.before-nix-darwin
```

```bash
cd ~/dotfiles && sudo nix --extra-experimental-features 'nix-command flakes' run nix-darwin/master#darwin-rebuild -- switch --flake .#lair
```

The same traps as on fair (`setup-fair.md` step 6): `/etc/nix/nix.conf` from the installer, casks whose app is already there. From now on it is `make darwin` in `~/dotfiles`.

⚠️ The switch installs DEVONthink. **Do not open it** — see C11.

Then check the daemon took over `/share` and survives a reboot:

```bash
sudo shutdown -r now
```

```bash
mount | grep ' on /share '; tail -3 /Library/Logs/share-mount.log
```

### C7. Tailscale

Install the standalone app by hand (as on fair): Start at login, Install CLI, Allow local network access, no exit node offered. In the admin console, delete the stale node `lair` (the M2 Air, gone since 2026-10-11) **first**, so the new one gets the plain name; disable key expiry.

### C8. Syncthing — the shared identity

```bash
ST="$HOME/Library/Application Support/Syncthing"; mkdir -p "$(dirname "$ST")"; [ -e "$ST" ] || ln -s /share/syncthing "$ST"; ls -l "$(dirname "$ST")" | grep Syncthing
```

```bash
brew services start syncthing; sleep 10; syncthing cli show system | grep -m1 myID      # KT7YHD5-…, the same as in fair's boot
```

The web UI must show the same folders at `/share/…`, all Up to Date. If it shows a **new** device ID, stop it at once (`brew services stop syncthing`) — the link is wrong and it made a fresh config.

### C9. ssh key and GitHub

```bash
ssh-keygen -t ed25519 -C "latb@lair $(date +%Y-%m-%d)"
```

```bash
gh auth login --hostname github.com --git-protocol ssh --web --skip-ssh-key
```

```bash
gh ssh-key add ~/.ssh/id_ed25519.pub --title "lair ($(date +%Y-%m-%d))"
```

```bash
cat ~/.ssh/id_ed25519.pub       # for lmini's authorized_keys and the SSH-key inventory note
```

### C10. Claude Code

```bash
cd ~/aiws && claude             # log in
```

`~/.claude` is per home, so lair's private Claude memory starts empty.

### C11. DEVONthink

The databases in `~/Databases` are the same files fair's boot uses, so lair opens them directly — nothing to seed. Do it with Claude on lmini: open one database first, check its sync store settings, then the rest. lair needs its own DEVONthink licence activation.

### C12. Permissions and defaults (GUI)

As `setup-fair.md` step 15: Finicky as default browser, Karabiner (driver + Input Monitoring), Accessibility for PopClip, LaunchBar, Leader Key, Rex.app opened once. Remote Login off.

## Afterwards (Claude, from lmini)

lair's key into lmini's `authorized_keys` and the SSH-key inventory; fleet catalog row (fair's row gains the lair boot); MEMORY.md hosts table; the `lair` notes in old daily logs mean the M2 Air.
