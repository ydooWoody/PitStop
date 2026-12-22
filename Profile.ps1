param([ValidateSet('TM2','Turbo')][string]$Game='TM2',[ValidateRange(10,900)][int]$Seconds=300)
$ErrorActionPreference='Stop'
$name=if($Game -eq 'TM2'){'ManiaPlanet'}else{'TrackmaniaTurbo'}
$op=if($Game -eq 'TM2'){'Openplanet4'}else{'OpenplanetTurbo'}
$store="$HOME\$op\PluginStorage\PitStop"
[IO.Directory]::CreateDirectory($store) | Out-Null
$sampler=@"
namespace PitStopMetrics {
using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Diagnostics;
using System.Threading;
public static class PitStopSample {
    [StructLayout(LayoutKind.Sequential)]
    struct Counters { public ulong reads,writes,other,bytes,outBytes,otherBytes; }
    [DllImport("kernel32.dll")]
    static extern bool GetProcessIoCounters(IntPtr handle,out Counters counters);
    // Pick once. Never substitute a different thread in the middle of a trace.
    static ProcessThread Oldest(Process p) {
        ProcessThread first=null;
        DateTime stamp=DateTime.MaxValue;
        foreach(ProcessThread t in p.Threads) {
            try {
                DateTime start=t.StartTime;
                if(start<stamp) { first=t; stamp=start; }
            } catch (System.ComponentModel.Win32Exception) {}
              catch (InvalidOperationException) {}
        }
        return first;
    }
    public static void Run(Process p,string dest,int seconds) {
        using (var browsers=new PitStopBrowserCpu())
        using (var f=new StreamWriter(dest,false)) {
            f.WriteLine("time,cpuMs,userMs,reads,bytes,otherOps,workingKiB,oldestCpuMs,oldestUserMs,browserMs,webViewMs");
            ProcessThread first=Oldest(p);
            var clock=Stopwatch.StartNew();
            int n=0;
            while(clock.ElapsedMilliseconds<seconds*1000 && !p.HasExited) {
                Counters c;
                browsers.Poll(clock.ElapsedMilliseconds);
                p.Refresh();
                if(!GetProcessIoCounters(p.Handle,out c)) break;
                string thread=",";
                if(first!=null) {
                    try { thread=(first.TotalProcessorTime.Ticks/10000)+","+(first.UserProcessorTime.Ticks/10000); }
                    catch (System.ComponentModel.Win32Exception) { first=null; }
                    catch (InvalidOperationException) { first=null; }
                }
                f.WriteLine("{0:HH:mm:ss.fff},{1},{2},{3},{4},{5},{6},{7},{8},{9}",DateTime.Now,p.TotalProcessorTime.Ticks/10000,p.UserProcessorTime.Ticks/10000,c.reads,c.bytes,c.other,p.WorkingSet64/1024,thread,browsers.BrowserMs,browsers.WebViewMs);
                if (++n%10==0) f.Flush();
                Thread.Sleep(50);
            }
        }
    }
}
}
"@
Add-Type -TypeDefinition ([IO.File]::ReadAllText("$PSScriptRoot\BrowserCpu.cs") + "`n" + $sampler)
$start=Get-Date
do {
    $p=Get-Process -Name $name -ErrorAction SilentlyContinue | Sort-Object WorkingSet64 -Descending | Select-Object -First 1
    if ($p -and $Game -eq 'Turbo') {
        # Ubisoft starts a short-lived stub with the same executable name.
        if ($p.WaitForExit(750)) { $p.Dispose(); $p=$null }
    }
    if (!$p) {Start-Sleep -Milliseconds 250}
} while (!$p -and ((Get-Date)-$start).TotalSeconds -lt 90)
if(!$p){return}
$file="$store\sample-$(Get-Date -Format yyyyMMdd-HHmmss).csv"
Write-Host $file
try {
    [PitStopMetrics.PitStopSample]::Run($p,$file,$Seconds)
    $ended=$p.HasExited
} finally {$p.Dispose()}
if ($Game -in 'TM2','Turbo') {
    $report=@(& "$PSScriptRoot\Report.ps1" -Profile $op -Sample $file -IncludeLoads -IncludeFrames -MinimumMs 0 -ProcessExited:$ended)
    $frames=@($report | Where-Object Kind -eq 'Frames')
    if ($frames.Count) {
        $frames | Export-Csv -NoTypeInformation -LiteralPath ($file.Replace('sample-','frames-')) -Encoding UTF8
    }
    $loads=@($report | Where-Object Kind -ne 'Frames')
    if ($loads.Count) {
        $loads | Export-Csv -NoTypeInformation -LiteralPath ($file.Replace('sample-','loads-')) -Encoding UTF8
    }
    $summary=@($loads | Where-Object { $_.Kind -eq 'Gap' -and $_.GapMs -ge 1000 })
    if ($summary.Count) {
        $summary | Export-Csv -NoTypeInformation -LiteralPath ($file.Replace('sample-','stalls-')) -Encoding UTF8
    }
}
