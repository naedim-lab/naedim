{
  description = "Naedim: smart white cane app, firmware and system tests";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs {
          inherit system;
          config = {
            android_sdk.accept_license = true;
            allowUnfreePredicate = pkg:
              builtins.any (prefix: pkgs.lib.hasPrefix prefix (pkgs.lib.getName pkg)) [
                "android" "build-tools" "cmake" "cmdline-tools" "emulator" "ndk"
                "platform-tools" "platforms" "system-image" "tools"
              ];
          };
        };

        android = pkgs.androidenv.composeAndroidPackages {
          platformVersions = [ "37.0" "36" "35" "34" ];
          buildToolsVersions = [ "36.0.0" "35.0.0" "34.0.0" ];
          includeNDK = true;
          ndkVersions = [ "28.2.13676358" ];
          cmakeVersions = [ "3.22.1" ];
        };
        sdkRoot = "${android.androidsdk}/libexec/android-sdk";

        emulator = pkgs.androidenv.composeAndroidPackages {
          platformVersions = [ "36" ];
          buildToolsVersions = [ "36.0.0" ];
          includeEmulator = true;
          includeSystemImages = true;
          systemImageTypes = [ "google_apis" ];
          abiVersions = [ "arm64-v8a" ];
        };

        # Use Xcode on macOS to avoid Nix LLVM sanitizer hangs during dyld initialization.
        common = [ pkgs.flutter pkgs.jdk17 pkgs.just pkgs.python3 pkgs.ruff pkgs.clang-tools ]
          ++ pkgs.lib.optionals (!pkgs.stdenv.hostPlatform.isDarwin) [ pkgs.clang ];

        # Resolve Arduino tool directories from the main checkout so its worktrees share downloads and libraries.
        firmwareShellHook = ''
          repo=$PWD
          while [ "$repo" != / ] && ! { [ -f "$repo/flake.nix" ] && [ -d "$repo/firmware" ]; }; do
            repo=$(dirname "$repo")
          done
          common=$(git -C "$repo" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)
          if [ "''${common##*/}" = .git ] && [ -d "''${common%/.git}/firmware" ]; then
            repo=''${common%/.git}
          fi
          unset common
          if [ "$repo" != / ]; then
            export ARDUINO_DIRECTORIES_DATA="''${ARDUINO_DIRECTORIES_DATA:-$repo/.tools/arduino/data}"
            export ARDUINO_DIRECTORIES_DOWNLOADS="''${ARDUINO_DIRECTORIES_DOWNLOADS:-$repo/.tools/arduino/downloads}"
            export ARDUINO_DIRECTORIES_USER="''${ARDUINO_DIRECTORIES_USER:-$repo/.tools/arduino/user}"
          fi
          unset repo
          export ARDUINO_BOARD_MANAGER_ADDITIONAL_URLS="''${ARDUINO_BOARD_MANAGER_ADDITIONAL_URLS:-https://espressif.github.io/arduino-esp32/package_esp32_index.json}"
        '';

        # Use native Arduino tools on Apple Silicon because the downloaded binaries require Rosetta.
        arduinoCtags = pkgs.stdenv.mkDerivation {
          pname = "arduino-ctags";
          version = "5.8-arduino-740e75e";
          src = pkgs.fetchFromGitHub {
            owner = "arduino";
            repo = "ctags";
            rev = "740e75e1dca4adaaae8e66f16fc1573220235107";
            hash = "sha256-ne0+/rTTBbhvFMc2fAc0m8fIVN5SI5AXAAX84HkGiIw=";
          };
          nativeBuildInputs = [ pkgs.autoconf ];
          preConfigure = "autoconf && autoheader";
          installPhase = "install -Dm755 ctags $out/bin/ctags";
        };
        bossac = pkgs.stdenv.mkDerivation {
          pname = "bossac-arduino";
          version = "1.9.1-arduino2";
          src = pkgs.fetchFromGitHub {
            owner = "arduino";
            repo = "BOSSA";
            rev = "1.9.1-arduino2";
            hash = "sha256-sBJ6QMd7cTClDnGCeOU0FT6IczEjqqRxCD7kef5GuY8=";
          };
          postPatch = ''
            substituteInPlace Makefile \
              --replace-fail '$(shell git describe --tags --dirty)' 1.9.1-arduino2 \
              --replace-fail '-arch x86_64 -mmacosx-version-min=10.9' ""
          '';
          buildPhase = "make bin/bossac CXXFLAGS=-Wno-error";
          installPhase = "install -Dm755 bin/bossac $out/bin/bossac";
        };
        nativeArduinoTools = pkgs.stdenv.hostPlatform.isDarwin && pkgs.stdenv.hostPlatform.isAarch64;
        nativeArduinoHook = pkgs.lib.optionalString nativeArduinoTools ''
          export ARDUINO_COMPILER_PATH="''${ARDUINO_COMPILER_PATH:-${pkgs.gcc-arm-embedded}/bin/}"
          export ARDUINO_CTAGS_PATH="''${ARDUINO_CTAGS_PATH:-${arduinoCtags}/bin/}"
          export BOSSAC_PATH="''${BOSSAC_PATH:-${bossac}/bin}"
        '';

        darwinShellHook = pkgs.lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
          if [[ $- == *i* ]]; then
            export SHELL=${pkgs.zsh}/bin/zsh
            exec "$SHELL"
          fi
        '';
      in {
        devShells.default = pkgs.mkShellNoCC {
          packages = common;
          JAVA_HOME = pkgs.jdk17.home;
          shellHook = ''
            unset DEVELOPER_DIR SDKROOT
          '' + darwinShellHook;
        };

        devShells.firmware = pkgs.mkShellNoCC {
          packages = common ++ [ pkgs.arduino-cli ];
          JAVA_HOME = pkgs.jdk17.home;
          shellHook = ''
            unset DEVELOPER_DIR SDKROOT
          '' + firmwareShellHook + nativeArduinoHook + darwinShellHook;
        };

        packages.android-emulator = emulator.androidsdk;

        devShells.android = pkgs.mkShellNoCC {
          packages = common ++ [
            android.androidsdk
            (pkgs.writeShellScriptBin "run-emulator" ''
              sdk=$(nix build --no-link --print-out-paths ${self}#android-emulator) || exit 1
              root=$sdk/libexec/android-sdk
              export ANDROID_SDK_ROOT=$root ANDROID_HOME=$root
              export ANDROID_AVD_HOME="$HOME/.android/avd"
              name=naedim_api36
              mkdir -p "$ANDROID_AVD_HOME"
              if ! $root/emulator/emulator -list-avds | grep -qx "$name"; then
                echo no | $sdk/bin/avdmanager create avd \
                  --name "$name" --device pixel_7 \
                  --package "system-images;android-36;google_apis;arm64-v8a"
              fi
              exec $root/emulator/emulator -avd "$name" "$@"
            '')
          ];
          JAVA_HOME = pkgs.jdk17.home;
          ANDROID_HOME = sdkRoot;
          ANDROID_SDK_ROOT = sdkRoot;
          ANDROID_NDK_ROOT = "${sdkRoot}/ndk-bundle";
          GRADLE_OPTS = "-Dorg.gradle.project.android.aapt2FromMavenOverride=${sdkRoot}/build-tools/36.0.0/aapt2";
          shellHook = ''
            unset DEVELOPER_DIR SDKROOT
            export ANDROID_AVD_HOME="$HOME/.android/avd"
          '' + darwinShellHook;
        };
      });
}
