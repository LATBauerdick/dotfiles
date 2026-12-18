# OpenMono (Anomaly / OpenCode): a custom Iosevka build, SIL OFL 1.1.
# Not in nixpkgs or Homebrew as of 2026-12-17, so packaged here from the GitHub release.
# Installs the TTFs only (the zips also carry WOFF2 for the web).
#   variant = ""      → "OpenMono", 90 styles (9 weights × 5 widths × italic)
#   variant = "Nerd"  → "OpenMono Nerd", 8 styles with the Nerd Fonts icons, for terminals
# A third zip on the release page, OpenMonoKinky-<v>.zip, is not wired up (no hash here).
# To bump: change version, then  nix store prefetch-file <url>  for each hash.
{ lib, stdenvNoCC, fetchurl, unzip, variant ? "" }:

let
  hashes = {
    ""     = "sha256-KwfTgROJPYysY5irBdJ/Ngq1BdCkE+sYNN8No97RYTs=";
    "Nerd" = "sha256-d+y+P6KSSFQ7Z5+KnbsWcHB0ND3+BvtCvSM/tdEVSeo=";
  };
  family = "OpenMono${variant}";
in
stdenvNoCC.mkDerivation rec {
  pname = lib.toLower family;
  version = "1.002";

  src = fetchurl {
    url = "https://github.com/anomalyco/openmono/releases/download/v${version}/${family}-${version}.zip";
    hash = hashes.${variant};
  };

  nativeBuildInputs = [ unzip ];
  sourceRoot = "${family}-${version}";

  installPhase = ''
    runHook preInstall
    install -Dm644 -t $out/share/fonts/truetype ttf/*.ttf
    runHook postInstall
  '';

  meta = {
    description = "Monospace family for code and terminals, built on Iosevka";
    homepage = "https://github.com/anomalyco/openmono";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
}
