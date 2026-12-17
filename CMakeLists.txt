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
# External locations (pass with -D on the cmake command line)
#
#   OCPN_ROOT                 (required) Root of the already-built OpenCPN tree
#   OCPN_PLUGIN_INSTALL_DIR   (required) Folder OpenCPN loads plugins from
#   WX_ROOT                   (optional) wxWidgets tree
#                             default: <OCPN_ROOT>/cache/wxWidgets-3.3.4
#
# The build configuration selects the matching libraries:
#   Debug          -> wxWidgets *ud libs, mswud setup.h, <OCPN_ROOT>/build/Debug/opencpn.lib
#   anything else  -> wxWidgets *u libs,  mswu setup.h,  <OCPN_ROOT>/build/Release/opencpn.lib
# ---------------------------------------------------------------------------
set(OCPN_ROOT "" CACHE PATH "Root of the built OpenCPN tree")
set(OCPN_PLUGIN_INSTALL_DIR "" CACHE PATH "OpenCPN plugin install folder")

if(NOT OCPN_ROOT)
  message(FATAL_ERROR "OCPN_ROOT is not set. Pass -DOCPN_ROOT=<path to built OpenCPN tree>")
endif()
if(NOT OCPN_PLUGIN_INSTALL_DIR)
  message(FATAL_ERROR "OCPN_PLUGIN_INSTALL_DIR is not set. Pass -DOCPN_PLUGIN_INSTALL_DIR=<OpenCPN plugins folder>")
endif()

set(WX_ROOT "${OCPN_ROOT}/cache/wxWidgets-3.3.4" CACHE PATH "wxWidgets tree")

set(OCPN_INCLUDE     "${OCPN_ROOT}/include")
set(OCPN_BUILD_INC   "${OCPN_ROOT}/build/include")
set(OCPN_MODEL_INC   "${OCPN_ROOT}/model/include")
set(OCPN_LIB         "${OCPN_ROOT}/build/$<IF:$<CONFIG:Debug>,Debug,Release>/opencpn.lib")

set(WX_LIB           "${WX_ROOT}/lib/vc14x_x64_dll")
set(WX_INC           "${WX_ROOT}/include")
set(WX_SFX           "$<IF:$<CONFIG:Debug>,ud,u>")        # wx library suffix per config
set(WX_SETUP_INC     "${WX_LIB}/msw${WX_SFX}")            # setup.h location per config

set(GLEW_INC         "${OCPN_ROOT}/cache/buildwin/include/glew")
set(GLEW_LIB         "${OCPN_ROOT}/cache/buildwin/glew32.lib")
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
  "${OCPN_INCLUDE}"                       # ocpn_plugin.h, DECL_EXP, etc.
  "${OCPN_BUILD_INC}"                     # generated config.h
  "${OCPN_MODEL_INC}"                     # model headers used by ocpn_plugin.h
  "${WX_INC}"                             # wx/*.h
  "${WX_SETUP_INC}"                       # wx/setup.h (mswud for Debug, mswu otherwise)
  "${GLEW_INC}"                           # GL/glew.h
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
  "${WX_LIB}/wxmsw33${WX_SFX}_core.lib"
  "${WX_LIB}/wxmsw33${WX_SFX}_adv.lib"
  "${WX_LIB}/wxmsw33${WX_SFX}_html.lib"
  "${WX_LIB}/wxmsw33${WX_SFX}_gl.lib"
  "${WX_LIB}/wxbase33${WX_SFX}.lib"
  "${WX_LIB}/wxbase33${WX_SFX}_net.lib"
  "${WX_LIB}/wxbase33${WX_SFX}_xml.lib"
  "${GLEW_LIB}"
  opengl32.lib
  gdi32.lib
  user32.lib
  "${OCPN_LIB}"
)

# ---------------------------------------------------------------------------
# Install into OpenCPN's plugin folder
# ---------------------------------------------------------------------------
install(TARGETS ${PACKAGE_NAME}
  RUNTIME DESTINATION "${OCPN_PLUGIN_INSTALL_DIR}"
  LIBRARY DESTINATION "${OCPN_PLUGIN_INSTALL_DIR}"
)

install(DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/data/"
  DESTINATION "${OCPN_PLUGIN_INSTALL_DIR}/${PACKAGE_NAME}/data"
)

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
# OpenCPN build the plugin is meant for (PKG_TARGET and PKG_TARGET_VERSION in its
# generated config.h). The plugin API version is read from src/aa1chartnavhelper_pi.h.
# ---------------------------------------------------------------------------
set(OCPN_PKG_TARGET         "msvc-64" CACHE STRING "OpenCPN plugin target (metadata <target>)")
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
