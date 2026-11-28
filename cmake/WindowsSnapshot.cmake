# Initial cache for Windows snapshots and their VS 2022 CI configurations.
# Select VS 2022/v143 in the generator arguments; VS 2026 dropped Win7 support.
# Pin the SDK as well, including the static UCRT libraries it supplies.
set(CMAKE_SYSTEM_VERSION "10.0.26100.0" CACHE STRING "Windows snapshot SDK")
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>" CACHE STRING "Static CRT for standalone snapshots")
set(CMAKE_C_FLAGS "/arch:SSE2 /D_WIN32_WINNT=0x0601 /DWINVER=0x0601" CACHE STRING "SSE2 and Windows 7 API baseline")
set(CMAKE_EXE_LINKER_FLAGS "/SUBSYSTEM:CONSOLE,6.01" CACHE STRING "Windows 7 minimum subsystem version")
