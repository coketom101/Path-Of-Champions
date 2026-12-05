# Scans a folder (the built game, the APK) with Microsoft Defender Antivirus on a Windows machine, with the latest
# signatures, so a false "virus" detection is caught before a build is published. Used by the Windows build and
# Release workflows on GitHub's windows-latest runners; it also works on any Windows PC (run PowerShell as admin).
#   pwsh tools/windows/defender_scan.ps1 <folder> [-Report defender_report.txt]
# Exit code 0 = nothing found, 2 = Defender flagged something (the names are printed; see docs/SECURITY_WARNINGS.md
# for how to report a false positive to Microsoft), 3 = Defender could not scan.
param(
  [Parameter(Mandatory = $true)][string]$Path,
  [string]$Report = "defender_report.txt"
)
$ErrorActionPreference = "Continue"
$full = (Resolve-Path $Path).Path
$mp = Join-Path $env:ProgramFiles "Windows Defender\MpCmdRun.exe"
"Defender scan of $full" | Tee-Object -FilePath $Report
if (-not (Test-Path $mp)) { "MpCmdRun.exe not found: Defender is not installed here" | Tee-Object -FilePath $Report -Append; exit 3 }
try {
  Update-MpSignature -ErrorAction Stop
} catch {
  "Update-MpSignature failed ($($_.Exception.Message)); trying MpCmdRun -SignatureUpdate" | Tee-Object -FilePath $Report -Append
  & $mp -SignatureUpdate | Out-Null
}
$status = Get-MpComputerStatus
"Engine $($status.AMEngineVersion), signatures $($status.AntivirusSignatureVersion) from $($status.AntivirusSignatureLastUpdated)" | Tee-Object -FilePath $Report -Append
$started = Get-Date
# -DisableRemediation: report only, never delete or quarantine the files being checked.
$out = & $mp -Scan -ScanType 3 -File $full -DisableRemediation 2>&1
$code = $LASTEXITCODE
$out | Tee-Object -FilePath $Report -Append
$found = Get-MpThreatDetection -ErrorAction SilentlyContinue | Where-Object { $_.InitialDetectionTime -ge $started.AddMinutes(-1) }
foreach ($d in $found) {
  $t = Get-MpThreat -ThreatID $d.ThreatID -ErrorAction SilentlyContinue
  "FLAGGED: $($t.ThreatName) in $($d.Resources -join ', ')" | Tee-Object -FilePath $Report -Append
}
if ($code -eq 2 -or $found) { "RESULT: Defender flagged the build (exit $code)" | Tee-Object -FilePath $Report -Append; exit 2 }
if ($code -ne 0) { "RESULT: Defender could not finish the scan (exit $code)" | Tee-Object -FilePath $Report -Append; exit 3 }
"RESULT: clean ($((Get-ChildItem -Recurse -File $full | Measure-Object).Count) files)" | Tee-Object -FilePath $Report -Append
exit 0
