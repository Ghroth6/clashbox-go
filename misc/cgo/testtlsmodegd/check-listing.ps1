[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Listing,
    [Parameter(Mandatory)][string]$Report
)
$ErrorActionPreference='Stop'
$taskFunction=''
$taskState=-1
$taskInDescriptor=$false
$taskCounts=@{BarrierBetweenABI0Calls=0;WaitBetweenABI0Calls=0}
$taskFailures=[Collections.Generic.List[string]]::new()
$taskPoints=[Collections.Generic.List[object]]::new()
$taskLoopFound=$false
foreach ($taskLine in Get-Content -LiteralPath $Listing) {
    if ($taskLine -match '^testtlsmodegd/asmcheck\.(BarrierBetweenABI0Calls|WaitBetweenABI0Calls) STEXT') {
        $taskFunction=$Matches[1]; $taskState=-1; $taskInDescriptor=$false
        continue
    }
    if ($taskLine -match '^\S+ STEXT') { $taskFunction=''; continue }
    if (!$taskFunction -or $taskLine -notmatch '^\s+0x[0-9a-f]+\s+(\d+)\s+\(.*\)\s+(.+)$') { continue }
    $taskPc=[int]$Matches[1]
    $taskOp=$Matches[2]
    if ($taskOp -match '^PCDATA\s+\$0,\s+\$(-?\d+)') {
        $taskState=[int]$Matches[1]
        continue
    }
    if ($taskOp -eq 'PUSHFQ') {
        $taskInDescriptor=$true
        $taskCounts[$taskFunction]++
    }
    if ($taskInDescriptor) {
        $taskPoints.Add([ordered]@{function=$taskFunction;pc=$taskPc;operation=$taskOp;unsafeState=$taskState})
        if ($taskState -ne -2) { $taskFailures.Add("$taskFunction PC $taskPc descriptor/access is not unsafe: $taskOp") }
        if ($taskOp -match '^MOVQ\s+.*TLS\*1') { $taskInDescriptor=$false }
    }
    if ($taskFunction -eq 'WaitBetweenABI0Calls' -and $taskOp -match '^JEQ\s+(\d+)$' -and [int]$Matches[1] -lt $taskPc) {
        $taskLoopFound=$true
        $taskPoints.Add([ordered]@{function=$taskFunction;pc=$taskPc;operation=$taskOp;unsafeState=$taskState})
        if ($taskState -ne -1) { $taskFailures.Add("Atomic loop PC $taskPc must remain asynchronously preemptible") }
    }
}
foreach ($taskName in $taskCounts.Keys) {
    if ($taskCounts[$taskName] -ne 2) { $taskFailures.Add("Expected two actual descriptor sequences in $taskName") }
}
if (!$taskLoopFound) { $taskFailures.Add('The compiled atomic-loop branch was not found') }
[ordered]@{passed=($taskFailures.Count -eq 0);failures=@($taskFailures);points=@($taskPoints)} |
    ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $Report -Encoding utf8NoBOM
if ($taskFailures.Count) { throw "TLS metadata regression: $($taskFailures.Count) failures; see $Report" }
Write-Output 'TLSMODEGD_METADATA_PASS: each descriptor/access unsafe, write-barrier transition preserved, atomic loop safe'
