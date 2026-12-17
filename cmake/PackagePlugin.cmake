# Builds the standard OpenCPN plugin tarball (importable with
# Options > Plugins > "Import plugin...").
# Invoked by the build-packages target with:
#   PKG_NAME PKG_VERSION PKG_API_VERSION PKG_TARGET PKG_TARGET_VERSION
#   PKG_TARGET_ARCH (comma separated) PKG_LAYOUT (windows|linux|macos)
#   PKG_ROOT PLUGIN_NAME PLUGIN_FILE SOURCE_DIR
#
# Tarball layout (top-level folder is stripped by OpenCPN on install):
#   windows: <PKG_NAME>/plugins/<plugin>.dll
#            <PKG_NAME>/plugins/<plugin>/data/...
#   linux:   <PKG_NAME>/lib/opencpn/lib<plugin>.so
#            <PKG_NAME>/share/opencpn/plugins/<plugin>/data/...
#   macos:   <PKG_NAME>/OpenCPN.app/Contents/PlugIns/lib<plugin>.dylib
#            <PKG_NAME>/OpenCPN.app/Contents/SharedSupport/plugins/<plugin>/data/...
#   all:     <PKG_NAME>/metadata.xml

foreach(var PKG_NAME PKG_VERSION PKG_API_VERSION PKG_TARGET PKG_TARGET_VERSION
            PKG_TARGET_ARCH PKG_LAYOUT PKG_ROOT PLUGIN_NAME PLUGIN_FILE SOURCE_DIR)
  if(NOT DEFINED ${var})
    message(FATAL_ERROR "PackagePlugin.cmake: ${var} is not set")
  endif()
endforeach()

if(NOT EXISTS "${PLUGIN_FILE}")
  message(FATAL_ERROR "Plugin library not found: ${PLUGIN_FILE}")
endif()

string(REPLACE "," ";" PKG_TARGET_ARCH "${PKG_TARGET_ARCH}")

set(stage   "${PKG_ROOT}/${PKG_NAME}")
set(tarball "${PKG_ROOT}/${PKG_NAME}.tar.gz")

if(PKG_LAYOUT STREQUAL "windows")
  set(lib_dir  "${stage}/plugins")
  set(data_dir "${stage}/plugins/${PLUGIN_NAME}")
elseif(PKG_LAYOUT STREQUAL "linux")
  set(lib_dir  "${stage}/lib/opencpn")
  set(data_dir "${stage}/share/opencpn/plugins/${PLUGIN_NAME}")
elseif(PKG_LAYOUT STREQUAL "macos")
  set(lib_dir  "${stage}/OpenCPN.app/Contents/PlugIns")
  set(data_dir "${stage}/OpenCPN.app/Contents/SharedSupport/plugins/${PLUGIN_NAME}")
else()
  message(FATAL_ERROR "Unknown PKG_LAYOUT '${PKG_LAYOUT}'")
endif()

file(REMOVE_RECURSE "${stage}")
file(REMOVE "${tarball}")
file(MAKE_DIRECTORY "${lib_dir}" "${data_dir}")

configure_file("${SOURCE_DIR}/package/metadata.xml.in" "${stage}/metadata.xml" @ONLY)
file(COPY "${PLUGIN_FILE}" DESTINATION "${lib_dir}")
file(COPY "${SOURCE_DIR}/data" DESTINATION "${data_dir}")

if(PKG_LAYOUT STREQUAL "macos")
  # The plugin was linked against a wxWidgets installed outside the app. Point
  # every wxWidgets reference to the copies inside OpenCPN.app instead.
  get_filename_component(plugin_file_name "${PLUGIN_FILE}" NAME)
  set(staged "${lib_dir}/${plugin_file_name}")
  set(runtime_dir "@executable_path/../Frameworks")

  execute_process(COMMAND otool -L "${staged}" OUTPUT_VARIABLE deps RESULT_VARIABLE rc)
  if(NOT rc EQUAL 0)
    message(FATAL_ERROR "otool -L failed on ${staged}")
  endif()
  string(REPLACE "\n" ";" dep_lines "${deps}")
  foreach(line ${dep_lines})
    if(line MATCHES "^[ \t]+([^ \t]*libwx_[^ \t]*\\.dylib)")
      set(dep "${CMAKE_MATCH_1}")
      get_filename_component(dep_name "${dep}" NAME)
      if(NOT dep STREQUAL "${runtime_dir}/${dep_name}")
        execute_process(COMMAND install_name_tool -change "${dep}" "${runtime_dir}/${dep_name}" "${staged}"
                        RESULT_VARIABLE rc)
        if(NOT rc EQUAL 0)
          message(FATAL_ERROR "install_name_tool failed for ${dep}")
        endif()
      endif()
    endif()
  endforeach()

  # Everything else must come from macOS itself or from the app bundle.
  execute_process(COMMAND otool -L "${staged}" OUTPUT_VARIABLE deps)
  message(STATUS "Library references of the packaged plugin:\n${deps}")
  string(REPLACE "\n" ";" dep_lines "${deps}")
  list(REMOVE_AT dep_lines 0)   # first line is the file itself
  foreach(line ${dep_lines})
    if(line MATCHES "^[ \t]+([^ \t]+)")
      set(dep "${CMAKE_MATCH_1}")
      if(NOT dep MATCHES "^(/usr/lib/|/System/Library/|@executable_path/|@rpath/|@loader_path/)")
        message(FATAL_ERROR "Packaged plugin depends on a library OpenCPN does not provide: ${dep}")
      endif()
    endif()
  endforeach()
endif()

execute_process(
  COMMAND "${CMAKE_COMMAND}" -E tar czf "${tarball}" "${PKG_NAME}"
  WORKING_DIRECTORY "${PKG_ROOT}"
  RESULT_VARIABLE rc
)
if(NOT rc EQUAL 0)
  message(FATAL_ERROR "Creating ${tarball} failed (${rc})")
endif()

message(STATUS "Package written: ${tarball}")
