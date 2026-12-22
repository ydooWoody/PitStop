using System;
using System.IO;
using System.Linq;
using System.Diagnostics;
using System.Collections.Generic;
using System.Collections.Concurrent;
using System.Threading;
using System.Text;

public sealed class PitStopIndex : IDisposable {
    readonly string root, store;
    readonly FileSystemWatcher watcher;
    readonly ConcurrentQueue<string> events = new ConcurrentQueue<string>();
    struct Metadata {
        public long ticks, size;
        public Metadata(FileInfo f) { ticks=f.LastWriteTimeUtc.Ticks; size=f.Length; }
    }
    readonly Dictionary<string,Metadata> files = new Dictionary<string,Metadata>(StringComparer.OrdinalIgnoreCase);
    readonly string session = Guid.NewGuid().ToString("N");
    long generation;
    long published = -1;
    long revision;
    long snapshot = -1;
    long audited;
    bool incomplete;
    public void RequestAudit() { Interlocked.Exchange(ref rescan,1); }
    public bool FlushSnapshot() {
        if (snapshot==revision || published<0 || published!=Interlocked.Read(ref generation) || rescan!=0) return false;
        Publish("library.txt",files.OrderByDescending(x=>x.Value.ticks).Select(x=>x.Key.Substring(root.Length).Replace('\\','/')));
        Publish("snapshot.txt",new[]{Revision});
        snapshot=revision;
        return true;
    }
    long replayRevision, mapRevision;
    int pendingKinds=3;
    bool contentDirty = true;
    int lostEvents;
    int rescan = 1;
    int dirty;
    readonly object stateLock = new object();
    static readonly UTF8Encoding utf8 = new UTF8Encoding(false);
    public int Count { get { return files.Count; } }
    public string Revision { get { return session + "-" + revision; } }
    public string ReplayRevision { get { return session + "-r" + replayRevision; } }
    public string MapRevision { get { return session + "-m" + mapRevision; } }

