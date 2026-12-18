# OpenMono (Anomaly / OpenCode): a custom Iosevka build, 90 styles, SIL OFL 1.1.
# Not in nixpkgs or Homebrew as of 2026-12-17, so packaged here from the GitHub release.
# Installs the TTFs only (the zip also carries WOFF2 for the web).
# Siblings on the same release page: OpenMonoNerd-<v>.zip, OpenMonoKinky-<v>.zip.
# To bump: change version, then  nix store prefetch-file <url>  for the hash.
{ lib, stdenvNoCC, fetchurl, unzip }:

stdenvNoCC.mkDerivation rec {
  pname = "openmono";
  version = "1.002";

  src = fetchurl {
    url = "https://github.com/anomalyco/openmono/releases/download/v${version}/OpenMono-${version}.zip";
    hash = "sha256-KwfTgROJPYysY5irBdJ/Ngq1BdCkE+sYNN8No97RYTs=";
  };

  nativeBuildInputs = [ unzip ];
  sourceRoot = "OpenMono-${version}";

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
