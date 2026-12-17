# OpenCPN 5.14.2 plugin API files

Files needed to build the plugin without a local OpenCPN build tree.

| File | Source |
|---|---|
| `include/ocpn_plugin.h` | OpenCPN source, `include/ocpn_plugin.h` at commit `37fcbabdd29c7a3a5543d8679772ab6216c16447` (the build reported as `5.14.2-0+37fcbab`). OpenCPN is licensed under GPL v2 or later. |
| `lib/opencpn.def` | Export list of the official 32-bit Windows `opencpn.exe` 5.14.2, created with `dumpbin /exports`. |

On Windows, CMake turns `opencpn.def` into the 32-bit import library `opencpn.lib`
(`lib.exe /def:opencpn.def /machine:x86`), so the plugin can link against the
functions that the official `opencpn.exe` exports. Linux and macOS only need the header.

To update for another OpenCPN release, replace the header with the one from that
release and regenerate the export list from its `opencpn.exe`:

```powershell
dumpbin /nologo /exports opencpn.exe > exports.txt
# keep the symbol names (4th column) under "EXPORTS", with "NAME opencpn.exe" on the first line
```
