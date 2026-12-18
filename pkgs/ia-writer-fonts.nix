# iA Writer Mono S, Duo S, Quattro S — the static TTF cuts, SIL OFL 1.1.
# nixpkgs has ia-writer-mono/-duospace/-quattro, but they install the variable
# Mono ("… V"), the 2018 Duospace OTFs and Quattro static+variable — other family
# names. This installs exactly the 12 static files (same as iA's download zip).
# To bump: new rev from iaolo/iA-Fonts, then  nix flake prefetch github:iaolo/iA-Fonts/<rev>
{ lib, stdenvNoCC, fetchFromGitHub }:

stdenvNoCC.mkDerivation {
  pname = "ia-writer-fonts";
  version = "0-unstable-2026-10-02";

  src = fetchFromGitHub {
    owner = "iaolo";
    repo = "iA-Fonts";
    rev = "c6588670c71e9ac628acc27b72cde4bf12726b7f";
    hash = "sha256-E/PA5cqZmRbaBYKJ/99YYhF/lgN6Stl/QoqTNLRI9bw=";
  };

  installPhase = ''
    runHook preInstall
    install -Dm644 -t $out/share/fonts/truetype \
      "iA Writer Mono/Static/"*.ttf \
      "iA Writer Duo/Static/"*.ttf \
      "iA Writer Quattro/Static/"*.ttf
    runHook postInstall
  '';

  meta = {
    description = "iA Writer Mono, Duo and Quattro (static S cuts)";
    homepage = "https://github.com/iaolo/iA-Fonts";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
}
