##---------------------------------------------------------------------------
## Author:      Andras Andras
## Updated:     2026-12-16  out-of-tree Windows build against an OpenCPN SDK tree
##---------------------------------------------------------------------------

cmake_minimum_required(VERSION 3.15)
project(aa1chartnavhelper_pi)

set(PACKAGE_NAME     aa1chartnavhelper_pi)
set(VERBOSE_NAME     Aa1ChartNavHelper)
set(TITLE_NAME       AA1ChartNavHelper)
set(CPACK_PACKAGE_CONTACT "Andras Andras")
set(VERSION_MAJOR    "1")
set(VERSION_MINOR    "4")

# ---------------------------------------------------------------------------
# Build flavor and external locations (pass with -D on the cmake command line)
#
#   OCPN_FLAVOR = dev (default)
#     64-bit plugin for a locally built OpenCPN tree (wxWidgets 3.3).
#     OCPN_ROOT                 (required) Root of the already-built OpenCPN tree
#     OCPN_PLUGIN_INSTALL_DIR   (required) Folder OpenCPN loads plugins from
#     WX_ROOT                   (optional) default: <OCPN_ROOT>/cache/wxWidgets-3.3.4
#     The build configuration selects the matching libraries:
#       Debug         -> wxWidgets *ud libs, mswud setup.h, <OCPN_ROOT>/build/Debug/opencpn.lib
#       anything else -> wxWidgets *u libs,  mswu setup.h,  <OCPN_ROOT>/build/Release/opencpn.lib
#
#   OCPN_FLAVOR = official
#     32-bit plugin for the official Windows OpenCPN download (wxWidgets 3.2,
#     plugin target msvc-wx32). Configure with  -A Win32  and build Release.
#     OCPN_OFFICIAL_SDK         (required) folder with include/ocpn_plugin.h and
#                               lib/opencpn.lib (32-bit import library of opencpn.exe)
#     WX_ROOT                   (required) wxWidgets 3.2 tree with the official
#                               vc14x 32-bit binaries (lib/vc14x_dll)
#     OCPN_PLUGIN_INSTALL_DIR   (optional) only needed for "cmake --install"
# ---------------------------------------------------------------------------
set(OCPN_FLAVOR "dev" CACHE STRING "dev = local 64-bit OpenCPN tree, official = official 32-bit OpenCPN")
set_property(CACHE OCPN_FLAVOR PROPERTY STRINGS dev official)
set(OCPN_PLUGIN_INSTALL_DIR "" CACHE PATH "OpenCPN plugin install folder")

if(OCPN_FLAVOR STREQUAL "dev")
  set(OCPN_ROOT "" CACHE PATH "Root of the built OpenCPN tree")
  if(NOT OCPN_ROOT)
    message(FATAL_ERROR "OCPN_ROOT is not set. Pass -DOCPN_ROOT=<path to built OpenCPN tree>")
  endif()
  if(NOT OCPN_PLUGIN_INSTALL_DIR)
    message(FATAL_ERROR "OCPN_PLUGIN_INSTALL_DIR is not set. Pass -DOCPN_PLUGIN_INSTALL_DIR=<OpenCPN plugins folder>")
  endif()

  set(WX_ROOT "${OCPN_ROOT}/cache/wxWidgets-3.3.4" CACHE PATH "wxWidgets tree")
  set(WX_VER  "33")
  set(WX_LIB  "${WX_ROOT}/lib/vc14x_x64_dll")

  set(OCPN_INCLUDE_DIRS
    "${OCPN_ROOT}/include"                # ocpn_plugin.h, DECL_EXP, etc.
    "${OCPN_ROOT}/build/include"          # generated config.h
    "${OCPN_ROOT}/model/include"          # model headers
    "${OCPN_ROOT}/cache/buildwin/include/glew"
  )
  set(OCPN_LIB     "${OCPN_ROOT}/build/$<IF:$<CONFIG:Debug>,Debug,Release>/opencpn.lib")
  set(EXTRA_LIBS   "${OCPN_ROOT}/cache/buildwin/glew32.lib")

  set(PKG_DEFAULT_TARGET "msvc-64")
