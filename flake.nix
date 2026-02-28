{
  description = "Orca-Slicer for macOS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    orca-slicer-src = {
      url = "github:OrcaSlicer/OrcaSlicer";
      flake = false;
    };
    orca-slicer-libnoise-src = {
      url = "github:SoftFever/Orca-deps-libnoise";
      flake = false;
    };
    orca-slicer-wxwidgets-src = {
      url = "github:SoftFever/Orca-deps-wxWidgets";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, flake-utils, orca-slicer-src, orca-slicer-libnoise-src, orca-slicer-wxwidgets-src }:
    flake-utils.lib.eachSystem [ "x86_64-darwin" "aarch64-darwin" ] (system:
      let
        pkgs = import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };

        orca-libnoise = pkgs.stdenv.mkDerivation {
          pname = "orca-libnoise";
          version = "1.0";

          src = orca-slicer-libnoise-src;

          postPatch = ''
            substituteInPlace CMakeLists.txt --replace-fail "cmake_minimum_required(VERSION 3.0)" "cmake_minimum_required(VERSION 3.10)"
          '';

          nativeBuildInputs = [ pkgs.cmake ];
        };

        orca-wxwidgets = pkgs.stdenv.mkDerivation {
          pname = "orca-wxwidgets";
          version = "1.0";

          src = orca-slicer-wxwidgets-src;

          buildInputs = with pkgs; [
            expat
            libjpeg
            zlib
            libpng
          ];

          cmakeFlags = with pkgs; [
            "-DwxBUILD_TOOLKIT=osx_cocoa"
            "-DwxBUILD_PRECOMP=ON"
            "-DwxBUILD_SHARED=OFF"
            "-DBUILD_SHARED_LIBS=OFF"
            "-DwxBUILD_DEBUG_LEVEL=1"
            "-DwxBUILD_SAMPLES=OFF"
            "-DwxUSE_MEDIACTRL=ON"
            "-DwxUSE_DETECT_SM=OFF"
            "-DwxUSE_UNICODE=ON"
            "-DwxUSE_PRIVATE_FONTS=ON"
            "-DwxUSE_OPENGL=ON"
            "-DwxUSE_GLCANVAS_EGL=OFF"
            "-DwxUSE_WEBREQUEST=ON"
            "-DwxUSE_WEBVIEW=ON"
            "-DwxUSE_WEBVIEW_EDGE=OFF"
            "-DwxUSE_WEBVIEW_IE=OFF"
            "-DwxUSE_REGEX=builtin"
            "-DwxUSE_LIBSDL=OFF"
            "-DwxUSE_XTEST=OFF"
            "-DwxUSE_STC=OFF"
            "-DwxUSE_AUI=ON"
            "-DwxUSE_LIBPNG=sys"
            "-DwxUSE_ZLIB=sys"
            "-DwxUSE_LIBJPEG=sys"
            "-DwxUSE_LIBTIFF=OFF"
            "-DwxUSE_EXPAT=sys"
            (lib.cmakeFeature "CMAKE_OSX_DEPLOYMENT_TARGET" "14.0")
          ];

          postPatch = ''
            substituteInPlace CMakeLists.txt --replace-fail "cmake_minimum_required(VERSION 2.8.12)" "cmake_minimum_required(VERSION 3.10)"
            substituteInPlace build/cmake/modules/cotire.cmake --replace-fail "cmake_minimum_required(VERSION 2.8.12)" "cmake_minimum_required(VERSION 3.10)"
            substituteInPlace build/cmake/modules/cotire_test/CMakeLists.txt --replace-fail "cmake_minimum_required(VERSION 2.8.12)" "cmake_minimum_required(VERSION 3.10)"
          '';

          preConfigure = ''
            export MACOSX_DEPLOYMENT_TARGET=14.0
            export NIX_LDFLAGS+=" -framework Cocoa -framework WebKit -framework QuartzCore -framework AppKit"
          '';

          nativeBuildInputs = [ pkgs.cmake ];
        };
      in
      {
        packages.default = pkgs.stdenv.mkDerivation rec {
          pname = "orca-slicer";
          version = "latest";

          src = orca-slicer-src;

          nativeBuildInputs = with pkgs; [
            cmake
            pkg-config
          ];

          buildInputs = with pkgs; [
            (boost183.override {
              enableShared = true;
              enableStatic = false;
              extraFeatures = [
                "log"
                "thread"
                "filesystem"
              ];
            })
            boost183.dev
            onetbb
            openssl
            curl
            freetype
            glew
            glfw3
            cereal
            nlopt
            openvdb
            ilmbase
            orca-libnoise
            cgal_5
            opencv
            opencascade-occt_7_6
            libjpeg
            expat
            gmp
            mpfr
            apple-sdk
            draco

            orca-wxwidgets
          ];

          cmakeFlags = with pkgs; [
            (lib.cmakeBool "SLIC3R_STATIC" false)
            (lib.cmakeBool "SLIC3R_FHS" true)
            (lib.cmakeFeature "TBB_DIR" "${pkgs.onetbb.dev}/lib/cmake/TBB")
            (lib.cmakeFeature "wxBUILD_DEBUG_LEVEL" "1")
            "-Wno-dev"
            (lib.cmakeFeature "CMAKE_OSX_DEPLOYMENT_TARGET" "14.0")
          ];

          NIX_CFLAGS_COMPILE = toString (
            [
              "-I${pkgs.opencv.out}/include/opencv4"
              "-Wno-error=incompatible-pointer-types"
              "-Wno-unknown-warning-option"
              "-Wno-template-id-cdtor"
              "-Wno-uninitialized"
              "-Wno-unused-result"
              "-Wno-deprecated-declarations"
              "-Wno-use-after-free"
              "-Wno-format-overflow"
              "-Wno-enum-constexpr-conversion"
              "-Wno-format-security"
              "-Wno-stringop-overflow"
              "-Wno-invalid-constexpr"
              "-Wno-error=inconsistent-missing-override"
            ]
          );

          patches = [
            (pkgs.writeText "fix-mediaplayctrl.patch" ''
              diff --git a/src/libslic3r/CMakeLists.txt b/src/libslic3r/CMakeLists.txt
              index d85c65fd5..07914f69f 100644
              --- a/src/libslic3r/CMakeLists.txt
              +++ b/src/libslic3r/CMakeLists.txt
              @@ -557,7 +557,9 @@ target_link_libraries(libslic3r
                       libigl
                       libnest2d
                       miniz
              -        opencv_world
              +        opencv_core
              +        opencv_imgproc
              +        opencv_imgcodecs
                   PRIVATE
                       $\{CMAKE_DL_LIBS}
                       $\{EXPAT_LIBRARIES}
            '')
          ];

          postPatch = ''
            # Fix wxMediaState constexpr issues
            substituteInPlace src/slic3r/GUI/MediaPlayCtrl.h \
              --replace 'static const wxMediaState MEDIASTATE_INITIALIZING = (wxMediaState) 4;' \
                        'inline static const wxMediaState MEDIASTATE_INITIALIZING = static_cast<wxMediaState>(4);' \
              --replace 'static const wxMediaState MEDIASTATE_LOADING = (wxMediaState) 5;' \
                        'inline static const wxMediaState MEDIASTATE_LOADING = static_cast<wxMediaState>(5);' \
              --replace 'static const wxMediaState MEDIASTATE_BUFFERING = (wxMediaState) 6;' \
                        'inline static const wxMediaState MEDIASTATE_BUFFERING = static_cast<wxMediaState>(6);'

            substituteInPlace src/slic3r/GUI/wxMediaCtrl2.h \
              --replace 'static constexpr wxMediaState MEDIASTATE_BUFFERING = (wxMediaState) 6;' \
                        'inline static const wxMediaState MEDIASTATE_BUFFERING = static_cast<wxMediaState>(6);'

            substituteInPlace src/slic3r/GUI/BitmapComboBox.hpp \
              --replace "bool OnAddBitmap(const wxBitmap& bitmap) override;" \
                        "bool OnAddBitmap(const wxBitmap& bitmap);"
          '';

          preConfigure = ''
            export MACOSX_DEPLOYMENT_TARGET=14.0
            export NIX_LDFLAGS+=" -framework Cocoa -framework WebKit -framework QuartzCore -framework AppKit"
          '';

          postInstall = ''
            rm -f $out/bin/OrcaSlicer.app/Contents/Resources

            # Copy the actual resources directory from source
            cp -r ${src}/resources $out/bin/OrcaSlicer.app/Contents/Resources
          '';

          meta = with pkgs.lib; {
            description = "G-code generator for 3D printers";
            homepage = "https://github.com/SoftFever/OrcaSlicer";
            license = licenses.agpl3Only;
            platforms = platforms.darwin;
            mainProgram = "orca-slicer";
          };
        };

        packages.libnoise = orca-libnoise;
        packages.wxwidgets = orca-wxwidgets;
      });
}

