{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
}:

buildNpmPackage rec {
  pname = "omni-tools";
  # Make sure this version string matches what nix-update expects!
<<<<<<< HEAD
  version = "0.7.0-unstable-2026-10-24";
=======
  version = "0.7.0-unstable-2026-12-28"; 
>>>>>>> ce5ddf720446822da7d2febe1305c43f5cfde03d

  src = fetchFromGitHub {
    owner = "iib0011";
    repo = "omni-tools";
    rev = "68a829117985879d5d3da915bb0196d32068e705";
    hash = "sha256-iB6nIhT9e8CVilBYUlbSxoP9XvrkZxH0xO9sC2eYKyk=";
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