elseif(OCPN_FLAVOR STREQUAL "official")
  if(NOT CMAKE_SIZEOF_VOID_P EQUAL 4)
    message(FATAL_ERROR "OCPN_FLAVOR=official builds a 32-bit plugin. Configure with: -A Win32")
  endif()
  set(OCPN_OFFICIAL_SDK "" CACHE PATH "Folder with include/ocpn_plugin.h and lib/opencpn.lib for the official OpenCPN")
  set(WX_ROOT "" CACHE PATH "wxWidgets 3.2 tree (official vc14x 32-bit binaries)")
  if(NOT EXISTS "${OCPN_OFFICIAL_SDK}/include/ocpn_plugin.h" OR NOT EXISTS "${OCPN_OFFICIAL_SDK}/lib/opencpn.lib")
    message(FATAL_ERROR "OCPN_OFFICIAL_SDK must contain include/ocpn_plugin.h and lib/opencpn.lib (now: '${OCPN_OFFICIAL_SDK}')")
  endif()
  if(NOT EXISTS "${WX_ROOT}/lib/vc14x_dll/mswu/wx/setup.h")
    message(FATAL_ERROR "WX_ROOT must be a wxWidgets 3.2 tree with lib/vc14x_dll (now: '${WX_ROOT}')")
  endif()

  set(WX_VER  "32")
  set(WX_LIB  "${WX_ROOT}/lib/vc14x_dll")

  set(OCPN_INCLUDE_DIRS "${OCPN_OFFICIAL_SDK}/include")
  set(OCPN_LIB     "${OCPN_OFFICIAL_SDK}/lib/opencpn.lib")
  set(EXTRA_LIBS   "")

  set(PKG_DEFAULT_TARGET "msvc-wx32")
else()
  message(FATAL_ERROR "Unknown OCPN_FLAVOR '${OCPN_FLAVOR}' (use dev or official)")
endif()
message(STATUS "OCPN_FLAVOR=${OCPN_FLAVOR}, wxWidgets in ${WX_ROOT}")

set(WX_INC           "${WX_ROOT}/include")
set(WX_SFX           "$<IF:$<CONFIG:Debug>,ud,u>")        # wx library suffix per config
set(WX_SETUP_INC     "${WX_LIB}/msw${WX_SFX}")            # setup.h location per config
# ---------------------------------------------------------------------------
# Version header  (cmake/version.h.in -> build/include/version.h)
# ---------------------------------------------------------------------------
configure_file(
  "${CMAKE_CURRENT_SOURCE_DIR}/cmake/version.h.in"
  "${CMAKE_CURRENT_BINARY_DIR}/include/version.h"
)

# ---------------------------------------------------------------------------
# wxJSON shim headers  (opt-in, OFF by default)
#
# WHY THIS EXISTS
# ---------------
# This plugin vendors the wxJSON library (src/jsonval.cpp, jsonreader.cpp,
# jsonwriter.cpp) rather than relying on a system-installed copy.  The vendored
# sources use the include form  #include <wx/jsonval.h>  which assumes that
# wxJSON is installed as part of the system wxWidgets tree (i.e. that a file
# wx/jsonval.h exists somewhere on the compiler's include path).
#
# When building against a standalone pre-built wxWidgets tree (as this
# CMakeLists does for the Windows out-of-tree build), wx/jsonval.h does not
# exist in that tree and the compiler cannot find it.
#
# HOW THE SHIM HELPS
# ------------------
# Enabling OCPN_CREATE_WXJSON_SHIM causes CMake to generate four tiny
# forwarding headers inside the build directory at
#
#   ${CMAKE_CURRENT_BINARY_DIR}/shim/wx/
#       jsonval.h      ->  #include "../../src/jsonval.h"
#       jsonreader.h   ->  #include "../../src/jsonreader.h"
#       jsonwriter.h   ->  #include "../../src/jsonwriter.h"
#       json_defs.h    ->  #include "../../src/json_defs.h"
#
# The build directory's shim/ folder is prepended to the include path, so
# when the compiler encounters  #include <wx/jsonval.h>  it finds and uses
# the forwarding header which redirects to the vendored src/ copy.
# The vendored source code is never modified.
#
# WHEN TO ENABLE
# --------------
# Set  -DOCPN_CREATE_WXJSON_SHIM=ON  on the cmake command line when building
# against a standalone wxWidgets tree that does not ship wxJSON headers
# (e.g. the pre-built wxWidgets binaries used by the OpenCPN Windows build).
# Leave it OFF (the default) if your wxWidgets installation already provides
# wx/jsonval.h (e.g. a system wxWidgets package on Linux/macOS).
# ---------------------------------------------------------------------------
option(OCPN_CREATE_WXJSON_SHIM
  "Generate build/shim/wx/ forwarding headers for vendored wxJSON sources"
  OFF
)

