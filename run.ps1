$ErrorActionPreference = 'Stop'
python "$PSScriptRoot/scripts/run.py"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