    public PitStopIndex(string source, string output) {
        root = Path.GetFullPath(source).TrimEnd('\\') + "\\";
        store = output;
        Directory.CreateDirectory(store);
        watcher = new FileSystemWatcher(root);
        watcher.IncludeSubdirectories = true;
        watcher.InternalBufferSize = 65536;
        watcher.NotifyFilter = NotifyFilters.FileName | NotifyFilters.DirectoryName |
            NotifyFilters.LastWrite | NotifyFilters.Size;
        watcher.Created += (s,e) => Changed(e.FullPath);
        watcher.Deleted += (s,e) => Changed(e.FullPath);
        // LastWrite/Size notifications also arrive for parent directories.
        // Directory membership is covered by Created, Deleted and Renamed.
        watcher.Changed += (s,e) => {
            if (e.FullPath.EndsWith(".gbx",StringComparison.OrdinalIgnoreCase)) Changed(e.FullPath);
        };
        watcher.Renamed += (s,e) => { Changed(e.OldFullPath); Changed(e.FullPath); };
        watcher.Error += (s,e) => { Interlocked.Exchange(ref lostEvents,1); Interlocked.Exchange(ref rescan,1); Invalidate(); };
        watcher.EnableRaisingEvents = true;
    }
    void Changed(string path) {
        if (!path.StartsWith(root,StringComparison.OrdinalIgnoreCase)) return;
        var top=path.Substring(root.Length).Split('\\')[0];
        if (!top.Equals("Replays",StringComparison.OrdinalIgnoreCase) &&
            !top.Equals("Maps",StringComparison.OrdinalIgnoreCase)) return;
        if (!path.EndsWith(".gbx",StringComparison.OrdinalIgnoreCase) && File.Exists(path)) return;
        events.Enqueue(path);
        Invalidate();
    }
    void Invalidate() {
        lock (stateLock) {
            Interlocked.Increment(ref generation);
            if (dirty!=0) return;
            try {
                File.WriteAllText(Path.Combine(store,"dirty.flag"),session,utf8);
                dirty=1;
            } catch (IOException) { }
              catch (UnauthorizedAccessException) { }
        }
    }
    bool Supported(string path) {
        string k = path.Substring(root.Length).ToLowerInvariant();
        return (k.StartsWith("replays\\") && k.EndsWith(".replay.gbx")) ||
               (k.StartsWith("maps\\") && (k.EndsWith(".map.gbx") || k.EndsWith(".challenge.gbx")));
    }
    void Scan(DirectoryInfo dir) {
        if (!dir.Exists || (dir.Attributes & FileAttributes.ReparsePoint)!=0) { incomplete=true; return; }
        foreach(var f in dir.GetFiles("*.gbx")) if (Supported(f.FullName)) files[f.FullName]=new Metadata(f);
        foreach(var d in dir.GetDirectories()) Scan(d);
    }
    void Publish(string name, IEnumerable<string> lines) {
        var dest=Path.Combine(store,name);
        var temp=dest+"."+session+".tmp";
        File.WriteAllLines(temp,lines,utf8);
        if (File.Exists(dest)) File.Replace(temp,dest,null);
        else File.Move(temp,dest);
    }
    public bool Pump() {
        long target = Interlocked.Read(ref generation);
        if (target == published && rescan == 0) return false;
        string path;
        int budget=8192;
        while (budget-- > 0 && events.TryDequeue(out path)) {
            if (path.EndsWith(".gbx",StringComparison.OrdinalIgnoreCase)) {
                contentDirty=true;
                pendingKinds |= path.StartsWith(root+"Replays\\",StringComparison.OrdinalIgnoreCase) ? 1 : 2;
            }
            if (!Supported(path)) {
                // Directory rename or removal may stand for thousands of child files.
                if (Directory.Exists(path) || files.Keys.Any(k => k.StartsWith(path+"\\",StringComparison.OrdinalIgnoreCase)))
                    Interlocked.Exchange(ref rescan,1);
                continue;
            }
            var file=new FileInfo(path);
            files.Remove(path);
            if (file.Exists) files[path]=new Metadata(file);
        }
        if (!events.IsEmpty) return false;
        if (Interlocked.Exchange(ref rescan,0)!=0) {
            try {
                if (Interlocked.Exchange(ref lostEvents,0)!=0) { contentDirty=true; pendingKinds=3; }
                var prior=pendingKinds==3 ? null : new Dictionary<string,Metadata>(files,StringComparer.Ordinal);
                files.Clear();
                incomplete=false;
                Scan(new DirectoryInfo(root+"Replays"));
                Scan(new DirectoryInfo(root+"Maps"));
                audited=incomplete ? 0 : DateTimeOffset.UtcNow.ToUnixTimeSeconds();
                if (prior!=null && (prior.Count!=files.Count || files.Any(f=>!prior.ContainsKey(f.Key) ||
                    prior[f.Key].ticks!=f.Value.ticks || prior[f.Key].size!=f.Value.size)))
                    { contentDirty=true; pendingKinds=3; }
            } catch { contentDirty=true; pendingKinds=3; Interlocked.Exchange(ref rescan,1); throw; }
        }
        if (target != Interlocked.Read(ref generation)) return false;
        if (contentDirty) {
            revision++;
            if ((pendingKinds&1)!=0) replayRevision++;
            if ((pendingKinds&2)!=0) mapRevision++;
            pendingKinds=0;
            contentDirty=false;
        }
        published=target;
        return true;
    }
    public void Run(string processName) {
        var clock=Stopwatch.StartNew();
        long lastSeen=0, beat=-2000, nextAudit=240000;
        string request=Path.Combine(store,"request.txt");
        Process game=null;
        bool seen=false;
        while (true) {
            var now=clock.ElapsedMilliseconds;
            if (now-beat>=1000) {
                if (game!=null && game.HasExited) { game.Dispose(); game=null; }
                if (game==null) {
                    foreach(var p in Process.GetProcessesByName(processName)) {
                        if (game==null) game=p;
                        else p.Dispose();
                    }
                }
                if (game!=null) { lastSeen=now; seen=true; }
                if (now-lastSeen>(seen?8000:120000)) break;
                beat=now;
            }
            try {
                if (now>=nextAudit) { RequestAudit(); nextAudit=now+240000; }
                bool changed=Pump();
                // Invalidate immediately, but only sort and export when a reader needs it.
                if (snapshot<0 || (snapshot!=revision && File.Exists(request))) {
                    if (FlushSnapshot()) File.Delete(request);
                }
                if (changed || now==beat) {
                    lock (stateLock) {
                        if (published>=0 && published==Interlocked.Read(ref generation)) {
                            string marker=Path.Combine(store,"live.txt");
                            if (changed || !File.Exists(marker)) {
                                Publish("live.txt",new[]{Revision,ReplayRevision,MapRevision,audited.ToString()});
                                File.Delete(Path.Combine(store,"dirty.flag"));
                                dirty=0;
                            } else File.SetLastWriteTimeUtc(marker,DateTime.UtcNow);
                        }
                    }
                }
            } catch (IOException) { Interlocked.Exchange(ref rescan,1); }
              catch (UnauthorizedAccessException) { Interlocked.Exchange(ref rescan,1); }
            Thread.Sleep(150);
        }
        Pump();
        FlushSnapshot();
    }
    public void Dispose() { watcher.Dispose(); }
}
