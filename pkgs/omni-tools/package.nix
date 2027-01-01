{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
}:

buildNpmPackage rec {
  pname = "omni-tools";
  # Make sure this version string matches what nix-update expects!
  version = "0.7.0-unstable-2026-12-31";

  src = fetchFromGitHub {
    owner = "iib0011";
    repo = "omni-tools";
    rev = "ea7c58331f865c2b3fa3c6aaaa538854aeea2bb5";
    hash = "sha256-PwhGnsT8gZMJLXmCTlx7TqQQY5CSuM5WXA8zNrLxR4s=";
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