if(OCPN_CREATE_WXJSON_SHIM)
  message(STATUS "OCPN_CREATE_WXJSON_SHIM=ON: generating wx/json shim headers in ${CMAKE_CURRENT_BINARY_DIR}/shim/wx/")
  file(MAKE_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/shim/wx")
  file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/shim/wx/jsonval.h"    "#include \"../../src/jsonval.h\"\n")
  file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/shim/wx/jsonreader.h" "#include \"../../src/jsonreader.h\"\n")
  file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/shim/wx/jsonwriter.h" "#include \"../../src/jsonwriter.h\"\n")
  file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/shim/wx/json_defs.h"  "#include \"../../src/json_defs.h\"\n")
endif()

# ---------------------------------------------------------------------------
# Compiler flags
# ---------------------------------------------------------------------------
add_definitions(
  -D__MSVC__
  -D_CRT_NONSTDC_NO_DEPRECATE
  -D_CRT_SECURE_NO_DEPRECATE
  -DPSAPI_VERSION=1
  -D_SILENCE_ALL_CXX17_DEPRECATION_WARNINGS=1
  -D_HAS_STD_BYTE=0
  -DUNICODE -D_UNICODE
  -DWXUSINGDLL
  -DocpnUSE_GL
  -DMAKING_PLUGIN
  -DHAVE_WX_GESTURE_EVENTS
)

# Suppress /W4 noise from vendor headers
string(REPLACE "/W3" "/W1" CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS}")

# ---------------------------------------------------------------------------
# Include paths
# ---------------------------------------------------------------------------
include_directories(
  "${CMAKE_CURRENT_BINARY_DIR}/include"   # generated version.h  (must be first)
  ${OCPN_INCLUDE_DIRS}                    # ocpn_plugin.h and other OpenCPN headers
  "${WX_INC}"                             # wx/*.h
  "${WX_SETUP_INC}"                       # wx/setup.h (mswud for Debug, mswu otherwise)
  "${CMAKE_CURRENT_SOURCE_DIR}/src"       # plugin own headers
)

# When the wxJSON shim is active its directory must appear before the real
# wxWidgets include tree so the compiler picks up shim/wx/jsonval.h before
# it fails looking for a non-existent wx/jsonval.h in the wxWidgets tree.
if(OCPN_CREATE_WXJSON_SHIM)
  include_directories(BEFORE "${CMAKE_CURRENT_BINARY_DIR}/shim")
endif()

# ---------------------------------------------------------------------------
# Sources
# ---------------------------------------------------------------------------
set(SRC_PLUGIN
  src/aa1chartnavhelper_pi.h
  src/aa1chartnavhelper_pi.cpp
  src/icons.h
  src/icons.cpp
  src/Aa1ChartNavHelperUIDialog.h
  src/Aa1ChartNavHelperUIDialog.cpp
  src/TexFont.cpp
  src/TexFont.h
)

# Vendored wxJSON – Windows only (Linux/macOS get wxJSON from the system wxWidgets)
set(SRC_JSON
  src/json_defs.h
  src/jsonreader.h   src/jsonreader.cpp
  src/jsonval.h      src/jsonval.cpp
  src/jsonwriter.h   src/jsonwriter.cpp
)

# ---------------------------------------------------------------------------
# Shared library
# ---------------------------------------------------------------------------
add_library(${PACKAGE_NAME} SHARED ${SRC_PLUGIN} ${SRC_JSON})

# wxWidgets DLL import libs (Debug: *ud, other configs: *u)
target_link_libraries(${PACKAGE_NAME}
  "${WX_LIB}/wxmsw${WX_VER}${WX_SFX}_core.lib"
  "${WX_LIB}/wxmsw${WX_VER}${WX_SFX}_adv.lib"
  "${WX_LIB}/wxmsw${WX_VER}${WX_SFX}_html.lib"
  "${WX_LIB}/wxmsw${WX_VER}${WX_SFX}_gl.lib"
  "${WX_LIB}/wxbase${WX_VER}${WX_SFX}.lib"
  "${WX_LIB}/wxbase${WX_VER}${WX_SFX}_net.lib"
  "${WX_LIB}/wxbase${WX_VER}${WX_SFX}_xml.lib"
  ${EXTRA_LIBS}
  opengl32.lib
  gdi32.lib
  user32.lib
  "${OCPN_LIB}"
)

# ---------------------------------------------------------------------------
# Install into OpenCPN's plugin folder
# ---------------------------------------------------------------------------
if(OCPN_PLUGIN_INSTALL_DIR)
  install(TARGETS ${PACKAGE_NAME}
    RUNTIME DESTINATION "${OCPN_PLUGIN_INSTALL_DIR}"
    LIBRARY DESTINATION "${OCPN_PLUGIN_INSTALL_DIR}"
  )

  install(DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/data/"
    DESTINATION "${OCPN_PLUGIN_INSTALL_DIR}/${PACKAGE_NAME}/data"
  )
endif()

# ---------------------------------------------------------------------------
# build-packages:  Release build + standard OpenCPN plugin tarball
#
#   cmake --build build --target build-packages
#
# Always builds the Release configuration (whatever --config is given) and
# writes  <build>/packages/aa1chartnavhelper_pi-<version>-<target>-<target-version>.tar.gz
# Install it in OpenCPN with  Options > Plugins > "Import plugin...".
#
# OCPN_PKG_TARGET / OCPN_PKG_TARGET_VERSION / OCPN_PKG_TARGET_ARCH must match the
# OpenCPN build the plugin is meant for (its log line "OCPN_OSDetail: <arch> ;
# <target> ; <target-version>"). The target defaults to msvc-64 for the dev flavor
# and msvc-wx32 for the official flavor. The plugin API version is read from
# src/aa1chartnavhelper_pi.h.
# ---------------------------------------------------------------------------
set(OCPN_PKG_TARGET         "${PKG_DEFAULT_TARGET}" CACHE STRING "OpenCPN plugin target (metadata <target>)")
set(OCPN_PKG_TARGET_VERSION "10"      CACHE STRING "OpenCPN plugin target version (metadata <target-version>)")
set(OCPN_PKG_TARGET_ARCH    "x86_64"  CACHE STRING "OpenCPN plugin target architecture (metadata <target-arch>)")

file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/src/aa1chartnavhelper_pi.h" _api_lines
     REGEX "#define[ \t]+MY_API_VERSION_(MAJOR|MINOR)[ \t]+[0-9]+")
