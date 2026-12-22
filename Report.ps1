param([string]$Profile='Openplanet4',[string]$Sample,[string]$Log,[ValidateRange(0,3600000)][int]$MinimumMs=1000,[switch]$IncludeLoads,[switch]$IncludeFrames,[switch]$ProcessExited)
$ErrorActionPreference='Stop'
if(!$Sample){$Sample=(Get-ChildItem "$HOME\$Profile\PluginStorage\PitStop\sample-*.csv" | Sort-Object Name -Descending | Select-Object -First 1).FullName}
if(!$Log){$Log="$HOME\$Profile\Openplanet.log"}
$rows=@(Import-Csv -LiteralPath $Sample | Where-Object {$_.workingKiB})
if ($rows.Count -lt 2) {return}
$ms=@($rows | ForEach-Object {([TimeSpan]::Parse($_.time)).TotalMilliseconds})
for($k=1;$k -lt $ms.Count;$k++) {
    if ($ms[$k] -lt $ms[0]-43200000) {$ms[$k]+=86400000}
}
function Find-NearestSample([double]$t){
    $lo=0; $hi=$ms.Count-1
    while ($lo -lt $hi) {
        $mid=($lo+$hi) -shr 1
        if ($ms[$mid] -lt $t) {$lo=$mid+1} else {$hi=$mid}
    }
    if($lo -gt 0 -and ($ms[$lo]-$t) -gt ($t-$ms[$lo-1])){$lo--}
    return $lo
}
$shellEnd=$null
foreach($line in Get-Content -LiteralPath $Log){
    if ($line -match '^Session ending ') {$shellEnd=$null;continue}
    if($line -match '\[(\d\d:\d\d:\d\d\.\d+)\].*PitStop \| (.+)$'){
        $at=$Matches[1];$eventText=$Matches[2]
        $end=([TimeSpan]::Parse($at)).TotalMilliseconds
        if ($end -lt $ms[0]-43200000) {$end+=86400000}
        if ($eventText -eq 'script started') {$shellEnd=$null;continue}
        $peak=$peakEnd=$updates=$late=$null
        if ($IncludeFrames -and $eventText -match '^frames (Race|HiddenPage|ManiaLink) span=(\d+) count=(\d+) late=(\d+) peak=(\d+) ago=(\d+)$') {
            $kind='Frames';$phase=$Matches[1];$gap=[int]$Matches[2]
            $updates=[int]$Matches[3];$late=[int]$Matches[4];$peak=[int]$Matches[5];$peakEnd=$end-[int]$Matches[6]
        } elseif ($eventText -match '^callback gap (\d+) ms in (\w+)') {
            $kind='Gap';$gap=[int]$Matches[1];$phase=$Matches[2]
            if ($phase -eq 'Shell' -and $gap -ge 1000 -and $null -eq $shellEnd) {$shellEnd=$end}
        } elseif (!$IncludeLoads) {continue}
        elseif ($eventText -match '^\+\d+ ms \| (Stations|Title) \| previous Shell (\d+) ms' -and $null -ne $shellEnd) {
            $kind='Startup';$phase='Shell gap end to '+$Matches[1];$gap=$end-$shellEnd
            $shellEnd=$null
            if ($gap -gt [int]$Matches[2]+100) {continue}
        }
        elseif ($eventText -match '^startup catalog \d+ after (\d+) ms') {
            $kind='Transition';$phase='Shell catalog to title menu';$gap=[int]$Matches[1]
        }
        elseif ($eventText -match '^local request to playground (\d+) ms') {
            $kind='Request';$gap=[int]$Matches[1];$phase='Local map'
        } elseif ($eventText -match '^(map )?refresh to next update (\d+) ms, cached=(true|false)') {
            $kind='Refresh';$gap=[int]$Matches[2];$phase=if($Matches[1]){'Map'}else{'Replay'}
            $phase+=if ($Matches[3] -eq 'true') {' cached'} else {' full'}
        } elseif ($eventText -match '^load complete (\d+) ms, online=(true|false)') {
            $kind='LoadScreen';$gap=[int]$Matches[1];$phase=if($Matches[2] -eq 'true'){'Online map'}else{'Local map'}
        } elseif ($eventText -match '^long (Title initialization|Station switch to title menu|Channel before map|Multiplayer before map) +(\d+) ms') {
            $kind='Transition';$gap=[int]$Matches[2];$phase=$Matches[1]
        } else {continue}
        if ($gap -lt $MinimumMs) { continue }
        $i=Find-NearestSample ($end-$gap);$j=Find-NearestSample $end
        if($j -le $i -or [math]::Abs($ms[$i]-$end+$gap) -gt 100 -or [math]::Abs($ms[$j]-$end) -gt 100){continue}
        $a=$rows[$i];$b=$rows[$j]
        # Preserve possible quit-dialog waits in the detail file, separate
        # from game stalls. A normal timed capture can also end in a menu.
        if ($ProcessExited -and $kind -eq 'Gap' -and $ms[-1]-$end -le 1200) {
            $kind='NearExit'
        }
        $browser=$webview=$peakBrowser=$peakWebView=$window=$null
        if ($null -ne $a.browserMs -and $null -ne $b.browserMs) {
            $browser=[long]$b.browserMs-$a.browserMs
            $webview=[long]$b.webViewMs-$a.webViewMs
            if ($null -ne $peakEnd) {
                # CPU counters refresh at ~250 ms. Bracket short peaks with a
                # wider window, and never extrapolate beyond the capture.
                $l=Find-NearestSample ($peakEnd-$peak-250)
                $r=Find-NearestSample ($peakEnd+250)
                if ($l -lt $r -and $ms[$l] -le $peakEnd-$peak -and $ms[$r] -ge $peakEnd) {
                    $window=$ms[$r]-$ms[$l]
                    $peakBrowser=[long]$rows[$r].browserMs-$rows[$l].browserMs
                    $peakWebView=[long]$rows[$r].webViewMs-$rows[$l].webViewMs
                }
            }
        }
        $thread=$threadUser=$null
        if ($a.oldestCpuMs -and $b.oldestCpuMs -and $a.oldestUserMs -and $b.oldestUserMs) {
            $thread=[long]$b.oldestCpuMs-$a.oldestCpuMs
            $threadUser=[long]$b.oldestUserMs-$a.oldestUserMs
        }
        # A sample interval gives a mean read size, never individual file sizes.
        $smallReads=$smallMs=$largeMs=0
        $firstMiB=$remaining=$null
        $scanReads=$scanMs=0
        for ($n=$i+1;$n -le $j;$n++) {
            if ($kind -eq 'Startup' -and $null -eq $firstMiB -and $ms[$n] -le $end -and ([long]$rows[$n].bytes-$a.bytes) -ge 1MB) {
                $firstMiB=$ms[$n]-($end-$gap)
                $remaining=$end-$ms[$n]
            }
            $reads=[long]$rows[$n].reads-$rows[$n-1].reads
            if ($reads -lt 100) {continue}
            $mean=([long]$rows[$n].bytes-$rows[$n-1].bytes)/$reads
            $dt=$ms[$n]-$ms[$n-1]
            if ([math]::Abs($mean/4096-1) -le 0.01) {
                $smallReads+=$reads;$smallMs+=$dt
                $other=[long]$rows[$n].otherOps-$rows[$n-1].otherOps
                if ([math]::Abs($other/$reads-5) -le 0.1) {$scanReads+=$reads;$scanMs+=$dt}
            }
            if ([math]::Abs($mean/16384-1) -le 0.05) {$largeMs+=$dt}
        }
        [pscustomobject]@{
            End=$at;Phase=$phase;GapMs=$gap;SpanMs=$ms[$j]-$ms[$i]
            CPUms=[long]$b.cpuMs-$a.cpuMs;UserMs=[long]$b.userMs-$a.userMs
            Reads=[long]$b.reads-$a.reads;MiB=[Math]::Round(([long]$b.bytes-$a.bytes)/1MB,2)
            Other=[long]$b.otherOps-$a.otherOps;OldestCpuMs=$thread;OldestUserMs=$threadUser
            WorkingSetDeltaMiB=[Math]::Round(([long]$b.workingKiB-$a.workingKiB)/1024,1)
            Kind=$kind;Mean4KiBReads=$smallReads;Mean4KiBMs=$smallMs;Mean16KiBMs=$largeMs
            FiveOps4KiBReads=$scanReads;FiveOps4KiBMs=$scanMs
            ToFirstMiBMs=$firstMiB;FirstMiBToStationsMs=$(if($phase -eq 'Shell gap end to Stations'){$remaining})
            FirstMiBToTitleMs=$(if($phase -eq 'Shell gap end to Title'){$remaining})
            BrowserCpuMs=$browser;WebViewCpuMs=$webview;Updates=$updates;Over16ms=$late;PeakMs=$peak
            PeakWindowMs=$window;PeakBrowserCpuMs=$peakBrowser;PeakWebViewCpuMs=$peakWebView
        }
    }
}
