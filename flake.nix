{
  description = "tech-radar: github-discovery picks on a Thoughtworks-style Technology Radar (QML)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      qtenv = pkgs.qt6.env "tech-radar-qt" [
        pkgs.qt6.qtdeclarative
        pkgs.qt6.qtwayland
        pkgs.qt6.qtsvg
        pkgs.qt6.qtimageformats
      ];
      # qtenv/bin/qml is a symlink into qtdeclarative, so Qt never sees the env's qt.conf:
      # import and plugin paths must be exported explicitly.
      qtEnvVars = ''
        export QML_IMPORT_PATH=${qtenv}/lib/qt-6/qml
        export QT_PLUGIN_PATH=${qtenv}/lib/qt-6/plugins
        export QML_XHR_ALLOW_FILE_READ=1
        export QT_FORCE_STDERR_LOGGING=1   # otherwise QML errors go to journald
      '';
      gui = pkgs.writeShellScriptBin "tech-radar-gui" ''
        ${qtEnvVars}
        root="''${TECH_RADAR_ROOT:-$PWD}"
        exec ${qtenv}/bin/qml "$root/qml/Main.qml" -- "$@"
      '';
      classify = pkgs.writeShellScriptBin "tech-radar-classify" ''
        root="''${TECH_RADAR_ROOT:-$PWD}"
        exec ${pkgs.python3}/bin/python3 "$root/backend/classify.py" "$@"
      '';
    in {
      packages.${system} = { inherit gui classify; default = gui; };
      apps.${system} = {
        gui = { type = "app"; program = "${gui}/bin/tech-radar-gui"; };
        classify = { type = "app"; program = "${classify}/bin/tech-radar-classify"; };
        default = self.apps.${system}.gui;
      };
      devShells.${system}.default = pkgs.mkShell {
        packages = [ qtenv pkgs.python3 ];
        shellHook = qtEnvVars;
      };
    };
}
