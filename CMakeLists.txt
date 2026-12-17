##---------------------------------------------------------------------------
## Author:      Andras Andras
## Updated:     2026-12-17  cross platform build: Windows (dev/official), Linux, macOS
##---------------------------------------------------------------------------

cmake_minimum_required(VERSION 3.15)
project(aa1chartnavhelper_pi CXX)

set(PACKAGE_NAME     aa1chartnavhelper_pi)
set(VERBOSE_NAME     Aa1ChartNavHelper)
set(TITLE_NAME       AA1ChartNavHelper)
set(CPACK_PACKAGE_CONTACT "Andras Andras")
set(VERSION_MAJOR    "1")
set(VERSION_MINOR    "6")
set(VERSION_PATCH    "2")    # third part of the package version, for example 1.6.1

# OpenCPN plugin API headers (and, for Windows, the opencpn.exe export list) for
# the official OpenCPN 5.14.2 release, kept in the repository.
set(OCPN_API_DIR "${CMAKE_CURRENT_SOURCE_DIR}/libs/opencpn-5.14.2")

# ---------------------------------------------------------------------------
# Build flavor and external locations (pass with -D on the cmake command line)
#
# Windows:
#   OCPN_FLAVOR = dev (default on Windows)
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
#     WX_ROOT                   (required) wxWidgets 3.2 tree with the official
#                               vc14x 32-bit binaries (lib/vc14x_dll)
#     OCPN_OFFICIAL_SDK         (optional) folder with include/ocpn_plugin.h and
#                               lib/opencpn.lib or lib/opencpn.def
#                               default: libs/opencpn-5.14.2 in this repository
#     OCPN_PLUGIN_INSTALL_DIR   (optional) only needed for "cmake --install"
#
# Linux and macOS:
#   OCPN_FLAVOR = system (the only choice)
#     Uses the wxWidgets found by wx-config (apt package on Linux, Homebrew on
#     macOS) and the plugin API headers in libs/opencpn-5.14.2. The plugin does
#     not link against OpenCPN; OpenCPN provides those symbols when it loads it.
#     OCPN_PLUGIN_INSTALL_DIR   (optional) only needed for "cmake --install"
# ---------------------------------------------------------------------------
if(WIN32)
  set(OCPN_FLAVOR "dev" CACHE STRING "dev = local 64-bit OpenCPN tree, official = official 32-bit OpenCPN")
  set_property(CACHE OCPN_FLAVOR PROPERTY STRINGS dev official)
else()
  set(OCPN_FLAVOR "system" CACHE STRING "system = wxWidgets from the system (Linux, macOS)")
  set_property(CACHE OCPN_FLAVOR PROPERTY STRINGS system)
  if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
  endif()
endif()
set(OCPN_PLUGIN_INSTALL_DIR "" CACHE PATH "OpenCPN plugin install folder")

