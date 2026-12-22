$ErrorActionPreference='Stop'
$root = Join-Path $env:TEMP ("PitStop-test-" + [guid]::NewGuid())
function Assert-Test($ok,$label) { if (!$ok) { throw "Failed: $label" } }
try {
    foreach ($dir in "$root\Maniaplanet\Replays\Autosaves","$root\Maniaplanet\Maps","$root\Openplanet4","$root\OpenplanetTurbo","$root\TrackmaniaTurbo") {
        [IO.Directory]::CreateDirectory($dir) | Out-Null
    }
    . "$PSScriptRoot\GameInstall.ps1"
    $steam="$root\Steam"
    $library="$root\Other Library"
    $apps="$library\steamapps"
    $pref="$root\installation.txt"
    [void][IO.Directory]::CreateDirectory("$steam\steamapps")
    [IO.File]::WriteAllText("$steam\steamapps\libraryfolders.vdf",('"path" "'+$library.Replace('\','\\')+'"'))
    foreach ($entry in 'Stadium','Lagoon') {
        $fakeId=if ($entry -eq 'Stadium') {'111'} else {'222'}
        $dir=[IO.Directory]::CreateDirectory("$apps\common\Custom $entry").FullName
        [IO.File]::WriteAllText("$dir\ManiaPlanet.exe",'')
        [IO.File]::WriteAllText("$apps\appmanifest_$fakeId.acf",('"appid" "'+$fakeId+'"'+[Environment]::NewLine+'"installdir" "Custom '+$entry+'"'))
    }
    [IO.File]::WriteAllText("$apps\common\Custom Stadium\Openplanet.dll",'')
    $games=@(Find-PitStopSteam @($steam) TM2)
    Assert-Test ($games.Count -eq 2) 'custom Steam library'
    $choice=Select-PitStopInstall $games TM2 $pref -Preview
    $plan=New-PitStopLaunchPlan $choice TM2 Lagoon
    Assert-Test ($plan.Launch -eq 'steam://rungameid/111' -and $plan.Pack -eq 'TMLagoon@nadeo') 'Stadium entry to Lagoon'
    [IO.File]::WriteAllText($pref,"$apps\common\Custom Lagoon")
    $choice=Select-PitStopInstall $games TM2 $pref -Preview
    $plan=New-PitStopLaunchPlan $choice TM2 Stadium
    Assert-Test ($plan.Launch -eq 'steam://rungameid/222' -and $plan.Pack -eq 'TMStadium@nadeo') 'saved Lagoon entry to Stadium'
    Assert-Test (!(New-PitStopLaunchPlan $choice TM2 Stations).Pack) 'normal launch has no title request'
    Assert-Test ((Select-PitStopInstall @() TM2 $pref -Preview).Launch -eq $plan.Launch) 'remember manually selected Steam folder'
    [IO.File]::WriteAllText($pref,"$root\Moved")
    Assert-Test ((Select-PitStopInstall $games TM2 $pref -Preview).Openplanet) 'ignore stale choice'
    [IO.File]::WriteAllText("$root\Maniaplanet\ManiaPlanet.exe",'')
    [IO.File]::WriteAllText($pref,"$root\Maniaplanet")
    Assert-Test ((Select-PitStopInstall $games TM2 $pref -Preview).Launch -eq "$root\Maniaplanet\ManiaPlanet.exe") 'standalone path'
    Assert-Test (@(Find-PitStopSteam @($steam) Turbo).Count -eq 0) 'separate games'
    $sample="$root\Maniaplanet\Replays\Autosaves\[A]..v2.Replay.Gbx"
    [IO.File]::WriteAllBytes($sample,[byte[]]::new(8192))
    $before=(Get-FileHash -LiteralPath $sample).Hash
    [IO.File]::WriteAllText("$root\Maniaplanet\Maps\B.Map.Gbx",'two')
    [IO.File]::WriteAllText("$root\Maniaplanet\Maps\skip.Ghost.Gbx",'three')
    1..2 | ForEach-Object { & "$PSScriptRoot\Refresh.ps1" -Documents $root -ProfileRoot $root }
    $index = [IO.File]::ReadAllLines("$root\Openplanet4\PluginStorage\PitStop\library.txt")
    Assert-Test ($index.Count -eq 2 -and $index -contains 'Maps/B.Map.Gbx' -and $index -contains 'Replays/Autosaves/[A]..v2.Replay.Gbx') 'index'
    Assert-Test ((Get-Item "$root\OpenplanetTurbo\PluginStorage\PitStop\library.txt").Length -eq 0) 'empty library'
    Add-Type -Path "$PSScriptRoot\ReadAhead.cs"
    $result=[PitStopReads]::Run("$root\Maniaplanet",4,2000,4096)
    Assert-Test ($result -match '3 files.*0 unavailable') 'warm pass'
    Assert-Test ((Get-FileHash -LiteralPath $sample).Hash -eq $before) 'unmodified replay'
    $packs="$root\Packs"
    [IO.Directory]::CreateDirectory($packs) | Out-Null
    foreach ($name in 'TMLagoon_HD.zip','TMValley_HD.zip','TMValley.pak','TMLagoon@nadeo.Title.Pack.gbx','other.Title.Pack.gbx','GpuCache_test.zip') {
        [IO.File]::WriteAllBytes("$packs\$name",[byte[]]::new(2097152))
    }
    $assets=[PitStopReads]::Packs($packs,'TMLagoon',3000)
    $tp=[IO.Directory]::CreateDirectory("$root\TurboPacks").FullName
    foreach ($name in 'TMTurbo.Title.Pack.Gbx','TMTurbo_Update.Title.Pack.Gbx','TrackManiaCE.pak','ManiaPlanet.pak','Ignore.Title.Pack.Gbx') {
        [IO.File]::WriteAllText("$tp\$name",'test')
    }
    Assert-Test ([PitStopReads]::Turbo($tp,1000) -match '4 files, 16 bytes') 'Turbo startup archive allowlist'
    Assert-Test ([PitStopReads]::Turbo($tp,0) -match '0 files, 0 bytes') 'Turbo deadline'
    Assert-Test ($assets -match '3 files, 5242880 bytes') 'selected title, zip footer and shader cache'
    Assert-Test ([PitStopReads]::Assets($packs,'TMValley',3000,$false) -match '1 files, 2097152 bytes') 'only selected environment'
    Assert-Test ([PitStopReads]::Assets("$root\Maniaplanet\Maps",'',3000,$true) -match '1 files, 3 bytes') 'online map cache'
    $cache=[IO.Directory]::CreateDirectory("$root\Cache").FullName
    foreach ($file in 'new.zip','new.webm','old.zip','skip.Replay.Gbx','skip.zip.loc','new.ogg','new.wav') {
        [IO.File]::WriteAllText("$cache\$file",'abcd')
    }
    [IO.File]::SetLastWriteTimeUtc("$cache\old.zip",[DateTime]::UtcNow.AddDays(-10))
    Assert-Test ([PitStopReads]::Assets($cache,'',3000,$true) -match '4 files, 16 bytes') 'prioritize recent media and exclude replay data'
    $mixed=[PitStopReads]::Library("$root\Maniaplanet",$cache,4,3000)
    Assert-Test ($mixed -match '4 files,.*0 unavailable') 'mixed queue covers all sources'
    Assert-Test ([PitStopReads]::Library("$root\Maniaplanet","$root\missing",1,3000) -match '3 files,') 'absent cache leaves other sources intact'
    Assert-Test ([PitStopReads]::Library("$root\Maniaplanet",$cache,4,0) -match '0 files,') 'shared deadline'
    Assert-Test ((Get-FileHash -LiteralPath $sample).Hash -eq $before) 'mixed queue is read only'
    [IO.File]::WriteAllLines("$root\sample.csv",@('time,cpuMs,userMs,reads,bytes,otherOps,workingKiB','23:59:59.800,20,10,20,0,100,200','00:00:00.300,380,190,121,1048576,450,220'))
    [IO.File]::WriteAllText("$root\log.txt",'[00:00:00.300] [PitStop] PitStop | callback gap 500 ms in Title')
    $short=@(& "$PSScriptRoot\Report.ps1" -Sample "$root\sample.csv" -Log "$root\log.txt")
    Assert-Test ($short.Count -eq 0) 'exclude subsecond stalls by default'
    $report=& "$PSScriptRoot\Report.ps1" -Sample "$root\sample.csv" -Log "$root\log.txt" -MinimumMs 300
    Assert-Test ($report.Reads -eq 101 -and $report.SpanMs -eq 500 -and $report.MiB -eq 1) 'midnight sampling report'
    Assert-Test ($null -eq $report.OldestCpuMs) 'legacy profiles have no thread measurement'
    Assert-Test ($null -eq $report.BrowserCpuMs) 'legacy profiles have no browser measurement'
    $exitReport=& "$PSScriptRoot\Report.ps1" -Sample "$root\sample.csv" -Log "$root\log.txt" -MinimumMs 300 -ProcessExited
    Assert-Test ($report.Kind -eq 'Gap' -and $exitReport.Kind -eq 'NearExit') 'separate closing gaps only on confirmed exit'
    Add-Type -Path "$PSScriptRoot\BrowserCpu.cs"
    $counter=[PitStopBrowserCpu]::new()
    try {
        $counter.Poll(0)
        $first=$counter.BrowserMs
        $counter.Poll(300)
        Assert-Test ($counter.BrowserMs -ge $first -and $counter.WebViewMs -ge 0) 'monotonic browser totals'
    } finally { $counter.Dispose() }
    [IO.File]::WriteAllLines("$root\browsers.csv",@('time,cpuMs,userMs,reads,bytes,otherOps,workingKiB,browserMs,webViewMs',
        '23:59:59.000,100,80,0,0,0,100,100,30','23:59:59.650,200,140,0,0,0,110,110,35',
        '00:00:00.250,400,340,0,0,0,120,510,55','00:00:01.000,600,520,0,0,0,130,540,60'))
    [IO.File]::WriteAllText("$root\log.txt",'[00:00:01.000] [PitStop] PitStop | frames HiddenPage span=2000 count=400 late=2 peak=100 ago=1000')
    $browserReport=& "$PSScriptRoot\Report.ps1" -Sample "$root\browsers.csv" -Log "$root\log.txt" -IncludeFrames
    Assert-Test ($browserReport.Kind -eq 'Frames' -and $browserReport.Phase -eq 'HiddenPage' -and $browserReport.PeakMs -eq 100 -and $browserReport.Over16ms -eq 2) 'hidden page and peak timing'
    Assert-Test ($browserReport.BrowserCpuMs -eq 440 -and $browserReport.WebViewCpuMs -eq 30 -and $browserReport.PeakWindowMs -eq 600 -and $browserReport.PeakBrowserCpuMs -eq 400 -and $browserReport.PeakWebViewCpuMs -eq 20) 'browser CPU around midnight peak'
    Assert-Test (@(& "$PSScriptRoot\Report.ps1" -Sample "$root\browsers.csv" -Log "$root\log.txt" -IncludeLoads).Count -eq 0) 'frame windows never counted as loads'
    [IO.File]::WriteAllText("$root\log.txt",'[00:00:00.300] [PitStop] PitStop | callback gap 500 ms in Title')
    [IO.File]::WriteAllLines("$root\thread.csv",@('time,cpuMs,userMs,reads,bytes,otherOps,workingKiB,oldestCpuMs,oldestUserMs','23:59:59.800,20,10,20,0,100,1024,0,0','00:00:00.300,380,190,121,1048576,450,3072,270,130'))
    $threadReport=& "$PSScriptRoot\Report.ps1" -Sample "$root\thread.csv" -Log "$root\log.txt" -MinimumMs 300
    Assert-Test ($threadReport.OldestCpuMs -eq 270 -and $threadReport.OldestUserMs -eq 130 -and $threadReport.WorkingSetDeltaMiB -eq 2) 'thread and working set changes'
    [IO.File]::WriteAllLines("$root\log.txt",@(
        '[00:00:00.300] [PitStop] PitStop | local request to playground 500 ms',
        '[00:00:00.300] [PitStop] PitStop | load complete 500 ms, online=true',
        '[00:00:00.300] [PitStop] PitStop | long Title initialization  500 ms  |  longest update gap 300 ms',
        '[00:00:00.300] [PitStop] PitStop | refresh to next update 500 ms, cached=false',
        '[00:00:00.300] [PitStop] PitStop | map refresh to next update 500 ms, cached=true records=8',
        '[00:00:00.300] [PitStop] PitStop | long Online map  500 ms  |  longest update gap 300 ms'))
    $loads=@(& "$PSScriptRoot\Report.ps1" -Sample "$root\thread.csv" -Log "$root\log.txt" -IncludeLoads -MinimumMs 0)
    Assert-Test ($loads.Count -eq 5 -and $loads[0].Kind -eq 'Request' -and $loads[1].Phase -eq 'Online map' -and $loads[2].Kind -eq 'Transition') 'overlapping events without duplicate map rows'
    Assert-Test ($loads[3].Phase -eq 'Replay full' -and $loads[4].Phase -eq 'Map cached') 'editor refresh labels'
    [IO.File]::WriteAllLines("$root\startup.csv",@('time,cpuMs,userMs,reads,bytes,otherOps,workingKiB',
        '23:59:58.800,0,0,0,0,0,100','23:59:59.800,200,100,0,0,0,100',
        '00:00:00.100,350,140,256,1048576,1280,100','00:00:01.300,700,200,384,3145728,1380,100'))
    [IO.File]::WriteAllLines("$root\log.txt",@(
        '[23:59:59.800] [PitStop] PitStop | callback gap 1000 ms in Shell',
        '[00:00:01.300] [PitStop] PitStop | +3000 ms | Stations | previous Shell 3000 ms'))
    $startup=@(& "$PSScriptRoot\Report.ps1" -Sample "$root\startup.csv" -Log "$root\log.txt" -IncludeLoads)
    Assert-Test ($startup.Count -eq 2 -and $startup[1].ToFirstMiBMs -eq 300 -and $startup[1].FirstMiBToStationsMs -eq 1200) 'startup split across midnight'
    Assert-Test ($startup[1].FiveOps4KiBReads -eq 256 -and $startup[1].Mean16KiBMs -eq 1200) 'sampled read patterns'
    [IO.File]::WriteAllLines("$root\log.txt",@(
        '[23:59:59.800] [PitStop] PitStop | callback gap 1000 ms in Shell',
        '[00:00:01.300] [PitStop] PitStop | +3000 ms | Title | previous Shell 3000 ms',
        '[00:00:01.300] [PitStop] PitStop | startup catalog 15070 after 1200 ms'))
    $direct=@(& "$PSScriptRoot\Report.ps1" -Sample "$root\startup.csv" -Log "$root\log.txt" -IncludeLoads)
    Assert-Test ($direct.Count -eq 3 -and $null -eq $direct[1].FirstMiBToStationsMs -and $direct[1].FirstMiBToTitleMs -eq 1200 -and $direct[2].Phase -eq 'Shell catalog to title menu') 'direct title and catalog timing'
    Add-Type -Path "$PSScriptRoot\LiveIndex.cs"
    $live=[PitStopIndex]::new("$root\Maniaplanet","$root\live")
    function Wait-ForIndex([string]$expected,[int]$count) {
        $timer=[Diagnostics.Stopwatch]::StartNew()
        do {
            $null=$live.Pump()
            $null=$live.FlushSnapshot()
            $lines=[IO.File]::ReadAllLines("$root\live\library.txt")
            if ($lines.Length -eq $count -and $lines -contains $expected) { return }
            Start-Sleep -Milliseconds 25
        } while ($timer.ElapsedMilliseconds -lt 3000)
        throw "No update for $expected"
    }
    try {
        Wait-ForIndex 'Maps/B.Map.Gbx' 2
        Assert-Test (!$live.Pump()) 'unchanged index'
        $version=$live.Revision
        $live.RequestAudit()
        Assert-Test ($live.Pump() -and $live.Revision -eq $version -and !$live.FlushSnapshot()) 'audit keeps unchanged snapshot'
        $replayVersion=$live.ReplayRevision
        $mapVersion=$live.MapRevision
        $settings="$root\Maniaplanet\Maps\MatchSettings"
        [IO.Directory]::CreateDirectory($settings) | Out-Null
        [IO.File]::WriteAllText("$settings\Temp.txt",'Lagoon')
        [IO.File]::Delete("$settings\Temp.txt")
        Start-Sleep -Milliseconds 300
        $null=$live.Pump()
        Assert-Test ($version -eq $live.Revision) 'ignore temporary match settings'
        $new="$root\Maniaplanet\Replays\Autosaves\new.Replay.Gbx"
        [IO.File]::WriteAllText($new,'fixture')
        Start-Sleep -Milliseconds 200
        $null=$live.Pump()
        Assert-Test ($live.Revision -ne $version -and [IO.File]::ReadAllLines("$root\live\snapshot.txt")[0] -eq $version) 'save defers large export'
        Wait-ForIndex 'Replays/Autosaves/new.Replay.Gbx' 3
        Assert-Test ($version -ne $live.Revision) 'new replay invalidates cache'
        Assert-Test ($mapVersion -eq $live.MapRevision -and $replayVersion -ne $live.ReplayRevision) 'replay does not invalidate maps'
        [IO.File]::Move($new,"$new.Replay.Gbx")
        Wait-ForIndex 'Replays/Autosaves/new.Replay.Gbx.Replay.Gbx' 3
        [IO.File]::Delete("$new.Replay.Gbx")
        Wait-ForIndex 'Maps/B.Map.Gbx' 2
        [IO.Directory]::Move("$root\Maniaplanet\Replays\Autosaves","$root\Maniaplanet\Replays\Renamed")
        Wait-ForIndex 'Replays/Renamed/[A]..v2.Replay.Gbx' 2
        Start-Sleep -Milliseconds 200
        $null=$live.Pump()
        $replayVersion=$live.ReplayRevision
        $mapVersion=$live.MapRevision
        [IO.File]::WriteAllText("$root\Maniaplanet\Maps\Downloaded.Map.Gbx",'new map')
        Wait-ForIndex 'Maps/Downloaded.Map.Gbx' 3
        Assert-Test ($mapVersion -ne $live.MapRevision -and $replayVersion -eq $live.ReplayRevision) 'new map does not invalidate replays'
    } finally { $live.Dispose() }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip=[IO.Compression.ZipFile]::OpenRead("$PSScriptRoot\PitStop.op")
    try {
        Assert-Test ($zip.Entries.Count -eq @(Get-ChildItem "$PSScriptRoot\plugin" -File).Count) 'no extra plugin entries'
        foreach ($title in 'Canyon','Lagoon','Stadium','Valley') {
            $cmd=[IO.File]::ReadAllText("$PSScriptRoot\Start $title.cmd")
            Assert-Test ($cmd.Contains("-Game TM2 -Title $title ")) "launcher for $title"
        }
        Assert-Test ($null -eq $zip.GetEntry('Bench.as') -and $null -eq $zip.GetEntry('BootProbe.as')) 'no automated race fixture in release'
        $textures=[IO.File]::ReadAllText("$PSScriptRoot\plugin\Textures.as")
        $list=[regex]::Match($textures,'(?s)lagoonTextures=\{(.*?)\};').Groups[1].Value
        $names=@([regex]::Matches($list,'"([^"]+)"') | ForEach-Object { $_.Groups[1].Value })
        Assert-Test ($names.Count -eq 120 -and ($names | Sort-Object -Unique).Count -eq 120) 'Lagoon texture names'
        Assert-Test (@($names | Where-Object {$_ -notmatch '^[a-zA-Z0-9_. -]+\.dds$'}).Count -eq 0) 'texture filenames only'
        foreach ($file in Get-ChildItem -LiteralPath "$PSScriptRoot\plugin" -File) {
            $reader=[IO.StreamReader]::new($zip.GetEntry($file.Name).Open())
            try { Assert-Test ($reader.ReadToEnd() -ceq [IO.File]::ReadAllText($file.FullName)) $file.Name }
            finally { $reader.Dispose() }
        }
    } finally { $zip.Dispose() }
    Write-Host 'PASS'
} finally {
    $resolved = (Resolve-Path -LiteralPath $root).ProviderPath
    if ($resolved -eq $root -and (Split-Path $resolved -Leaf) -match '^PitStop-test-[a-f0-9-]{36}$') {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
