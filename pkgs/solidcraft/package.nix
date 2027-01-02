{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  dbus,
  libglvnd,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxkbcommon,
  vulkan-loader,
  wayland,
}:

let
  runtimeLibs = [
    dbus
    libglvnd
    libx11
    libxcb
    libxcursor
    libxi
    libxkbcommon
    vulkan-loader
    wayland
    stdenv.cc.cc.lib
  ];
in
stdenv.mkDerivation {
  pname = "solidcraft";
  version = "0.80.0";

  src = fetchurl {
    url = "https://github.com/tangency-labs/solidcraft/releases/download/v0.80.0/solidcraft-0.80.0-linux-x86_64.tar.gz";
    # Keep the verified SRI hash you already generated
    hash = "sha256-pI7xV0ny31fPylSbntWp91R6W5S7uWM9VWhoPz+F0nI=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = runtimeLibs;

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out
    cp -r bin lib share $out/

    # Wrap executables so dlopen'd Wayland/X11/Vulkan/OpenGL/D-Bus libs & NixOS GPU drivers are found
    for bin in $out/bin/*; do
      if [ -f "$bin" ] && [ ! -L "$bin" ] && [ -x "$bin" ]; then
        wrapProgram "$bin" \
          --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}:/run/opengl-driver/lib" \
          --prefix XDG_DATA_DIRS : "/run/opengl-driver/share"
      fi
    done

    # Fix any hardcoded /usr/bin paths in bundled desktop entries
    if [ -d "$out/share/applications" ]; then
      for desktop in "$out/share/applications"/*.desktop; do
        [ -f "$desktop" ] && substituteInPlace "$desktop" --replace-quiet "/usr/bin/" "$out/bin/"
      done
    fi

    runHook postInstall
  '';

  meta = with lib; {
    description = "Open-source parametric 3D CAD application built in Rust";
    homepage = "https://github.com/tangency-labs/solidcraft";
    license = with licenses; [
      mit
      asl20
      ofl
    ];
    mainProgram = "solidcraft";
    platforms = [ "x86_64-linux" ];
  };
}
