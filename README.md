# Badges

[![License: GPL v2][gpl-badge]][gpl-url]

[![CodeFactor Grade][codefactor-badge]][codefactor-url]

[![CI Android][android-badge]][android-url] [![CI Emscripten][emscripten-badge]][emscripten-url] [![CI FreeBSD][freebsd-badge]][freebsd-url] [![CI Linux][linux-badge]][linux-url] [![CI macOS][macos-badge]][macos-url] [![CI OmniOS][omnios-badge]][omnios-url] [![CI Windows MinGW][windows-mingw-badge]][windows-mingw-url] [![CI Windows MSVC][windows-msvc-badge]][windows-msvc-url]

[![Coverity Scan Analysis][scan-analysis-badge]][scan-analysis-url] [![Coverity Scan][scan-badge]][scan-url]

[![Snapshot build][snapshot-build-badge]][snapshot-build-url] [![Latest snapshot][snapshot-link-badge]][snapshot-link-url]

## asl-releases

Custom version of AS, intended to track the original source and fix some issues.

See [Changes from original AS](doc/fork-changes.md) for the fork's modifications, grouped by snapshot tag, including changes pending the next snapshot.

## Create and install the package

You need a C11 compiler and CMake 3.19 or later. Configure, build and test with:

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --config Release --parallel
cmake -E chdir build ctest -C Release --output-on-failure --parallel
```

CMake chooses an available default generator. To select one explicitly, add an option such as `-G Ninja` when configuring and install that generator's build tool. `CMAKE_BUILD_TYPE` selects the configuration for single-configuration generators; `--config Release` and `ctest -C Release` select it for Visual Studio and other multi-configuration generators. Use a separate build directory when changing generators or toolchains. The `cmake -E chdir` test invocation also works with the minimum supported CMake version.

Install to the configured prefix with:

```bash
cmake --install build --config Release
```

Set `-DCMAKE_INSTALL_PREFIX=/desired/prefix` when configuring to choose that prefix. Installing to a system directory may require administrative privileges. For a staged installation, pass `--prefix /absolute/staging/path` to `cmake --install`; external-catalog builds may then need `AS_MSGPATH` if the staged location differs from the compiled-in library path. Executables go in the configured binary directory, include files in `include/asl`, manpages in `share/man/man1`, and the license/manual in the documentation directory. See [the package layout](doc/assembler-usage.md#delivery) for details.

Message catalogs are embedded by default. Configure with `-DASL_EMBED_MESSAGES=OFF` to install external catalogs in the configured library directory's `asl` subdirectory. Pandoc is optional: it builds the HTML/ODT manual when found, while executables, tests, include files, manpages and the license can be built or installed without it.

Windows snapshots target Windows 7 or later and SSE2 on both x86 and x64. Both use Visual Studio 2022's v143 toolset with the Windows SDK pinned in [WindowsSnapshot.cmake](cmake/WindowsSnapshot.cmake); Visual Studio 2026 dropped Windows 7 targeting. The snapshot configuration sets `_WIN32_WINNT` and `WINVER` to `0x0601`, the executable subsystem version to `6.01`, and links the UCRT and vcruntime statically with `/MT`, so users do not need a separate CRT installation. Packaging checks every shipped executable's subsystem version and CRT DLL dependencies. To reproduce an x64 snapshot configuration, use `cmake -S . -B build -G "Visual Studio 17 2022" -T v143 -A x64 -C cmake/WindowsSnapshot.cmake`; substitute `Win32` for x86. Avoid `-march=native` when building executables for distribution with GCC or Clang.

All assembler CPU families are enabled by default. To build a smaller assembler, pass a semicolon-separated selection, for example `-DASL_CPU_BACKENDS="M68K;Z80"`. Use `ALL` to restore the complete selection or `NONE` for only the CPU-independent assembler. Family names and shared implementation dependencies are listed in [the backend manifest](cmake/Backends.cmake). Selection controls assembler registration; the disassembler is built independently. The `NONE` target is always available, and linking shared implementation code does not enable its CPU family.

CTest registers a test only when all its required families are enabled. Configuration reports the number of registered tests and writes omitted tests and their missing families to `disabled-tests.txt` in the build directory. New regression fixtures must declare their requirements in [RegressionTests.cmake](tests/RegressionTests.cmake), including fixtures that require no family. Diagnostic scripts declare requirements beside their registration in `CMakeLists.txt`.

The build also produces a static assembler library. Installed CMake consumers can use `find_package(ASL CONFIG REQUIRED)` and link `ASL::asl`; the public header is `asl_library.h`. Call `asl_assemble(argc, argv)` with the same arguments accepted by the CLI, including a program name at `argv[0]`. The library copies arguments, returns CLI status codes, and supports successive calls with independent options, symbols and CPU aliases. Assembly inputs and outputs remain file based, diagnostics use the CLI streams and options, and environment settings such as `ASCMD` and `AS_MSGPATH` apply to each invocation.

Library calls must be serialized: the assembler retains process-wide tables and reusable buffers, and recursive entry returns status 5. Fatal assembly errors return status 3 after cleanup instead of terminating the host. Message-catalog initialization failures return 255. The API does not provide independent concurrent assembler instances.

Regression tests call the assembler library directly by default, avoiding the shell and assembler child process for each fixture. The driver passes fixture flags and paths as arguments, supporting quoted flags without shell expansion. Configure with `-DASL_TEST_USE_LIBRARY=OFF` to exercise the original subprocess path. P2BIN conversion and the diagnostic scripts continue to use subprocesses.

This build procedure has been tested on the following environments:

- FreeBSD (x86-64 build)
- Mac OS X (x86-64 build) with Ninja and XCode
- OmniOS (x86-64 build)
- Ubuntu (x86-64 build)
- Windows (32- and 64-bit builds) with MinGW64/MSYS2
- Windows (64-bit build) with Microsoft Visual Studio
- WASM/Emscripten cross compiled from Linux

I would like to know if it works on other circumstances, particularly when cross-compiling.

## Profiling

For repeatable Windows and Linux performance measurements and opt-in profiling builds, see [the benchmark guide](benchmarks/README.md).

## Cross-compiling

To cross-compile, you need to have an appropriate toolchain file for your target, in addition to the actual toolchain. You start by doing a (potentially partial) host build:

```bash
cmake -S . -B build-host -DCMAKE_BUILD_TYPE=Release
cmake --build build-host --config Release --parallel --target rescomp
```

Then you do the cross-compile build itself:

```bash
cmake -S . -B build-target -DCMAKE_BUILD_TYPE=Release \
        -DIMPORT_EXECUTABLES=build-host/ImportExecutables.cmake \
        -DCMAKE_TOOLCHAIN_FILE=/path/to/toolchain/file.cmake