if(OCPN_FLAVOR STREQUAL "dev" AND WIN32)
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
elseif(OCPN_FLAVOR STREQUAL "official" AND WIN32)
  if(NOT CMAKE_SIZEOF_VOID_P EQUAL 4)
    message(FATAL_ERROR "OCPN_FLAVOR=official builds a 32-bit plugin. Configure with: -A Win32")
  endif()
  set(OCPN_OFFICIAL_SDK "${OCPN_API_DIR}" CACHE PATH "Folder with include/ocpn_plugin.h and lib/opencpn.lib or lib/opencpn.def")
  set(WX_ROOT "" CACHE PATH "wxWidgets 3.2 tree (official vc14x 32-bit binaries)")
  if(NOT EXISTS "${OCPN_OFFICIAL_SDK}/include/ocpn_plugin.h")
    message(FATAL_ERROR "OCPN_OFFICIAL_SDK must contain include/ocpn_plugin.h (now: '${OCPN_OFFICIAL_SDK}')")
  endif()
  if(NOT EXISTS "${WX_ROOT}/lib/vc14x_dll/mswu/wx/setup.h")
    message(FATAL_ERROR "WX_ROOT must be a wxWidgets 3.2 tree with lib/vc14x_dll (now: '${WX_ROOT}')")
  endif()

  # Import library for opencpn.exe: use a prebuilt one, or create it from the
  # export list (opencpn.def) with the MSVC librarian.
  if(EXISTS "${OCPN_OFFICIAL_SDK}/lib/opencpn.lib")
    set(OCPN_LIB "${OCPN_OFFICIAL_SDK}/lib/opencpn.lib")
  elseif(EXISTS "${OCPN_OFFICIAL_SDK}/lib/opencpn.def")
    set(OCPN_LIB "${CMAKE_CURRENT_BINARY_DIR}/opencpn-implib/opencpn.lib")
    file(MAKE_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/opencpn-implib")
    execute_process(
      COMMAND "${CMAKE_AR}" /nologo "/def:${OCPN_OFFICIAL_SDK}/lib/opencpn.def"
              /machine:x86 "/out:${OCPN_LIB}"
      RESULT_VARIABLE _implib_rc
      OUTPUT_VARIABLE _implib_out
      ERROR_VARIABLE  _implib_out
    )
    if(NOT _implib_rc EQUAL 0)
      message(FATAL_ERROR "Creating opencpn.lib from opencpn.def failed:\n${_implib_out}")
    endif()
    message(STATUS "Created ${OCPN_LIB} from ${OCPN_OFFICIAL_SDK}/lib/opencpn.def")
  else()
    message(FATAL_ERROR "OCPN_OFFICIAL_SDK must contain lib/opencpn.lib or lib/opencpn.def (now: '${OCPN_OFFICIAL_SDK}')")
  endif()

  set(WX_VER  "32")
  set(WX_LIB  "${WX_ROOT}/lib/vc14x_dll")

  set(OCPN_INCLUDE_DIRS "${OCPN_OFFICIAL_SDK}/include")
  set(EXTRA_LIBS   "")

  set(PKG_DEFAULT_TARGET "msvc-wx32")
elseif(OCPN_FLAVOR STREQUAL "system" AND NOT WIN32)
  find_package(wxWidgets 3.2 REQUIRED COMPONENTS gl adv html xml net core base)
  # Link the classic libGL.so.1 like OpenCPN does; libOpenGL.so.0 (GLVND) is in a
  # separate package that OpenCPN users may not have installed.
  set(OpenGL_GL_PREFERENCE LEGACY)
  find_package(OpenGL REQUIRED)
  set(OCPN_INCLUDE_DIRS "${OCPN_API_DIR}/include")
else()
  message(FATAL_ERROR "OCPN_FLAVOR '${OCPN_FLAVOR}' is not valid on this platform "
                      "(Windows: dev or official, Linux/macOS: system)")
endif()

if(WIN32)
  message(STATUS "OCPN_FLAVOR=${OCPN_FLAVOR}, wxWidgets in ${WX_ROOT}")
  set(WX_INC           "${WX_ROOT}/include")
  set(WX_SFX           "$<IF:$<CONFIG:Debug>,ud,u>")        # wx library suffix per config
  set(WX_SETUP_INC     "${WX_LIB}/msw${WX_SFX}")            # setup.h location per config
else()
  message(STATUS "OCPN_FLAVOR=${OCPN_FLAVOR}, wxWidgets ${wxWidgets_VERSION_STRING}")
endif()

# ---------------------------------------------------------------------------
# Version header  (cmake/version.h.in -> build/include/version.h)
# ---------------------------------------------------------------------------
configure_file(
  "${CMAKE_CURRENT_SOURCE_DIR}/cmake/version.h.in"
  "${CMAKE_CURRENT_BINARY_DIR}/include/version.h"
)

# ---------------------------------------------------------------------------
# wxJSON shim headers  (ON by default)
#
# The plugin vendors the wxJSON library (src/jsonval.cpp, jsonreader.cpp,
# jsonwriter.cpp). Those sources include it as  #include <wx/jsonval.h>, which
# only works when wxJSON is installed inside the wxWidgets tree. No standard
# wxWidgets build (official Windows binaries, apt, Homebrew) ships wxJSON.
#
# With OCPN_CREATE_WXJSON_SHIM=ON, CMake writes four forwarding headers to
#   ${CMAKE_CURRENT_BINARY_DIR}/shim/wx/{jsonval,jsonreader,jsonwriter,json_defs}.h
# that include the vendored copies in src/. The shim folder goes first on the
# include path, so  <wx/jsonval.h>  finds them. The vendored code is unchanged.
# Turn it OFF only if your wxWidgets installation provides wx/jsonval.h.
# ---------------------------------------------------------------------------
option(OCPN_CREATE_WXJSON_SHIM
  "Generate build/shim/wx/ forwarding headers for vendored wxJSON sources"
  ON
)

if(OCPN_CREATE_WXJSON_SHIM)
  message(STATUS "OCPN_CREATE_WXJSON_SHIM=ON: generating wx/json shim headers in ${CMAKE_CURRENT_BINARY_DIR}/shim/wx/")
  file(MAKE_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/shim/wx")
  foreach(_h jsonval jsonreader jsonwriter json_defs)
    file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/shim/wx/${_h}.h"
         "#include \"${CMAKE_CURRENT_SOURCE_DIR}/src/${_h}.h\"\n")
  endforeach()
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

# Vendored wxJSON, built into the plugin on every platform
set(SRC_JSON
  src/json_defs.h
  src/jsonreader.h   src/jsonreader.cpp
  src/jsonval.h      src/jsonval.cpp
  src/jsonwriter.h   src/jsonwriter.cpp
)

# ---------------------------------------------------------------------------
# Plugin library
#   Windows: aa1chartnavhelper_pi.dll
#   Linux:   libaa1chartnavhelper_pi.so
#   macOS:   libaa1chartnavhelper_pi.dylib
# (OpenCPN loads files matching *_pi.dll / *_pi.so / *_pi.dylib.)
# ---------------------------------------------------------------------------
add_library(${PACKAGE_NAME} SHARED ${SRC_PLUGIN} ${SRC_JSON})

target_compile_definitions(${PACKAGE_NAME} PRIVATE
  ocpnUSE_GL
  MAKING_PLUGIN
  HAVE_WX_GESTURE_EVENTS
)

# Include paths: generated version.h first, then the wxJSON shim (must come
# before the wxWidgets tree), OpenCPN headers and the plugin's own headers.
target_include_directories(${PACKAGE_NAME} PRIVATE
  "${CMAKE_CURRENT_BINARY_DIR}/include"
  $<$<BOOL:${OCPN_CREATE_WXJSON_SHIM}>:${CMAKE_CURRENT_BINARY_DIR}/shim>
  ${OCPN_INCLUDE_DIRS}
  "${CMAKE_CURRENT_SOURCE_DIR}/src"
)

if(WIN32)
  target_compile_definitions(${PACKAGE_NAME} PRIVATE
    __MSVC__
    _CRT_NONSTDC_NO_DEPRECATE
    _CRT_SECURE_NO_DEPRECATE
    PSAPI_VERSION=1
    _SILENCE_ALL_CXX17_DEPRECATION_WARNINGS=1
    _HAS_STD_BYTE=0
    UNICODE _UNICODE
    WXUSINGDLL
  )
  # Suppress /W3 noise from vendor headers
  string(REPLACE "/W3" "/W1" CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS}")

  target_include_directories(${PACKAGE_NAME} PRIVATE
    "${WX_INC}"          # wx/*.h
    "${WX_SETUP_INC}"    # wx/setup.h (mswud for Debug, mswu otherwise)
  )

  # wxWidgets DLL import libs (Debug: *ud, other configs: *u)
  target_link_libraries(${PACKAGE_NAME} PRIVATE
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
else()
  target_include_directories(${PACKAGE_NAME} SYSTEM PRIVATE ${wxWidgets_INCLUDE_DIRS})
  target_compile_definitions(${PACKAGE_NAME} PRIVATE ${wxWidgets_DEFINITIONS})
  target_compile_options(${PACKAGE_NAME} PRIVATE ${wxWidgets_CXX_FLAGS})
  target_link_libraries(${PACKAGE_NAME} PRIVATE ${wxWidgets_LIBRARIES} OpenGL::GL)
  if(TARGET OpenGL::GLU)
    target_link_libraries(${PACKAGE_NAME} PRIVATE OpenGL::GLU)
  endif()

  # Export only the plugin entry points (create_pi/destroy_pi are DECL_EXP).
  set_target_properties(${PACKAGE_NAME} PROPERTIES
    CXX_VISIBILITY_PRESET hidden
    VISIBILITY_INLINES_HIDDEN ON
  )
  target_compile_options(${PACKAGE_NAME} PRIVATE -Wno-deprecated-declarations)

  if(APPLE)
    # OpenGL is deprecated on macOS but still works; OpenCPN resolves the plugin
    # API symbols at load time.
    target_compile_definitions(${PACKAGE_NAME} PRIVATE GL_SILENCE_DEPRECATION)
    target_link_options(${PACKAGE_NAME} PRIVATE -undefined dynamic_lookup)
  endif()
endif()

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
#   cmake --build <build-dir> --target build-packages
#
# Writes  <build>/packages/aa1chartnavhelper_pi-<version>-<target>-<target-version>.tar.gz
# Install it in OpenCPN with  Options > Plugins > "Import plugin...".
# On Windows it always builds the Release configuration, whatever --config is given.
#
# Tarball layout (OpenCPN strips the top-level folder when installing):
#   Windows: plugins/<plugin>.dll,  plugins/<plugin>/data/...
#   Linux:   lib/opencpn/lib<plugin>.so,  share/opencpn/plugins/<plugin>/data/...
#   macOS:   OpenCPN.app/Contents/PlugIns/lib<plugin>.dylib,
#            OpenCPN.app/Contents/SharedSupport/plugins/<plugin>/data/...
#            (wxWidgets library paths are rewritten to @executable_path/../Frameworks/,
#            where OpenCPN.app keeps its own wxWidgets)
#
# OCPN_PKG_TARGET / OCPN_PKG_TARGET_VERSION / OCPN_PKG_TARGET_ARCH must match the
# OpenCPN build the plugin is meant for (its log line "OCPN_OSDetail: <arch> ;
# <target> ; <target-version>"). Defaults:
#   Windows dev flavor:       msvc-64       10        x86_64
#   Windows official flavor:  msvc-wx32     10        x86_64
#   Linux:                    <distro>-<arch>  <distro version>  <arch>  (from /etc/os-release)
#   macOS:                    darwin-wx32   10.13.6   CMAKE_OSX_ARCHITECTURES (or the build machine)
# The plugin API version is read from src/aa1chartnavhelper_pi.h.
# ---------------------------------------------------------------------------
if(WIN32)
  set(_pkg_target         "${PKG_DEFAULT_TARGET}")
  set(_pkg_target_version "10")
  set(_pkg_target_arch    "x86_64")
  set(_pkg_layout         "windows")
elseif(APPLE)
  set(_pkg_target         "darwin-wx32")
  set(_pkg_target_version "10.13.6")
  if(CMAKE_OSX_ARCHITECTURES)
    set(_pkg_target_arch  "${CMAKE_OSX_ARCHITECTURES}")
  else()
    set(_pkg_target_arch  "${CMAKE_SYSTEM_PROCESSOR}")
  endif()
  set(_pkg_layout         "macos")
else()
  set(_os_id "linux")
  set(_os_version "1")
  if(EXISTS "/etc/os-release")
    file(STRINGS "/etc/os-release" _os_release)
    foreach(_line ${_os_release})
      if(_line MATCHES "^ID=\"?([^\"]*)\"?$")
        set(_os_id "${CMAKE_MATCH_1}")
      elseif(_line MATCHES "^VERSION_ID=\"?([^\"]*)\"?$")
        set(_os_version "${CMAKE_MATCH_1}")
      endif()
    endforeach()
  endif()
  set(_arch "${CMAKE_SYSTEM_PROCESSOR}")
  if(_arch STREQUAL "aarch64")
    set(_arch "arm64")
  endif()
  set(_pkg_target "${_os_id}-${_arch}")
  if(_os_id STREQUAL "ubuntu" AND _os_version STREQUAL "22.04")
    set(_pkg_target "ubuntu-wx32-${_arch}")   # OpenCPN's name for Ubuntu 22.04 with wxWidgets 3.2
  endif()
  set(_pkg_target_version "${_os_version}")
  set(_pkg_target_arch    "${_arch}")
  set(_pkg_layout         "linux")
endif()

set(OCPN_PKG_TARGET         "${_pkg_target}"         CACHE STRING "OpenCPN plugin target (metadata <target>)")
set(OCPN_PKG_TARGET_VERSION "${_pkg_target_version}" CACHE STRING "OpenCPN plugin target version (metadata <target-version>)")
set(OCPN_PKG_TARGET_ARCH    "${_pkg_target_arch}"    CACHE STRING "OpenCPN plugin target architecture (metadata <target-arch>)")

file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/src/aa1chartnavhelper_pi.h" _api_lines
     REGEX "#define[ \t]+MY_API_VERSION_(MAJOR|MINOR)[ \t]+[0-9]+")
string(REGEX REPLACE ".*MY_API_VERSION_MAJOR[ \t]+([0-9]+).*" "\\1" _api_major "${_api_lines}")
string(REGEX REPLACE ".*MY_API_VERSION_MINOR[ \t]+([0-9]+).*" "\\1" _api_minor "${_api_lines}")
set(PKG_API_VERSION "${_api_major}.${_api_minor}")

# "arm64;x86_64" would be split into two arguments on the command line below;
# pass it with commas, PackagePlugin.cmake turns them back into semicolons.
string(REPLACE ";" "," _pkg_target_arch_arg "${OCPN_PKG_TARGET_ARCH}")

set(PKG_VERSION  "${VERSION_MAJOR}.${VERSION_MINOR}.${VERSION_PATCH}")
set(PKG_NAME     "${PACKAGE_NAME}-${PKG_VERSION}-${OCPN_PKG_TARGET}-${OCPN_PKG_TARGET_VERSION}")
set(PKG_ROOT     "${CMAKE_CURRENT_BINARY_DIR}/packages")

if(WIN32)
  # Multi-config generator: build Release explicitly and use its output.
  set(_pkg_build_cmd "${CMAKE_COMMAND}" --build "${CMAKE_CURRENT_BINARY_DIR}"
                     --config Release --target ${PACKAGE_NAME})
  set(_pkg_plugin_file "${CMAKE_CURRENT_BINARY_DIR}/Release/${PACKAGE_NAME}.dll")
else()
  set(_pkg_build_cmd "${CMAKE_COMMAND}" --build "${CMAKE_CURRENT_BINARY_DIR}"
                     --target ${PACKAGE_NAME})
  set(_pkg_plugin_file "$<TARGET_FILE:${PACKAGE_NAME}>")
endif()

add_custom_target(build-packages
  COMMAND ${_pkg_build_cmd}
  COMMAND "${CMAKE_COMMAND}"
          "-DPKG_NAME=${PKG_NAME}"
          "-DPKG_VERSION=${PKG_VERSION}"
          "-DPKG_API_VERSION=${PKG_API_VERSION}"
          "-DPKG_TARGET=${OCPN_PKG_TARGET}"
          "-DPKG_TARGET_VERSION=${OCPN_PKG_TARGET_VERSION}"
          "-DPKG_TARGET_ARCH=${_pkg_target_arch_arg}"
          "-DPKG_LAYOUT=${_pkg_layout}"
          "-DPKG_ROOT=${PKG_ROOT}"
          "-DPLUGIN_NAME=${PACKAGE_NAME}"
          "-DPLUGIN_FILE=${_pkg_plugin_file}"
          "-DSOURCE_DIR=${CMAKE_CURRENT_SOURCE_DIR}"
          -P "${CMAKE_CURRENT_SOURCE_DIR}/cmake/PackagePlugin.cmake"
  WORKING_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}"
  COMMENT "Packaging ${PKG_NAME}.tar.gz"
  VERBATIM
)