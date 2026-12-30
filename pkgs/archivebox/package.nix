{
  lib,
  stdenv,
  callPackage,
  fetchFromGitHub,
  makeWrapper,
  python313,
  # Runtime tools expected by ArchiveBox 0.9.x / abxpkg
  bash,
  coreutils,
  findutils,
  gnugrep,
  gnused,
  procps,
  unzip,
  curl,
  wget,
  git,
  ripgrep,
  chromium,
  yt-dlp,
  ffmpeg,
  tesseract,
  poppler-utils,
  imagemagick,
  libjxl,
  nodejs,
  uv,
  sonic-server,
  # Feature toggles
  withSonic ? true,
  # Defaults allow standalone `nix-build`; pass locked flake inputs later to avoid GitHub API hits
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
    )
    // lib.optionalAttrs (prev ? abx-plugins) {
      abx-plugins = prev.abx-plugins.overrideAttrs (old: {
        postFixup = (old.postFixup or "") + ''
          ${python.interpreter} - <<'PY'
          import json, os, re, shutil
          from pathlib import Path

          out = Path(os.environ["out"])
          runtime_path = "${lib.makeBinPath runtimeDeps}"

          # 1. Restore the runner stripped by patchShebangs on `env -S`
          for path in out.glob("lib/python*/site-packages/abx_plugins/plugins/**/*"):
              if not path.is_file() or path.is_symlink() or path.suffix == ".pyc":
                  continue
              with path.open("rb") as f:
                  first = f.readline()
                  if not first.startswith(b"#!") or b"/bin/env -S" not in first:
                      continue
                  rest = f.read()

              line = first.decode("utf-8", "surrogateescape")
              stripped = line.rstrip("\r\n")
              eol = line[len(stripped):]

              if re.search(r"bin/env -S[ \t]+run --script[ \t]*$", stripped):
                  new_stripped = re.sub(
                      r"(bin/env -S)[ \t]+run --script[ \t]*$",
                      r"\1 uv run --script",
                      stripped,
                  )
              else:
                  new_stripped = re.sub(
                      r"(bin/env -S)[ \t]+run --script(?=[ \t]+)",
                      r"\1 abxpkg run --script",
                      stripped,
                  )

              if new_stripped != stripped:
                  path.write_bytes(
                      (new_stripped + eol).encode("utf-8", "surrogateescape") + rest
                  )

          # 2. Switch matching required_binaries to env-only without exact version pins
          # Force env-only for binaries whose upstream config omits "env"
          always_env = {
              "{NODE_BINARY}": "node",
              "{CHROME_BINARY}": "chromium",
          }

          for cfg_path in out.glob(
              "lib/python*/site-packages/abx_plugins/plugins/*/config.json"
          ):
              data = json.loads(cfg_path.read_text())
              props = data.get("properties", {})
              changed = False

              for entry in data.get("required_binaries", []):
                  name = entry.get("name", "")
                  if name in always_env:
                      if shutil.which(always_env[name], path=runtime_path):
                          entry["binproviders"] = "env"
                          entry["min_version"] = None
                          entry["max_version"] = None
                          changed = True
                      continue

                  raw_provs = entry.get("binproviders") or ""
                  if isinstance(raw_provs, list):
                      provs = [str(p).strip() for p in raw_provs if str(p).strip()]
                  else:
                      provs = [p.strip() for p in str(raw_provs).split(",") if p.strip()]
                  if "env" not in provs:
                      continue

                  candidate = name
                  if name.startswith("{") and name.endswith("}"):
                      prop = props.get(name[1:-1]) if isinstance(props, dict) else None
                      default_val = prop.get("default") if isinstance(prop, dict) else None
                      candidate = (
                          Path(default_val).name
                          if isinstance(default_val, str) and default_val
                          else ""
                      )

                  if candidate and shutil.which(candidate, path=runtime_path):
                      entry["binproviders"] = "env"
                      entry["min_version"] = None
                      entry["max_version"] = None
                      changed = True

              if changed:
                  cfg_path.write_text(json.dumps(data, indent=2) + "\n")
          PY
        '';
      });
    };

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

  runtimeDeps = [
    bash
    coreutils
    findutils
    gnugrep
    gnused
    procps
    unzip
    curl
    wget
    git
    ripgrep
    chromium
    yt-dlp
    ffmpeg
    tesseract
    poppler-utils
    imagemagick
    libjxl
    nodejs
    uv
  ]
  ++ lib.optional withSonic sonic-server;
in
stdenv.mkDerivation {
  inherit pname version src;

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;

  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    for bin in ${app}/bin/*; do
      makeWrapper "$bin" "$out/bin/$(basename "$bin")" \
        --prefix PATH : "${lib.makeBinPath runtimeDeps}:${venv}/bin"
    done
    runHook postInstall
  '';

  passthru = {
    inherit
      venv
      pythonSet
      runtimeDeps
      src
      ;
  };

  meta = with lib; {
    description = "Open source self-hosted web archiving";
    homepage = "https://github.com/ArchiveBox/ArchiveBox";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "archivebox";
  };
}