cmake --build build-target --config Release --parallel
```

If the toolchain file defines an appropriate emulator, you can even run the tests:

```bash
cmake -E chdir build-target ctest -C Release --output-on-failure --parallel
```

### Worked cross-compile example: WASM target, Linux host

Here is a full example of how to cross-compile to WASM/Emscripten. This is based on [this][emscripten-gist]. Start by getting the latest SDK:

```bash
cd ~
mkdir emsdk
cd emsdk
git clone https://github.com/emscripten-core/emsdk.git .
./emsdk install latest
./emsdk activate latest
source ./emsdk_env.sh   # Change this to match your shell
```

Then on the `asl-releases` directory:

```bash
cd ~
mkdir asl
cd asl
git clone https://github.com/flamewing/asl-releases.git .
cmake -S . -B build-host -DCMAKE_BUILD_TYPE=Release
cmake --build build-host --config Release --parallel --target rescomp
emcmake cmake -S . -B build-wasm \
        -DIMPORT_EXECUTABLES=build-host/ImportExecutables.cmake
cmake --build build-wasm --parallel
cmake -E chdir build-wasm ctest --output-on-failure --parallel
```

## Building the documentation

The documentation is built by default if you have [Pandoc][pandoc-url] installed and available through the `PATH` environment variable; otherwise, it is skipped.

"Building", in this case, means turning the manual chapters into self-contained HTML and ODT files, which is installed to the configured documentation directory when running `cmake --install build`.

Pandoc can be installed in a few OSes as follows (adapted from [this][pandoc-install]):

- Windows: there are 3 choices: either the [installer][pandoc-releases], or one of the following options:

  ```powershell
  winget install --source winget --exact --id JohnMacFarlane.Pandoc
  ```

  or

  ```powershell
  choco install pandoc
  ```

  If Pandoc is installed separately from the MSYS2 toolchain, add its installation directory to `PATH` before configuring CMake.

- macOS:

  ```bash
  brew install pandoc
  ```

- Linux: use your distro's package manager.

- BSD: use your OS's package manager.

## Preparing your disassembly

This is only relevant for Sonic disassemblies based on older versions of the Sonic Retro community disassemblies.

More recent versions of AS have made a few changes that impact older disassemblies. Here are the changes and how to deal with them:

- AS by default will look for includes in the directory of the current file being assembled. This has an effect on files being included by other files inside a subdirectory. In the S2 Git disassembly, this issue was dealt with in [this commit][subdir-fix-commit], which just adds the disassembly's directory to the command line.
- `moveq` no longer silently sign-extends a value; instead, it gives an error if you do use a value that cannot be represented as a byte sign-extended to 32-bits. This issue was dealt with in [this commit][moveq-fix-commit] in the S2 Git disassembly.
- `phase`/`dephase` were changed to be a stack: you now need a matching `dephase` for every `phase`. This issue was dealt with in [this commit][phase-fix-commit] in the S2 Git disassembly.
- Adding a character constant to an integer results in a character constant, which can overflow the limits of a character and give an error. This issue was dealt with in [this commit][char-fix-commit] in the S2 Git disassembly.

[emscripten-gist]: https://gist.github.com/ericoporto/8ce679ecb862a12795156d31f3ecac49
[subdir-fix-commit]: https://github.com/sonicretro/s2disasm/commit/3357ddcc2b6f5f44fdd09b8014350b76c701ab57
[moveq-fix-commit]: https://github.com/sonicretro/s2disasm/commit/dbaa1b934fe04bde42764e34e42b9a1073a4bd4f
[phase-fix-commit]: https://github.com/sonicretro/s2disasm/commit/dbaa1b934fe04bde42764e34e42b9a1073a4bd4f
[char-fix-commit]: https://github.com/sonicretro/s2disasm/commit/0c1ace5c1b6b57157836d83416615285ca95c605
[gpl-badge]: https://img.shields.io/badge/license-GPL--2.0--or--later-blue
[codefactor-badge]: https://img.shields.io/codefactor/grade/github/flamewing/asl-releases?label=CodeFactor%20Grade&logoColor=white&logo=codefactor
[android-badge]: https://img.shields.io/github/actions/workflow/status/flamewing/asl-releases/ci-android.yml?label=CI%20Android&logoColor=white&logo=android
[emscripten-badge]: https://img.shields.io/github/actions/workflow/status/flamewing/asl-releases/ci-emscripten.yml?label=CI%20Emscripten&logoColor=white&logo=nodedotjs
[freebsd-badge]: https://img.shields.io/github/actions/workflow/status/flamewing/asl-releases/ci-freebsd.yml?label=CI%20FreeBSD&logoColor=white&logo=freebsd
[macos-badge]: https://img.shields.io/github/actions/workflow/status/flamewing/asl-releases/ci-macos.yml?label=CI%20macOS&logoColor=white&logo=Apple
[omnios-badge]: https://img.shields.io/github/actions/workflow/status/flamewing/asl-releases/ci-omnios.yml?label=CI%20OmniOS&logoColor=white&logo=data:image/svg%2bxml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHdpZHRoPSI1MTIiIGhlaWdodD0iNTEyIj48ZyBzdHlsZT0iZmlsbDojZmZmIj48cGF0aCBkPSJNMzE2LjcwOCA1MDcuOTIxYy0zNC40ODItNi4yODQtNTQuMzM1LTEzLjg0Ni03OC40NDMtMjkuODc4LTE0LjU1LTkuNjc2LTMyLjc0LTI2LjkxNy00Mi44NjYtNDAuNjMzLTIyLjI1My0zMC4xNC0zMy41MjQtNjcuODQxLTMxLjg1Ni0xMDYuNTU3IDEuOS00NC4xMDQgMTcuNzY3LTc5Ljk1MyA0OS4xODEtMTExLjEyIDI0LjktMjQuNzA0IDUzLjAyLTQwLjA0IDg4LjUzLTQ4LjI4MiAxNC44OC0zLjQ1NCA0Ny43OTctNC4zIDYzLjc5NS0xLjY0IDcwLjY2NyAxMS43NTIgMTI2LjI1OCA2MS42NSAxNDIuMzYgMTI3Ljc4IDUuOTUgMjQuNDM3IDYuMzUgNTEuMjggMS4xNDIgNzYuNTk4LTEzLjIwNiA2NC4xOTctNjUuMzU4IDExNS4yNjUtMTMzLjg4NCAxMzEuMTAxLTcuNzIzIDEuNzg1LTE1LjQ5IDIuNDQyLTMyLjU3NCAyLjc1Ni0xMi4zMzguMjI3LTIzLjc2Mi4xNzEtMjUuMzg1LS4xMjV6bTQ2LjYzNy03NS4wMTFjMTYuNTkyLTQuNTMzIDMyLjk2My0xNS4yODMgNDQuMzItMjkuMTAzIDYuOTM2LTguNDQyIDE1LjUzNC0yNS4yNyAxOC4xNTItMzUuNTMgNi42MzctMjYuMDEgNC4yNC01NC41MDEtNi40MTktNzYuMjgyLTE3LjkzLTM2LjYzOC01My4xMjgtNTUuOTktOTMuMDUzLTUxLjE2My00MS42NDggNS4wMzYtNzMuNTc5IDM3Ljg5My03OS4zOSA4MS42OTItMS43NzIgMTMuMzU1LS43MzggMzIuMjc2IDIuNDM3IDQ0LjYyIDguOTQzIDM0Ljc2NiAzNC42MjMgNTkuODg3IDY4LjQ5NyA2Ny4wMDIgMTAuMDQ3IDIuMTEgMzUuNzY1IDEuNDEgNDUuNDU2LTEuMjM2eiIgc3R5bGU9ImRpc3BsYXk6aW5saW5lO2ZpbGw6I2ZmZjtzdHJva2Utd2lkdGg6MS4xNzc0MyIgdHJhbnNmb3JtPSJtYXRyaXgoMS4wMDQgMCAwIDEuMDE1IC0yLjE0NCAtMy45MSkiLz48cGF0aCBkPSJNMTQzLjE0NyAzOTYuMzk5Yy0yNi4zNzEtOC43MDgtNTQuNTUtMjQuODIyLTc1Ljg2NC00My4zODZDMzYuMDQ4IDMyNS44MSAxNC4wOTkgMjg3Ljk4OCA0Ljc4NiAyNDUuMzJjLTIuMy0xMC41NC0yLjYzLTE1LjUzLTIuNjUtNDAuMjE0LS4wMi0yNS4wMTIuMjgtMjkuNTY3IDIuNjcyLTQwLjUxIDcuMTg1LTMyLjg3NiAxOS43MzUtNTkuMzIgMzkuOTUyLTg0LjE4NCAzMy4wODMtNDAuNjg2IDgwLjQ5Ny02Ny4xOCAxMzQuMzEzLTc1LjA0OCAxNy45NzItMi42MjggNTIuOTk3LTEuNzEgNjkuNDY3IDEuODIzIDI3Ljg3NiA1Ljk3NyA1OS41NiAxOS42NTQgODEuMDYxIDM0Ljk5MiAzMS4yNTQgMjIuMjk1IDU2Ljg2IDU0LjM2NiA3MC4yMjcgODcuOTU2IDQuMjQ2IDEwLjY2OSAxMC45NzMgMzQuMDYgMTAuMDQ3IDM0LjkzNS0uMjY2LjI1LTUuNzk2LTEuMzAyLTEyLjI5LTMuNDUtMjEuMzYyLTcuMDY5LTQ2LjYxMi0xMC43MjMtNjYuMjcyLTkuNTkxbC0xMC43NzkuNjItNC44ODQtOS44MDJjLTYuMzEyLTEyLjY2Ny0xNi4zODktMjYuMDUzLTI3LjM4Mi0zNi4zNzMtMjEuNTU1LTIwLjIzNS00NC4yOTEtMjkuNjUtNzQuNDYtMzAuODMzLTM4LjEyNS0xLjQ5Ni02Ni43NSA5LjYwNC05MS44NjggMzUuNjI0LTE1LjYwMiAxNi4xNjItMjUuNjg0IDMzLjc0NC0zMS4yODUgNTQuNTU2LTkuMzc0IDM0LjgzOC01LjgwMyA3My44MzggOS41MDYgMTAzLjgwNyA5LjAwNiAxNy42MyAyNC41NDggMzUuMjU0IDM5Ljc4MiA0NS4xMDhsNy45MjcgNS4xMjl2MTguNTMyYzAgMTkuNzEyIDIuNDUgMzguMDY3IDcuMDQ4IDUyLjgxNyAyLjY0MSA4LjQ3MiAyLjc5NSA5LjQyIDEuNTEyIDkuMzM2LS40ODctLjAzMi02LjQ2NC0xLjktMTMuMjgzLTQuMTUxem0xMzMuMTc0LTcuMjIzYy00LjY0MS02Ljk3NS04Ljc0MS0xNS41MDQtMTAuODczLTIyLjYyLTIuNjc0LTguOTIxLTQuMjkzLTI1LjkyNS0zLjQzMy0zNi4wNWwuNzE4LTguNDU1IDcuNzM1LTQuNDZjMTYuNjM2LTkuNTkzIDM3LjM2MS0zMy4wMjEgNDYuNjk3LTUyLjc4NyAzLjk2OS04LjQwMyA0LjUzMi04LjYzIDIxLjIzOC04LjYwNCAxMi43NjguMDIgMjMuMDIgMi4yMSAzMi4zOTkgNi45MTkgOC4xODUgNC4xMDkgMTguNTUgMTIuMjk3IDIzLjEzNyAxOC4yNzdsMy4zMjYgNC4zMzctMi4xODMgNC44OTJjLTE3LjU1IDM5LjM0LTU0LjQ2MiA3NS41MjgtOTcuOTI5IDk2LjAxLTE2LjkyNyA3Ljk3Ni0xNy4xOTQgOC4wMDktMjAuODMyIDIuNTQxeiIgc3R5bGU9ImRpc3BsYXk6aW5saW5lO2ZpbGw6I2ZmZjtzdHJva2Utd2lkdGg6MS4xNzc0MyIgdHJhbnNmb3JtPSJtYXRyaXgoMS4wMDQgMCAwIDEuMDE1IC0yLjE0NCAtMy45MSkiLz48L2c+PC9zdmc+
[linux-badge]: https://img.shields.io/github/actions/workflow/status/flamewing/asl-releases/ci-linux.yml?label=CI%20Linux&logoColor=white&logo=Linux
[windows-mingw-badge]: https://img.shields.io/github/actions/workflow/status/flamewing/asl-releases/ci-windows-mingw.yml?label=CI%20Windows%20MinGW&logoColor=white&logo=Windows
[windows-msvc-badge]: https://img.shields.io/github/actions/workflow/status/flamewing/asl-releases/ci-windows-msvc.yml?label=CI%20Windows%20MSVC&logoColor=white&logo=Windows
[scan-analysis-badge]: https://img.shields.io/github/actions/workflow/status/flamewing/asl-releases/coverity-scan.yml?label=Coverity%20Scan%20Analysis&logoColor=white&logo=data:image/svg+xml;base64,PHN2ZyB2aWV3Qm94PSIwIDAgMjU2IDI1MiIgeG1sbnM9Imh0dHA6Ly93d3cudzMub3JnLzIwMDAvc3ZnIj48cGF0aCBkPSJNMjYuOTUgMTA5LjA4bC0zLjUyLTkuNDUgMzcuOTYgNzAuODloLjg1bDQ3LjMzLTExOC4xM2MuODMtMi41NiA4LjI2LTIxLjc0IDguNTEtMzAuMi42My0yMS44NC0xNC4xLTIzLjgxLTI5Ljc3LTE5LjM5QzM2Ljg3IDE5LjQ2LS4yNCA2Ny44My4wMSAxMjQuNzhjLjIgNTIuOTcgMzIuNjQgOTguMjQgNzguNjUgMTE3LjM4TDI2Ljk1IDEwOS4wOE0xNzQuMzMgNS40OGMtNi4zMiAxMi43LTEzLjEgMjYuMzctMjEuNjggNDguMDhMNzkuMjIgMjQyLjM5YzE1LjA5IDYuMiAzMS42MyA5LjYgNDguOTYgOS41MiA3MC41LS4yNyAxMjcuNDItNTcuNjcgMTI3LjEzLTEyOC4xOC0uMjItNTMuODMtMzMuNzYtOTkuNy04MC45OC0xMTguMjYiIGZpbGw9IiNmZmYiLz48L3N2Zz4=
[scan-badge]: https://img.shields.io/coverity/scan/flamewing-asl-releases?label=Coverity%20Scan%20Results&logoColor=white&logo=data:image/svg+xml;base64,PHN2ZyB2aWV3Qm94PSIwIDAgMjU2IDI1MiIgeG1sbnM9Imh0dHA6Ly93d3cudzMub3JnLzIwMDAvc3ZnIj48cGF0aCBkPSJNMjYuOTUgMTA5LjA4bC0zLjUyLTkuNDUgMzcuOTYgNzAuODloLjg1bDQ3LjMzLTExOC4xM2MuODMtMi41NiA4LjI2LTIxLjc0IDguNTEtMzAuMi42My0yMS44NC0xNC4xLTIzLjgxLTI5Ljc3LTE5LjM5QzM2Ljg3IDE5LjQ2LS4yNCA2Ny44My4wMSAxMjQuNzhjLjIgNTIuOTcgMzIuNjQgOTguMjQgNzguNjUgMTE3LjM4TDI2Ljk1IDEwOS4wOE0xNzQuMzMgNS40OGMtNi4zMiAxMi43LTEzLjEgMjYuMzctMjEuNjggNDguMDhMNzkuMjIgMjQyLjM5YzE1LjA5IDYuMiAzMS42MyA5LjYgNDguOTYgOS41MiA3MC41LS4yNyAxMjcuNDItNTcuNjcgMTI3LjEzLTEyOC4xOC0uMjItNTMuODMtMzMuNzYtOTkuNy04MC45OC0xMTguMjYiIGZpbGw9IiNmZmYiLz48L3N2Zz4=
[snapshot-build-badge]: https://img.shields.io/github/actions/workflow/status/flamewing/asl-releases/snapshots.yml?label=Snapshot%20build
[snapshot-link-badge]: https://img.shields.io/github/release-date/flamewing/asl-releases?label=Latest%20snapshot
[gpl-url]: https://www.gnu.org/licenses/gpl-2.0
[codefactor-url]: https://www.codefactor.io/repository/github/flamewing/asl-releases
[android-url]: https://github.com/flamewing/asl-releases/actions/workflows/ci-android.yml
[emscripten-url]: https://github.com/flamewing/asl-releases/actions/workflows/ci-emscripten.yml
[freebsd-url]: https://github.com/flamewing/asl-releases/actions/workflows/ci-freebsd.yml
[macos-url]: https://github.com/flamewing/asl-releases/actions/workflows/ci-macos.yml
[omnios-url]: https://github.com/flamewing/asl-releases/actions/workflows/ci-omnios.yml
[linux-url]: https://github.com/flamewing/asl-releases/actions/workflows/ci-linux.yml
[windows-mingw-url]: https://github.com/flamewing/asl-releases/actions/workflows/ci-windows-mingw.yml
[windows-msvc-url]: https://github.com/flamewing/asl-releases/actions/workflows/ci-windows-msvc.yml
[scan-analysis-url]: https://github.com/flamewing/asl-releases/actions/workflows/coverity-scan.yml
[scan-url]: https://scan.coverity.com/projects/flamewing-asl-releases
[snapshot-build-url]: https://github.com/flamewing/asl-releases/actions/workflows/snapshots.yml
[snapshot-link-url]: https://github.com/flamewing/asl-releases/releases/latest
[pandoc-url]: https://pandoc.org
[pandoc-releases]: https://github.com/jgm/pandoc/releases/tag/3.1.13
[pandoc-install]: https://pandoc.org/installing.html
[pandoc-msys2]: https://github.com/msys2/MINGW-packages/issues/12485
