param(
    [Parameter(Mandatory=$true)][int]$MatlabProcessId,
    [Parameter(Mandatory=$true)][ValidateSet('before','after')][string]$Phase,
    [Parameter(Mandatory=$true)][string]$Conditions,
    [Parameter(Mandatory=$true)][string]$GuiSourceFile,
    [Parameter(Mandatory=$true)][string]$OutputFile,
    [ValidateRange(5,60)][int]$IntervalSeconds=30,
    [ValidateRange(1,5)][int]$Samples=3
)
$ErrorActionPreference='Stop'
$matlab=Get-Process -Id $MatlabProcessId
if ($matlab.ProcessName -ne 'MATLAB') { throw 'The selected process is not MATLAB.' }
$started=$matlab.StartTime.ToString('o')
$identity=@{Pid=$matlab.Id;Name=$matlab.ProcessName;Path=$matlab.Path;ProcessStarted=$started}
$measurements=@()
for ($sample=1; $sample -le $Samples; $sample++) {
    $matlab.Refresh()
    $begin=Get-Date
    $cpu=$matlab.TotalProcessorTime.TotalSeconds
    Start-Sleep -Seconds $IntervalSeconds
    $matlab.Refresh()
    $end=Get-Date
    if ($matlab.HasExited -or $matlab.StartTime.ToString('o') -ne $started) { throw 'MATLAB identity changed.' }
    $wall=($end-$begin).TotalSeconds
    $delta=$matlab.TotalProcessorTime.TotalSeconds-$cpu
    $measurements+=@{Sample=$sample;Start=$begin.ToString('o');End=$end.ToString('o');WallSeconds=$wall;
        CpuSeconds=$delta;PercentOneCore=100*$delta/$wall;PercentMachine=100*$delta/$wall/[Environment]::ProcessorCount}
    Write-Output ('{0} sample {1}: {2:N3}% of one core' -f $Phase,$sample,(100*$delta/$wall))
}
@{Phase=$Phase;Conditions=$Conditions;Identity=$identity;LogicalProcessors=[Environment]::ProcessorCount;
    GuiSourceFile=$GuiSourceFile;GuiSha256=(Get-FileHash -LiteralPath $GuiSourceFile -Algorithm SHA256).Hash;
    Samples=$measurements} | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $OutputFile -Encoding UTF8
