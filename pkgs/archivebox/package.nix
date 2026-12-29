{
  lib,
  stdenv,
  callPackage,
  fetchFromGitHub,
  python313,
  # Defaults allow standalone `nix-build`; pass locked flake inputs from flake.nix later
  pyproject-nix ? builtins.getFlake "github:pyproject-nix/pyproject.nix",
  uv2nix ? builtins.getFlake "github:pyproject-nix/uv2nix",
  pyproject-build-systems ? builtins.getFlake "github:pyproject-nix/build-system-pkgs",
}:

let
  pname = "archivebox";
  version = "0.9.77";

  src = fetchFromGitHub {
    owner = "ArchiveBox";
    repo = "ArchiveBox";
    rev = "v${version}";
    hash = "sha256-WMFanzQzX6hcIHMM351d6EpEFSBmBEbEpfgmA3UtfV0=";
  };

  workspace = uv2nix.lib.workspace.loadWorkspace {
    workspaceRoot = src;
  };

  overlay = workspace.mkPyprojectOverlay {
    sourcePreference = "wheel";
  };

  # Legacy sdists in uv.lock missing a PEP-517 [build-system] declaration
  setuptoolsDeps = [
    "atomicwrites"
    "base32-crockford"
  ];

  pyprojectOverrides =
    final: prev:
    lib.genAttrs (lib.filter (name: prev ? ${name}) setuptoolsDeps) (
      name:
      prev.${name}.overrideAttrs (old: {
        nativeBuildInputs =
          (old.nativeBuildInputs or [ ])
          ++ final.resolveBuildSystem {
            setuptools = [ ];
          };
      })
    );

  python = python313;
  pythonSet =
    (callPackage pyproject-nix.build.packages {
      inherit python;
    }).overrideScope
      (
        lib.composeManyExtensions [
          pyproject-build-systems.overlays.default
          overlay
          pyprojectOverrides
        ]
      );

  venv = pythonSet.mkVirtualEnv "${pname}-env" workspace.deps.default;

  inherit (callPackage pyproject-nix.build.util { }) mkApplication;

  app = mkApplication {
    inherit venv;
    package = pythonSet.archivebox;
  };
in
stdenv.mkDerivation {
  inherit pname version src;

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    ln -s ${app}/bin/* $out/bin/
    runHook postInstall
  '';

  passthru = {
    inherit venv pythonSet;
  };

  meta = with lib; {
    description = "Open source self-hosted web archiving";
    homepage = "https://github.com/ArchiveBox/ArchiveBox";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "archivebox";
  };
}
