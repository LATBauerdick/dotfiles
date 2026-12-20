# Lyrion Music Server from its 9.2 development branch (public/9.2), 2026-12-13.
# Why: TIDAL delivers Hi-Res FLAC only as MPEG-DASH, and the server can play that
# since LMS-Community/slimserver#1743 (merged into public/9.2 on 2026-12-01); the
# released 9.1.1 in nixpkgs cannot, so its TIDAL plugin stops at CD quality.
# Remove this file once nixpkgs carries a release with Slim/Player/Protocols/DASH.pm
# (9.2.0 or later) -- an overlay left behind pins the server to this commit, as the
# 8.3.0 pin removed in 978d3da did for three years.
# To move the pin: git ls-remote https://github.com/LMS-Community/slimserver refs/heads/public/9.2
# and  nix flake prefetch github:LMS-Community/slimserver/<rev>  for the hash.
self: super: {

slimserver = super.slimserver.overrideAttrs (old: {
  version = "9.2.0-dev-2026-12-13";
  # the store name too, so the path says what it holds (the 8.3.0 pin hid under "9.1.1")
  name = builtins.replaceStrings [ old.version ] [ "9.2.0-dev-2026-12-13" ] old.name;
  src = super.fetchFromGitHub {
      owner = "LMS-Community";
      repo = "slimserver";
      rev = "6d68cd9a59139bb5ac84357d99c4785de4615fd3";
      hash = "sha256-FSZP6CYUv2pCIrOpDzqp2PPKumyewMecqmtVxemF4cw=";
    };
  # ShairTunes2W (AirPlay into Lyrion, 2026-12-19) needs Crypt::PK::RSA. It tries the
  # system's first; its bundled CryptX.so stops at perl 5.40 and fails on 5.42
  # ("Attempt to reload CryptX.pm aborted"). Keep this when the 9.2 pin above goes.
  buildInputs = old.buildInputs ++ [ super.perlPackages.CryptX ];
  });
}
