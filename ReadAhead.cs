using System;
using System.IO;
using System.Diagnostics;
using System.Threading;
using System.Threading.Tasks;
using System.Collections.Generic;
using System.Linq;

public static class PitStopReads {
    // Turbo mounts both title archives from the install folder. Warm the patch
    // first, then the base title and shared resources under a single deadline.
    public static string Turbo(string root,int timeout) {
        var dir=new DirectoryInfo(root);
        if (!dir.Exists || (dir.Attributes & Skip)!=0) return "No local Turbo packs";
        var sw=Stopwatch.StartNew();
        var buffer=new byte[262144];
        long bytes=0;
        int count=0, failed=0;
        string[] names={"TMTurbo_Update.Title.Pack.Gbx","TMTurbo.Title.Pack.Gbx","TrackManiaCE.pak","ManiaPlanet.pak"};
        int[] limits={40,96,40,16};
        for(int i=0;i<names.Length && sw.ElapsedMilliseconds<timeout;i++) {
            var file=new FileInfo(Path.Combine(root,names[i]));
            try {
                if(!file.Exists || (file.Attributes & Skip)!=0) continue;
                using(var stream=new FileStream(file.FullName,FileMode.Open,FileAccess.Read,
                    FileShare.ReadWrite|FileShare.Delete,4096,FileOptions.None)) {
                    long left=Math.Min(stream.Length,limits[i]*1048576L);
                    while(left>0 && sw.ElapsedMilliseconds<timeout) {
                        int n=stream.Read(buffer,0,(int)Math.Min(left,buffer.Length));
                        if(n<=0) break;
                        bytes+=n; left-=n;
                    }
                    count++;
                }
            } catch(IOException) {failed++;}
              catch(UnauthorizedAccessException) {failed++;}
        }
        return String.Format("Turbo startup: {0} files, {1} bytes, {2} ms, {3} unavailable",count,bytes,sw.ElapsedMilliseconds,failed);
    }
    // The launcher checks available memory before each bounded pass.
    // No mappings or file handles are retained after the pass.
    public static string Assets(string root,string title,int timeout,bool online) {
        var sw=Stopwatch.StartNew();
        var dir=new DirectoryInfo(root);
        if(!dir.Exists || (dir.Attributes & Skip)!=0) return "No local assets";
        int count=0,failed=0;
        long total=0,limit=(online?96L:448L)*1048576;
        var buffer=new byte[524288];
        var files=dir.GetFiles().Where(f=>(f.Attributes & Skip)==0);
        if (online) {
            var recent=DateTime.UtcNow.AddDays(-7);
            var media=new HashSet<string>(new[]{".zip",".webm",".ogg",".wav"},StringComparer.OrdinalIgnoreCase);
            files=files.Where(f=>f.Name.EndsWith(".map.gbx",StringComparison.OrdinalIgnoreCase)
                || f.Name.EndsWith(".challenge.gbx",StringComparison.OrdinalIgnoreCase)
                || f.Name.EndsWith(".skin.pack.gbx",StringComparison.OrdinalIgnoreCase)
                || (f.LastWriteTimeUtc>=recent && media.Contains(f.Extension))
                || f.Extension.Equals(".dds",StringComparison.OrdinalIgnoreCase)
                || f.Extension.Equals(".jpg",StringComparison.OrdinalIgnoreCase)
                || f.Extension.Equals(".png",StringComparison.OrdinalIgnoreCase))
                .OrderByDescending(f=>f.LastWriteTimeUtc>=recent)
                .ThenByDescending(f=>f.Name.EndsWith(".map.gbx",StringComparison.OrdinalIgnoreCase))
                .ThenByDescending(f=>f.LastWriteTimeUtc);
        } else {
            var order=new List<string>{title+".pak","TrackMania.pak","ManiaPlanet.pak","Titles.pak"};
            files=files.Where(f=>order.Contains(f.Name,StringComparer.OrdinalIgnoreCase))
                .OrderBy(f=>order.FindIndex(x=>x.Equals(f.Name,StringComparison.OrdinalIgnoreCase)));
        }
        foreach(var file in files) {
            if(total>=limit || sw.ElapsedMilliseconds>=timeout) break;
            try {
                using(var f=new FileStream(file.FullName,FileMode.Open,FileAccess.Read,
                    FileShare.ReadWrite|FileShare.Delete,4096,FileOptions.None)) {
                    long length=Math.Min(limit-total,Math.Min(f.Length,online?8L*1048576:limit));
                    if(online && file.Extension.Equals(".zip",StringComparison.OrdinalIgnoreCase))
                        f.Seek(-length,SeekOrigin.End);
                    while(length>0 && sw.ElapsedMilliseconds<timeout) {
                        int n=f.Read(buffer,0,(int)Math.Min(length,buffer.Length));
                        if(n<=0) break;
                        length-=n;
                        total+=n;
                    }
                    count++;
                }
            } catch(IOException) {failed++;}
              catch(UnauthorizedAccessException) {failed++;}
        }
        return String.Format("{0}: {1} files, {2} bytes, {3} ms, {4} unavailable",
            online?"Online cache":"Environment",count,total,sw.ElapsedMilliseconds,failed);
    }
    // Avoid OneDrive recall, symlinks, junctions and device files.
    const FileAttributes Skip = FileAttributes.ReparsePoint | FileAttributes.Offline |
        FileAttributes.Device | (FileAttributes)0x40000 | (FileAttributes)0x400000;
    static IEnumerable<FileInfo> Files(DirectoryInfo dir) {
        FileSystemInfo[] entries;
        try {
            if (!dir.Exists || (dir.Attributes & Skip) != 0) yield break;
            entries = dir.GetFileSystemInfos();
        } catch (IOException) { yield break; }
          catch (UnauthorizedAccessException) { yield break; }
        foreach (var item in entries) {
            if ((item.Attributes & Skip) != 0) continue;
            var folder = item as DirectoryInfo;
            if (folder != null) {
                foreach (var file in Files(folder)) yield return file;
            } else if (item.Extension.Equals(".gbx", StringComparison.OrdinalIgnoreCase)
                    || item.Extension.Equals(".pak", StringComparison.OrdinalIgnoreCase)) {
                yield return (FileInfo)item;
            }
        }
    }

