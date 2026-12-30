{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  alsa-lib,
  dbus,
  fontconfig,
  libglvnd,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxkbcommon,
  libxrandr,
  vulkan-loader,
  wayland,
}:

let
  runtimeLibs = [
    alsa-lib
    dbus
    fontconfig
    libglvnd
    libx11
    libxcb
    libxcursor
    libxi
    libxkbcommon
    libxrandr
    vulkan-loader
    wayland
    stdenv.cc.cc.lib
  ];
in
stdenv.mkDerivation {
  pname = "solidcraft";
  version = "0.77.0";

  src = fetchurl {
    url = "https://github.com/tangency-labs/solidcraft/releases/download/v0.77.0/solidcraft-0.77.0-linux-x86_64.tar.gz";
    # Step 1: Run nix-build once to get the real SRI hash and paste it here
    hash = "sha256-7JaA6zqinywE19kOi4gpAbohp3sCYQGr8oA7+dlHfDA=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = runtimeLibs;

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out
    cp -r ./* $out/

    # Wrap executables so dlopen'd Wayland/X11/Vulkan/OpenGL libs & NixOS GPU drivers are found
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
    ];
    mainProgram = "solidcraft";
    platforms = [ "x86_64-linux" ];
  };
}