string(REGEX REPLACE ".*MY_API_VERSION_MAJOR[ \t]+([0-9]+).*" "\\1" _api_major "${_api_lines}")
string(REGEX REPLACE ".*MY_API_VERSION_MINOR[ \t]+([0-9]+).*" "\\1" _api_minor "${_api_lines}")
set(PKG_API_VERSION "${_api_major}.${_api_minor}")

set(PKG_VERSION  "${VERSION_MAJOR}.${VERSION_MINOR}.0")
set(PKG_NAME     "${PACKAGE_NAME}-${PKG_VERSION}-${OCPN_PKG_TARGET}-${OCPN_PKG_TARGET_VERSION}")
set(PKG_ROOT     "${CMAKE_CURRENT_BINARY_DIR}/packages")

add_custom_target(build-packages
  COMMAND "${CMAKE_COMMAND}" --build "${CMAKE_CURRENT_BINARY_DIR}"
          --config Release --target ${PACKAGE_NAME}
  COMMAND "${CMAKE_COMMAND}"
          "-DPKG_NAME=${PKG_NAME}"
          "-DPKG_VERSION=${PKG_VERSION}"
          "-DPKG_API_VERSION=${PKG_API_VERSION}"
          "-DPKG_TARGET=${OCPN_PKG_TARGET}"
          "-DPKG_TARGET_VERSION=${OCPN_PKG_TARGET_VERSION}"
          "-DPKG_TARGET_ARCH=${OCPN_PKG_TARGET_ARCH}"
          "-DPKG_ROOT=${PKG_ROOT}"
          "-DPLUGIN_NAME=${PACKAGE_NAME}"
          "-DPLUGIN_DLL=${CMAKE_CURRENT_BINARY_DIR}/Release/${PACKAGE_NAME}.dll"
          "-DSOURCE_DIR=${CMAKE_CURRENT_SOURCE_DIR}"
          -P "${CMAKE_CURRENT_SOURCE_DIR}/cmake/PackagePlugin.cmake"
  WORKING_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}"
  COMMENT "Building Release and packaging ${PKG_NAME}.tar.gz"
  VERBATIM
)
