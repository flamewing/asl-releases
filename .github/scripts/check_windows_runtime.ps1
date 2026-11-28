param([Parameter(Mandatory = $true)][string]$BuildDirectory)

$ErrorActionPreference = 'Stop'
$linkerEntry = Select-String -LiteralPath "$BuildDirectory/CMakeCache.txt" -Pattern '^CMAKE_LINKER:FILEPATH=(.+)$'
if (-not $linkerEntry) {
    throw 'Cannot find the MSVC linker in CMakeCache.txt.'
}
$dumpbin = Join-Path (Split-Path $linkerEntry.Matches[0].Groups[1].Value) 'dumpbin.exe'

# /MT must keep the UCRT and vcruntime inside every shipped executable.
# Check the finished binaries so a configuration regression fails packaging.
foreach ($tool in 'asl', 'alink', 'dasl', 'p2bin', 'p2hex', 'pbind', 'plist') {
    $executable = Join-Path $BuildDirectory "Release/$tool.exe"
    $dependencies = & $dumpbin /nologo /dependents $executable
    if ($LASTEXITCODE -ne 0) {
        throw "Cannot inspect dependencies of $executable."
    }
    $runtimeImports = $dependencies -match '(?i)\b(api-ms-win-crt-[\w-]+|ucrtbased?|vcruntime[\w]*|msvcp[\w]*|msvcr[\w]*|msvcrt)\.dll\b'
    if ($runtimeImports) {
        throw "Unexpected runtime DLL dependency in ${executable}: $runtimeImports"
    }

    # The subsystem version occupies the same offsets in PE32 and PE32+.
    $reader = [System.IO.BinaryReader]::new([System.IO.File]::OpenRead((Resolve-Path -LiteralPath $executable).Path))
    try {
        $reader.BaseStream.Position = 0x3c
        $peOffset = $reader.ReadUInt32()
        $reader.BaseStream.Position = $peOffset + 24 + 48
        $major = $reader.ReadUInt16()
        $minor = $reader.ReadUInt16()
        if ($major -ne 6 -or $minor -ne 1) {
            throw "Unexpected subsystem version in ${executable}: $major.$minor (expected Windows 7 / 6.1)."
        }
    } finally {
        $reader.Dispose()
    }
    Write-Host "$executable targets subsystem 6.1 and has no CRT DLL dependencies."
}
