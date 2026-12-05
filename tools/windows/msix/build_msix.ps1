# Packs a built Windows game folder into MSIX packages (Windows only: needs makeappx/signtool from the Windows SDK,
# which GitHub's windows-latest runners have, and Python with Pillow).
#   pwsh tools/windows/msix/build_msix.ps1 -GameDir <folder with the .exe> -OutDir <out> [-Version 0.35] [-TestInstall]
# (-Version: the game version; default VERSION in src/ui/main.gd)
# Writes:
#   <out>/<Name>-<version>-store.msix  unsigned Store package (only when store_identity.json is filled in; the
#                                      Store signs it)
#   <out>/<Name>-<version>-store.msixbundle  the same package as a bundle: upload this one to Partner Center
#   <out>/<Name>-<version>-test.msix   test identity, signed with a throwaway certificate
# -TestInstall installs the test package, runs the installed game headless with --smoke-test through its app
# execution alias, checks "SMOKE RESULT: n passed, 0 failed", then uninstalls it. Needs an elevated shell (CI is).
param(
  [Parameter(Mandatory = $true)][string]$GameDir,
  [Parameter(Mandatory = $true)][string]$OutDir,
  [string]$Version = "",
  [switch]$TestInstall
)
$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$layoutScript = Join-Path $here "make_msix_layout.py"
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$OutDir = (Resolve-Path $OutDir).Path
$GameDir = (Resolve-Path $GameDir).Path

function Find-SdkTool($name) {
  $kits = Join-Path ${env:ProgramFiles(x86)} "Windows Kits\10\bin"
  $tool = Get-ChildItem -Path $kits -Recurse -Filter $name -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -match "\\x64\\" } | Sort-Object FullName -Descending | Select-Object -First 1
  if (-not $tool) { throw "$name not found under $kits (install the Windows SDK)" }
  return $tool.FullName
}
$makeappx = Find-SdkTool "makeappx.exe"
$signtool = Find-SdkTool "signtool.exe"
Write-Host "makeappx: $makeappx"

function Make-Package([string[]]$layoutArgs, [string]$suffix) {
  if ($Version) { $layoutArgs = @($layoutArgs) + @("--version", $Version) }
  $layout = Join-Path $env:RUNNER_TEMP "msix_layout_$suffix"
  if (-not $env:RUNNER_TEMP) { $layout = Join-Path ([IO.Path]::GetTempPath()) "msix_layout_$suffix" }
  $info = (& python $layoutScript $GameDir $layout @layoutArgs | Select-Object -Last 1) | ConvertFrom-Json
  if ($LASTEXITCODE -ne 0) { throw "make_msix_layout.py failed" }
  $base = [IO.Path]::GetFileNameWithoutExtension($info.executable)
  $out = Join-Path $OutDir ("{0}-{1}-{2}.msix" -f $base, $info.version, $suffix)
  & $makeappx pack /d $layout /p $out /o | Out-Host
  if ($LASTEXITCODE -ne 0) { throw "makeappx pack failed for $suffix" }
  Write-Host "Packed $out ($([math]::Round((Get-Item $out).Length / 1MB)) MB)"
  return @{ Path = $out; Info = $info; Layout = $layout }
}

$store = $null
$identity = Get-Content (Join-Path $here "store_identity.json") -Raw | ConvertFrom-Json
if ($identity.identity_name -and $identity.publisher -and $identity.publisher_display_name) {
  $store = Make-Package @() "store"
} else {
  Write-Host "store_identity.json is not filled in yet: no Store package, test package only"
}
if ($store) {
  # Partner Center prefers a bundle (.msixbundle) even with one architecture; upload this one.
  $bundleIn = Join-Path $OutDir "bundle_in"
  New-Item -ItemType Directory -Force -Path $bundleIn | Out-Null
  Copy-Item $store.Path $bundleIn
  $bundle = [IO.Path]::ChangeExtension($store.Path, ".msixbundle")
  & $makeappx bundle /d $bundleIn /p $bundle /bv $store.Info.version /o | Out-Host
  if ($LASTEXITCODE -ne 0) { throw "makeappx bundle failed" }
  Remove-Item -Recurse -Force $bundleIn
  Write-Host "Bundled $bundle ($([math]::Round((Get-Item $bundle).Length / 1MB)) MB)"
}
$test = Make-Package @("--test") "test"

# Throwaway certificate whose subject matches the test publisher; trusted on this machine only.
$cert = New-SelfSignedCertificate -Type Custom -Subject $test.Info.publisher -KeyUsage DigitalSignature `
  -FriendlyName "Realmsworn MSIX test" -CertStoreLocation "Cert:\CurrentUser\My" `
  -TextExtension @("2.5.29.37={text}1.3.6.1.5.5.7.3.3", "2.5.29.19={text}")
$pfx = Join-Path $OutDir "msix_test_cert.pfx"
$pw = ConvertTo-SecureString -String "msix-test" -Force -AsPlainText
Export-PfxCertificate -Cert $cert -FilePath $pfx -Password $pw | Out-Null
& $signtool sign /fd SHA256 /f $pfx /p "msix-test" $test.Path | Out-Host
if ($LASTEXITCODE -ne 0) { throw "signtool failed" }
Remove-Item $pfx

if ($TestInstall) {
  $cer = Join-Path $OutDir "msix_test_cert.cer"
  Export-Certificate -Cert $cert -FilePath $cer | Out-Null
  Import-Certificate -FilePath $cer -CertStoreLocation "Cert:\LocalMachine\TrustedPeople" | Out-Null
  Remove-Item $cer
  Add-AppxPackage -Path $test.Path
  $pkg = Get-AppxPackage -Name $test.Info.identity
  if (-not $pkg) { throw "the test package did not install" }
  Write-Host "Installed $($pkg.PackageFullName) at $($pkg.InstallLocation)"
  $alias = Join-Path $env:LOCALAPPDATA ("Microsoft\WindowsApps\" + $test.Info.executable)
  $log = Join-Path $OutDir "msix_smoke_output.txt"
  for ($i = 0; $i -lt 20 -and -not (Test-Path $alias); $i++) { Start-Sleep -Seconds 1 }
  if (-not (Test-Path $alias)) { throw "app execution alias $alias did not appear" }
  $proc = Start-Process -FilePath $alias -ArgumentList @("--headless", "--log-file", "`"$log`"", "--", "--smoke-test") `
    -PassThru -Wait
  Get-Content $log -ErrorAction SilentlyContinue | Out-Host
  Remove-AppxPackage -Package $pkg.PackageFullName
  if (-not (Select-String -Path $log -Pattern "SMOKE RESULT: \d+ passed, 0 failed" -Quiet)) {
    throw "the installed package failed its smoke test (exit $($proc.ExitCode))"
  }
  if (Select-String -Path $log -Pattern "SCRIPT ERROR" -Quiet) { throw "script errors in the installed package" }
  Write-Host "Installed package passed its smoke test"
}
Remove-Item -Recurse -Force $test.Layout
if ($store) { Remove-Item -Recurse -Force $store.Layout }
