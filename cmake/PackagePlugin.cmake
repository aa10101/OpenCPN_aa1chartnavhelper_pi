# Builds the standard OpenCPN plugin tarball (importable with
# Options > Plugins > "Import plugin...").
# Invoked by the build-packages target with:
#   PKG_NAME PKG_VERSION PKG_API_VERSION PKG_TARGET PKG_TARGET_VERSION
#   PKG_TARGET_ARCH PKG_ROOT PLUGIN_NAME PLUGIN_DLL SOURCE_DIR
#
# Tarball layout (top-level folder is stripped by OpenCPN on install):
#   <PKG_NAME>/metadata.xml
#   <PKG_NAME>/plugins/<plugin>.dll           -> user plugin binary folder
#   <PKG_NAME>/plugins/<plugin>/data/...      -> user plugin data folder

foreach(var PKG_NAME PKG_VERSION PKG_API_VERSION PKG_TARGET PKG_TARGET_VERSION
            PKG_TARGET_ARCH PKG_ROOT PLUGIN_NAME PLUGIN_DLL SOURCE_DIR)
  if(NOT DEFINED ${var})
    message(FATAL_ERROR "PackagePlugin.cmake: ${var} is not set")
  endif()
endforeach()

if(NOT EXISTS "${PLUGIN_DLL}")
  message(FATAL_ERROR "Release plugin not found: ${PLUGIN_DLL}")
endif()

set(stage   "${PKG_ROOT}/${PKG_NAME}")
set(tarball "${PKG_ROOT}/${PKG_NAME}.tar.gz")

file(REMOVE_RECURSE "${stage}")
file(REMOVE "${tarball}")
file(MAKE_DIRECTORY "${stage}/plugins/${PLUGIN_NAME}")

configure_file("${SOURCE_DIR}/package/metadata.xml.in" "${stage}/metadata.xml" @ONLY)
file(COPY "${PLUGIN_DLL}" DESTINATION "${stage}/plugins")
file(COPY "${SOURCE_DIR}/data" DESTINATION "${stage}/plugins/${PLUGIN_NAME}")

execute_process(
  COMMAND "${CMAKE_COMMAND}" -E tar czf "${tarball}" "${PKG_NAME}"
  WORKING_DIRECTORY "${PKG_ROOT}"
  RESULT_VARIABLE rc
)
if(NOT rc EQUAL 0)
  message(FATAL_ERROR "Creating ${tarball} failed (${rc})")
endif()

message(STATUS "Package written: ${tarball}")
