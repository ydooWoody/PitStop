param(
    [ValidateSet('TM2','Turbo')][string]$Game='TM2',
    [switch]$WarmOnly,
    [switch]$ChooseInstall,
    [switch]$ShowLaunch,
    [ValidateSet('Stations','Lagoon','Canyon','Valley','Stadium')][string]$Title='Stations',
    [switch]$ReadAhead,
    [switch]$DeepRead,
    [switch]$ProfileLoads,
    [ValidateRange(1,24)][int]$Workers=6,
    [ValidateRange(1,60)][int]$Seconds=15
)
$ErrorActionPreference='Stop'
$docs=[Environment]::GetFolderPath('MyDocuments')
if ($Game -eq 'TM2') {
    $name='Maniaplanet'
    $op='Openplanet4'
} else {
    $name='TrackmaniaTurbo'
    $op='OpenplanetTurbo'
}
if (!$ChooseInstall -and !$ShowLaunch -and !$WarmOnly -and (Get-Process -Name $name -ErrorAction SilentlyContinue)) { throw "$name is already running." }
$root=Join-Path $docs $name
$logDir="$HOME\$op\PluginStorage\PitStop"
. "$PSScriptRoot\GameInstall.ps1"
if (!$ShowLaunch) {[IO.Directory]::CreateDirectory($logDir) | Out-Null}
$choices=@(Find-PitStopGames $Game)
$gameInstall=Select-PitStopInstall $choices $Game "$logDir\installation.txt" -Choose:$ChooseInstall -Preview:$ShowLaunch
$plan=New-PitStopLaunchPlan $gameInstall $Game $Title
$install=$plan.Folder
Write-Host "PitStop $Game via $install"
if (!$gameInstall.Openplanet) {Write-Warning "Openplanet.dll not found in $install. Install Openplanet there to use PitStop in game."}
if ($ShowLaunch) {Write-Host "Launch $($plan.Launch) | Requested pack $($plan.Pack)"; return}
if ($ChooseInstall) {return}
$log="$logDir\launch.log"
function Write-Timing([string]$message) {
    $line="$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff') $message"
    Write-Host $line
    Add-Content -LiteralPath $log -Value $line -Encoding UTF8
}
Write-Timing "$Game warmOnly=$WarmOnly workers=$Workers"
if (!$WarmOnly) {
    if ($ProfileLoads) {
        Start-Process -FilePath powershell.exe -WindowStyle Hidden -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"' + "$PSScriptRoot\Profile.ps1" + '"'),'-Game',$Game,'-Seconds','480')
    }
    if ($plan.Pack) {
        $id=$plan.Pack
        if (!(Test-Path -LiteralPath "$root\Packs\$id.Title.Pack.gbx")) { throw "Missing title $id" }
        [IO.File]::WriteAllLines("$logDir\enter.txt",@($id,[DateTimeOffset]::UtcNow.ToUnixTimeSeconds().ToString()),[Text.UTF8Encoding]::new($false))
    }
    if ($plan.Launch.StartsWith('steam://')) { Start-Process -FilePath $plan.Launch }
    else { Start-Process -FilePath $plan.Launch -WorkingDirectory $install }
    Start-Process -FilePath powershell.exe -WindowStyle Hidden -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"' + "$PSScriptRoot\Watch.ps1" + '"'),'-Name',$name)
    if (!$ReadAhead) { return }
}
Add-Type -Path "$PSScriptRoot\ReadAhead.cs"
$timer=[Diagnostics.Stopwatch]::StartNew()
foreach ($leaf in 'User.FidCache.Gbx','checksum.txt','Default.SystemConfig.Gbx') {
    $item=Get-Item -LiteralPath "$root\Config\$leaf" -ErrorAction SilentlyContinue
    if ($item -and !($item.Attributes -band 0x441440) -and $item.Length -le 8MB) {
        try { $null=[IO.File]::ReadAllBytes($item.FullName) } catch [IO.IOException] {}
    }
}
$focus=if ($Game -eq 'TM2' -and $Title -ne 'Stations') { "TM$Title" } else { '' }
$assets=@("$install\Packs")
if ($Game -eq 'Turbo') {
    Add-Type -AssemblyName Microsoft.VisualBasic
    $memory=New-Object Microsoft.VisualBasic.Devices.ComputerInfo
    $left=[Math]::Min(1800,[int]($Seconds*1000-$timer.ElapsedMilliseconds))
    if ($left -gt 0 -and $memory.AvailablePhysicalMemory -ge 3GB) {
        Write-Timing ([PitStopReads]::Turbo("$install\Packs",$left))
    }
}
if ($Game -eq 'TM2') {
    $assets+="$env:ProgramData\$name\PacksCache"
    if ($focus -and !(Test-Path -LiteralPath "$env:ProgramData\$name\PacksCache\$focus@nadeo.Title.Pack.gbx")) {
        $assets+="$root\Packs"
    }
}
foreach ($dir in $assets) {
    $left=[Math]::Min(3000,[int]($Seconds*1000-$timer.ElapsedMilliseconds))
    if ($left -le 0) { break }
    Write-Timing ([PitStopReads]::Packs($dir,$focus,$left))
}
foreach ($dir in "$root\Packs","$install\Packs") {
    $left=$Seconds*1000-$timer.ElapsedMilliseconds
    if ($left -le 0) { Write-Timing 'Read budget reached'; break }
    Write-Timing ([PitStopReads]::Run($dir,$Workers,$left,65536))
}
# Start all three header sources under one cap. Never wait for the entire
# replay folder before scheduling the first map or cached download.
$left=$Seconds*1000-$timer.ElapsedMilliseconds
if ($left -gt 0) {
    Write-Timing ([PitStopReads]::Library($root,"$env:ProgramData\$name\Cache",$Workers,$left))
}
if ($Game -eq 'TM2') {
    Add-Type -AssemblyName Microsoft.VisualBasic
    $memory=New-Object Microsoft.VisualBasic.Devices.ComputerInfo
    foreach ($online in $true,$false) {
        if (!$online -and !$DeepRead) {continue}
        $left=[Math]::Min(2500,[int]($Seconds*1000-$timer.ElapsedMilliseconds))
        if ($left -le 0 -or $memory.AvailablePhysicalMemory -lt 3GB) {break}
        $source=if ($online) {"$env:ProgramData\$name\Cache"} else {"$env:ProgramData\$name\PacksCache"}
        Write-Timing ([PitStopReads]::Assets($source,$focus,$left,$online))
    }
}
Write-Timing "Read phase complete in $($timer.ElapsedMilliseconds) ms"
