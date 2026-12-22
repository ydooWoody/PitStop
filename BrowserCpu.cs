using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.ComponentModel;

// Accumulate only positive CPU deltas for known browser processes. Reading a
// newly opened process's lifetime CPU as a spike would skew the whole trace.
public sealed class PitStopBrowserCpu : IDisposable {
    static readonly HashSet<string> names = new HashSet<string>(StringComparer.OrdinalIgnoreCase) {
        "chrome","firefox","msedge","brave","opera","vivaldi","waterfox","librewolf","floorp","zen"
    };
    readonly Dictionary<int,Process> active = new Dictionary<int,Process>();
    readonly Dictionary<int,long> previous = new Dictionary<int,long>();
    readonly HashSet<int> embedded = new HashSet<int>();
    long nextScan, nextSample, ticks, webTicks;
    public long BrowserMs { get { return ticks/10000; } }
    public long WebViewMs { get { return webTicks/10000; } }
    public void Poll(long now) {
        if (now < nextSample) return;
        nextSample = now+240;
        if (now >= nextScan) {
            nextScan = now+3000;
            foreach (Process p in Process.GetProcesses()) {
                bool keep=false;
                try {
                    if (active.ContainsKey(p.Id)) continue;
                    string name=p.ProcessName;
                    bool web=name.Equals("msedgewebview2",StringComparison.OrdinalIgnoreCase);
                    if (!web && !names.Contains(name)) continue;
                    previous[p.Id]=p.TotalProcessorTime.Ticks;
                    if(web) embedded.Add(p.Id);
                    active.Add(p.Id,p);
                    keep=true;
                } catch (InvalidOperationException) {} catch (Win32Exception) {}
                finally { if(!keep) p.Dispose(); }
            }
        }
        List<int> dead=null;
        foreach (var pair in active) {
            int id=pair.Key;
            try {
                if(!pair.Value.HasExited) {
                    long current=pair.Value.TotalProcessorTime.Ticks;
                    long delta=Math.Max(0,current-previous[id]);
                    if (embedded.Contains(id)) webTicks+=delta; else ticks+=delta;
                    previous[id]=current;
                    continue;
                }
            } catch (InvalidOperationException) {} catch (Win32Exception) {}
            if (dead==null) dead=new List<int>();
            dead.Add(id);
        }
        if(dead!=null) foreach(int id in dead) {
            active[id].Dispose(); active.Remove(id); previous.Remove(id); embedded.Remove(id);
        }
    }
    public void Dispose() {
        foreach(Process p in active.Values) p.Dispose();
        active.Clear(); previous.Clear(); embedded.Clear();
    }
}
