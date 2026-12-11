param(
  [Parameter(Mandatory=$true)][string]$PriorSetup,
  [Parameter(Mandatory=$true)][string]$MigrationSetup,
  [Parameter(Mandatory=$true)][string]$BuildJson
)
$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest
if ($env:GITHUB_ACTIONS -ne "true" -or $env:RUNNER_OS -ne "Windows" -or -not $env:RUNNER_TEMP) {
  throw "Only run in a disposable, unprivileged Windows GitHub CI runner. It writes a temporary installation and HKCU entry."
}
$reg = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\TongChatNative"
if (Test-Path $reg) { throw "Runner already has a TongChat installation; do not touch it." }

$old = (Resolve-Path $PriorSetup).Path
$new = (Resolve-Path $MigrationSetup).Path
$build = Get-Content -Raw $BuildJson | ConvertFrom-Json
$oldHash = "d9a1c62c8ce02fb191a522ec4d00be7aecc06f09ec4ebcbc4b6afb92509cd46a"
if ((Get-FileHash -Algorithm SHA256 $old).Hash.ToLowerInvariant() -ne $oldHash) { throw "The baseline is not the pinned 0.4.1 setup." }
if ((Get-FileHash -Algorithm SHA256 $new).Hash.ToLowerInvariant() -ne $build.migrationInstaller.sha256) { throw "Migration setup has the wrong hash." }
if ((Get-Item $new).Length -ne $build.migrationInstaller.sizeBytes) { throw "Migration setup has the wrong size." }

$work = Join-Path $env:RUNNER_TEMP ("TongChatV3Fixture-" + [Guid]::NewGuid().ToString("N"))
$program = Join-Path $work "Installed"
$dataEnv = Join-Path $work "MockLocalAppData"
$fixture = Join-Path $PSScriptRoot "native_windows_session_fixture.py"
$previous = $env:LOCALAPPDATA
try {
  New-Item -ItemType Directory $dataEnv -Force | Out-Null
  $env:LOCALAPPDATA = $dataEnv
  $p = Start-Process -FilePath $old -ArgumentList "/S /D=$program" -PassThru -Wait
  if ($p.ExitCode -ne 0) { throw "The old installer failed, exit code $($p.ExitCode)." }
  if ((Get-ItemProperty $reg).InstallLocation -ne $program) { throw "Old test install directory mismatch." }
  $python = Join-Path $program "runtime\python.exe"
  & $python $fixture seed $work $program $build.pinModulusHexSha256
  if ($LASTEXITCODE -ne 0) { throw "The old DPAPI fixture couldn't be populated." }

  # No /D override: verifies the new installer picks the same existing Windows program directory.
  $p = Start-Process -FilePath $new -ArgumentList "/S" -PassThru -Wait
  if ($p.ExitCode -ne 0) { throw "Migration failed, exit code $($p.ExitCode)." }
  $regValues = Get-ItemProperty $reg
  if ($regValues.InstallLocation -ne $program -or $regValues.DisplayVersion -ne "0.4.2") { throw "Existing directory/version not retained correctly." }
  & $python $fixture check $work $program $build.pinModulusHexSha256
  if ($LASTEXITCODE -ne 0) { throw "Migration failed to retain the existing Windows session/cache." }

  Write-Output "Real Windows NSIS install + valid DPAPI session persistence passed. No account/network access."
} finally {
  $env:LOCALAPPDATA = $previous
  if ((Test-Path $reg) -and (Get-ItemProperty $reg).InstallLocation -eq $program) {
    Remove-Item $reg -Recurse
  }
  if (Test-Path $work) { Remove-Item $work -Recurse -Force }
}
