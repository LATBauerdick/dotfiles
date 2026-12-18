# Adobe Minion Pro (all optical sizes: Caption, Subhead, Display; Cond widths).
# Commercial font and this repo is public, so the zip is NOT in git: requireFile
# pins its hash and each Mac adds the zip to its nix store once, before `make darwin`:
#   nix-store --add-fixed sha256 minion-pro-font.zip
# The zip (2015, 9.2 MB) is kept in ~/aiws/minion-pro-font.zip.
{ lib, stdenvNoCC, requireFile, unzip }:

stdenvNoCC.mkDerivation {
  pname = "minion-pro";
  version = "2015";

  src = requireFile {
    name = "minion-pro-font.zip";
    hash = "sha256-2iXK/LePvuwMCNzeBCm53z1h5IlBrvFlz/QZ6et6Mow=";
    message = ''
      Minion Pro is licensed and not fetched. Add the zip to the nix store:
        nix-store --add-fixed sha256 ~/aiws/minion-pro-font.zip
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
