# Adobe Minion Pro (all optical sizes: Caption, Subhead, Display; Cond widths).
# Commercial font and this repo is public, so the zip is NOT in git: requireFile
# pins its hash and `make darwin` adds the zip to the nix store first, from
# ~/Sync/_software/fonts/minion-pro-font.zip (syncthing; 2015, 9.2 MB).
{ lib, stdenvNoCC, requireFile, unzip }:

stdenvNoCC.mkDerivation {
  pname = "minion-pro";
  version = "2015";

  src = requireFile {
    name = "minion-pro-font.zip";
    hash = "sha256-2iXK/LePvuwMCNzeBCm53z1h5IlBrvFlz/QZ6et6Mow=";
    message = ''
      Minion Pro is licensed and not fetched. Add the zip to the nix store:
        nix-store --add-fixed sha256 ~/Sync/_software/fonts/minion-pro-font.zip
    '';
  };

  nativeBuildInputs = [ unzip ];
  sourceRoot = "minion-pro";

  installPhase = ''
    runHook preInstall
    install -Dm644 -t $out/share/fonts/truetype *.ttf
    runHook postInstall
  '';

  meta = {
    description = "Adobe Minion Pro";
    license = lib.licenses.unfree;
    platforms = lib.platforms.all;
  };
}
