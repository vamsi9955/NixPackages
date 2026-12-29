{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
}:

buildNpmPackage rec {
  pname = "omni-tools";
  # Make sure this version string matches what nix-update expects!
  version = "0.7.0-unstable-2026-12-29";

  src = fetchFromGitHub {
    owner = "iib0011";
    repo = "omni-tools";
    rev = "7364183ec412a8079228c56ca9e6c9e47b400ea9";
    hash = "sha256-pywnogD2nlRyVuHBmYp8+0HQ43QZzP0tPv6FgTWFSPw=";
  };

  npmDepsHash = "sha256-TPCrMwMGEJB3AquXyB+Ypl2dpgSH8QXK+UX+HSd9BkY=";

  # Skip native addon install scripts (e.g. react-pdf's unused Node-only `canvas` dep)
  npmRebuildFlags = [ "--ignore-scripts" ];

  # This phase safely edits the file in-place before the build starts.
  # When Vite calls execSync(), it will run our echo command instead of git.
  postPatch = ''
    substituteInPlace vite.config.ts \
      --replace-warn "git rev-parse --short HEAD" "echo ${builtins.substring 0 7 src.rev}"
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/omni-tools
    cp -r dist/* $out/share/omni-tools/

    runHook postInstall
  '';

  meta = {
    description = "Self-hosted collection of powerful web-based tools";
    homepage = "https://github.com/iib0011/omni-tools";
  };
}
