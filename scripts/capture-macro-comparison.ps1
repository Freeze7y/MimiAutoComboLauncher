param(
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9_.:-]+$')][string]$Serial,
    [Parameter(Mandatory)][ValidateSet('factory','mimi','prepare','ui-panel')][string]$Label,
    [ValidateRange(10,120)][int]$Seconds = 45,
    [ValidatePattern('^[A-Za-z0-9_.]+$')][string]$Game = 'com.tencent.tmgp.sgame'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$adb = Join-Path $root 'tools/platform-tools/adb.exe'
$state = & $adb -s $Serial get-state 2>&1
if ($LASTEXITCODE -ne 0 -or "$state".Trim() -ne 'device') { throw 'Device not connected or not authorized.' }
$out = Join-Path $root ("analysis/dynamic/{0}-{1}-{2}" -f $Label,(Get-Date -Format 'yyyyMMdd-HHmmss'),[guid]::NewGuid().ToString('N').Substring(0,8))
New-Item -ItemType Directory -Path $out | Out-Null
function Save-Adb([string]$Name, [string[]]$Arguments) {
    & $adb -s $Serial @Arguments 2>&1 | Set-Content -Encoding utf8 (Join-Path $out "$Name.txt")
    [pscustomobject]@{file=$Name;exitCode=$LASTEXITCODE;arguments=$Arguments;time=(Get-Date -Format o)} | ConvertTo-Json -Compress | Add-Content (Join-Path $out 'commands.jsonl')
}
function Snapshot([string]$Phase) {
    Save-Adb "$Phase-services" @('shell','dumpsys','-t','10','activity','services','com.blackshark.macro')
    Save-Adb "$Phase-activities" @('shell','dumpsys','-t','10','activity','activities')
    Save-Adb "$Phase-windows" @('shell','dumpsys','-t','10','window','windows')
    Save-Adb "$Phase-processes" @('shell','ps','-A')
}
Save-Adb 'device' @('shell','getprop')
foreach ($pkg in @('com.blackshark.macro','dev.local.nativemacrohelper',$Game)) {
    Save-Adb "package-$pkg" @('shell','dumpsys','-t','10','package',$pkg)
    Save-Adb "appops-$pkg" @('shell','cmd','appops','get',$pkg)
}
# No log buffer clearing, force-stop, grant, or settings mutations.
$proc = Start-Process -FilePath $adb -ArgumentList @('-s',$Serial,'logcat','-v','threadtime','-b','main','-b','system','-b','crash','-T','1') -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $out 'logcat.txt') -RedirectStandardError (Join-Path $out 'logcat-error.txt')
try {
    Snapshot 'before'
    Write-Host "Capture $Label for $Seconds seconds: perform ONE chosen action now, keep the resulting screen visible."
    if ($proc.WaitForExit($Seconds * 1000)) { throw 'Logcat exited early; inspect logcat-error.txt.' }
    Snapshot 'after'
} finally {
    if (!$proc.HasExited) { $proc.Kill(); $proc.WaitForExit() }
    $proc.Dispose()
}
Select-String -LiteralPath (Join-Path $out 'logcat.txt') -Pattern 'macro|WakePath|Permission Denial|WindowManager|ActivityManager|ActivityTaskManager|SecurityException|gamePackage|clickIcon' | ForEach-Object { $_.Line } | Set-Content -Encoding utf8 (Join-Path $out 'relevant-logcat.txt')
Write-Output "Saved: $out"
