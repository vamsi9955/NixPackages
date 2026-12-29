{
  lib,
  stdenv,
  callPackage,
  fetchFromGitHub,
  python312,
  makeWrapper,
  # Defaults allow standalone `nix-build`; pass locked flake inputs from flake.nix later
  pyproject-nix ? builtins.getFlake "github:pyproject-nix/pyproject.nix",
  uv2nix ? builtins.getFlake "github:pyproject-nix/uv2nix",
  pyproject-build-systems ? builtins.getFlake "github:pyproject-nix/build-system-pkgs",
}:

let
  pname = "yamtrack";
  version = "0.27.0";

  src = fetchFromGitHub {
    owner = "FuzzyGrim";
    repo = "Yamtrack";
    rev = "v${version}";
    # Step 1: Run nix-build once to get the SRI hash for v0.26.3 and paste it here
    hash = "sha256-LOWSD1xGJCC/i5lJvpHlU5N4j2Y46tCfYy7DAP4cP2E=";
  };

  workspace = uv2nix.lib.workspace.loadWorkspace {
    workspaceRoot = src;
  };

  overlay = workspace.mkPyprojectOverlay {
    sourcePreference = "wheel";
  };

  # Add any legacy sdists from uv.lock that fail with `No module named 'setuptools'`
  setuptoolsDeps = [ ];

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

  python = python312;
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
in
stdenv.mkDerivation {
  inherit pname version src;

  nativeBuildInputs = [ makeWrapper ];

  postPatch = ''
    substituteInPlace src/config/settings.py \
      --replace-fail \
        'Path(BASE_DIR / "db").mkdir(parents=True, exist_ok=True)' \
        '(Path(BASE_DIR / "db").mkdir(parents=True, exist_ok=True) if not str(BASE_DIR).startswith("/nix/store") else None)'

    substituteInPlace src/config/settings.py \
      --replace-fail \
        '"NAME": BASE_DIR / "db" / "db.sqlite3",' \
        '"NAME": config("DB_PATH", default=str(BASE_DIR / "db" / "db.sqlite3")),'
  '';

  buildPhase = ''
    runHook preBuild
    export DJANGO_SETTINGS_MODULE=config.settings
    export SECRET=build-secret-not-real
    cd src
    ${venv}/bin/python manage.py collectstatic --noinput
    cd ..
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib/yamtrack $out/bin
    cp -r src/. $out/lib/yamtrack/
    chmod +x $out/lib/yamtrack/manage.py

    makeWrapper ${venv}/bin/python $out/bin/yamtrack-manage \
      --add-flags "$out/lib/yamtrack/manage.py" \
      --prefix PYTHONPATH : "$out/lib/yamtrack"
    runHook postInstall
  '';

  passthru = {
    # Keeps services.yamtrack (gunicorn & celery) working with no module changes
    pythonEnv = venv;
    inherit venv pythonSet;
  };

  meta = with lib; {
    description = "Self-hosted media tracker";
    homepage = "https://github.com/FuzzyGrim/Yamtrack";
    license = licenses.agpl3Only;
    platforms = platforms.linux;
    mainProgram = "yamtrack-manage";
  };
}
