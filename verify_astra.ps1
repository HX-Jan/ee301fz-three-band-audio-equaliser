param(
    [string]$Matlab = 'matlab.exe',
    [string]$Python = 'python.exe',
    [switch]$Quick
)
$ErrorActionPreference = 'Stop'
$previousOutput = $env:ASTRA_OUTPUT
$previousUtf8 = $env:PYTHONUTF8
Push-Location -LiteralPath $PSScriptRoot
try {
    $env:PYTHONUTF8 = '1'
    $env:ASTRA_OUTPUT = Join-Path ([IO.Path]::GetTempPath()) ("Astra-" + [guid]::NewGuid().ToString('N'))
    Write-Host "Evidence directory $env:ASTRA_OUTPUT"
    & $Python -B -c "import sys,numpy,scipy; assert sys.version_info >= (3,10)"
    if ($LASTEXITCODE) { throw 'Check the Python interpreter, NumPy and SciPy.' }
    $timing = if ($Quick) { 'false' } else { 'true' }
    & $Matlab -batch "run_design_acceptance(getenv('ASTRA_OUTPUT'),$timing);"
    if ($LASTEXITCODE) { throw 'MATLAB acceptance failed.' }
    & $Python -B src/evaluation/verify_design.py $env:ASTRA_OUTPUT
    if ($LASTEXITCODE) { throw 'SciPy verification failed.' }
    Write-Output (Join-Path $env:ASTRA_OUTPUT 'verified.json')
}
finally {
    Pop-Location
    $env:PYTHONUTF8 = $previousUtf8
    $env:ASTRA_OUTPUT = $previousOutput
}
