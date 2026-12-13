param([string]$Python)

$ErrorActionPreference = 'Stop'
$server = Join-Path $PSScriptRoot 'backend/server.py'
if ($Python) {
    & $Python $server
    exit $LASTEXITCODE
}

$launcher = Get-Command py.exe -ErrorAction SilentlyContinue
if ($launcher) {
    & $launcher.Source -3 -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)' 2>$null
    if ($LASTEXITCODE -eq 0) {
        & $launcher.Source -3 $server
        exit $LASTEXITCODE
    }
}

$runtime = Get-AppxPackage -Name 'OpenAI.CodexPrimaryRuntime' -ErrorAction SilentlyContinue |
    Sort-Object Version -Descending |
    Select-Object -First 1
if ($runtime) {
    $bundledPython = Join-Path $runtime.InstallLocation 'dependencies/python/python.exe'
    if (Test-Path -LiteralPath $bundledPython -PathType Leaf) {
        & $bundledPython $server
        exit $LASTEXITCODE
    }
}

throw 'Python 3.10 or later is required. Install Python or pass its executable path with -Python.'