    // Read the selected small title pack, archive directories and GPU caches.
    // Bound total I/O even when custom packs are several GiB.
    public static string Packs(string root, string title, int timeout) {
        var sw=Stopwatch.StartNew();
        var dir=new DirectoryInfo(root);
        if (!dir.Exists || (dir.Attributes & Skip)!=0) return "No local packs";
        var buffer=new byte[262144];
        int count=0, failed=0;
        long total=0, limit=96L*1024*1024;
        foreach (var file in dir.GetFiles()) {
            if (sw.ElapsedMilliseconds>=timeout || total>=limit) break;
            if ((file.Attributes & Skip)!=0) continue;
            string name=file.Name.ToLowerInvariant();
            bool zip=name.EndsWith(".zip");
            bool gpu=name.StartsWith("gpucache_") && zip;
            bool selected=title!="" && name.Equals(title.ToLowerInvariant()+"@nadeo.title.pack.gbx");
            if (!zip && !selected && !name.EndsWith(".pak")) continue;
            if (title!="" && name.StartsWith("tm") && !name.StartsWith(title,StringComparison.OrdinalIgnoreCase)) continue;
            try {
                using (var f=new FileStream(file.FullName,FileMode.Open,FileAccess.Read,
                        FileShare.ReadWrite | FileShare.Delete,4096,FileOptions.RandomAccess)) {
                    long size=Math.Min(f.Length, (selected ? 80L : gpu ? 8L : zip ? 1L : 2L)*1048576);
                    if (zip) f.Seek(-size,SeekOrigin.End);
                    size=Math.Min(size,limit-total);
                    while (size>0 && sw.ElapsedMilliseconds<timeout) {
                        int n=f.Read(buffer,0,(int)Math.Min(size,buffer.Length));
                        if (n==0) break;
                        size-=n;
                        total+=n;
                    }
                    count++;
                }
            } catch (IOException) { failed++; }
              catch (UnauthorizedAccessException) { failed++; }
        }
        return String.Format("{0} assets: {1} files, {2} bytes, {3} ms, {4} unavailable",
            dir.Name,count,total,sw.ElapsedMilliseconds,failed);
    }
    public static string Run(string root, int workers, int timeout, int chunk) {
        var folder=new DirectoryInfo(root);
        return Read(folder.Name,Files(folder),workers,timeout,chunk);
    }

    // A cold replay directory used to monopolize the entire queue for 8 s.
    // Keep one shared worker limit and deadline. Interleave 10:2:5 for
    // replays/maps/cache, letting remaining sources use all slots as others end.
    static IEnumerable<FileInfo> Mix(string userRoot,string cache) {
        using(var r=Files(new DirectoryInfo(Path.Combine(userRoot,"Replays"))).GetEnumerator())
        using(var m=Files(new DirectoryInfo(Path.Combine(userRoot,"Maps"))).GetEnumerator())
        using(var c=Files(new DirectoryInfo(cache)).GetEnumerator()) {
            var sources=new[]{r,m,c,r,r,c,r,r,c,r,m,r,c,r,r,c,r};
            bool any;
            do {
                any=false;
                foreach(var src in sources) {
                    if(!src.MoveNext()) continue;
                    any=true;
                    yield return src.Current;
                }
            } while(any);
        }
    }
    public static string Library(string userRoot,string cache,int workers,int timeout) {
        return Read("Library",Mix(userRoot,cache),workers,timeout,4096);
    }
    static string Read(string label,IEnumerable<FileInfo> files,int workers,int timeout,int chunk) {
        var sw = Stopwatch.StartNew();
        int count = 0, failed = 0;
        long bytes = 0;
        // Let the launcher's bounded parallel pass start even when cold reads block.
        int min, io;
        ThreadPool.GetMinThreads(out min,out io);
        if (workers>min) ThreadPool.SetMinThreads(workers,io);
        var options = new ParallelOptions { MaxDegreeOfParallelism = workers };
        Parallel.ForEach(files, options,
            () => new byte[chunk], (file, loop, buffer) => {
                if (sw.ElapsedMilliseconds >= timeout) { loop.Stop(); return buffer; }
                try {
                    using (var f = new FileStream(file.FullName, FileMode.Open, FileAccess.Read,
                        FileShare.ReadWrite | FileShare.Delete, 4096, FileOptions.RandomAccess)) {
                        Interlocked.Add(ref bytes, f.Read(buffer, 0, buffer.Length));
                        Interlocked.Increment(ref count);
                    }
                } catch (IOException) { Interlocked.Increment(ref failed); }
                  catch (UnauthorizedAccessException) { Interlocked.Increment(ref failed); }
                return buffer;
            }, buffer => {});
        return String.Format("{0}: {1} files, {2:F1} MiB, {3} ms, {4} unavailable",
            label, count, bytes / 1048576.0, sw.ElapsedMilliseconds, failed);
    }
}
