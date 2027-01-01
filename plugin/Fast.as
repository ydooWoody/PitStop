bool refreshStopped;
uint refreshGeneration;
string revision, lastNative, nativeScope, target;
uint pollAt, lastNativeAt, nativeHits, nativeMisses, stationSince;
bool live, hooked, quick = true;
uint attempts;
uint refreshAt;
bool wasCached;
bool verified;
string bootRevision;
array<string> basket;
#if MP4
// Capture names before the native scan. Fill the baseline in small batches
// afterwards and refuse reuse if anything looks new or the scan was interrupted.
class DiskList {
    string[]@ names;
    int64[] times;
    uint64[] sizes;
    uint serial;
    bool valid;
    int64 cutoff;
    uint position;
    bool pending;
    void Step() {
        if (!pending) return;
        if (racing || loading || !hadTitle) { pending=false; return; }
        uint begin=Time::Now;
        try {
            while (position<names.Length) {
                string path=names[position];
                int64 stamp=IO::FileModifiedTime(path);
                if (stamp<=0 || stamp>=cutoff) { pending=false; return; }
                times[position]=stamp;
                sizes[position]=IO::FileSize(path);
                position++;
                if (position%32==0 || Time::Now-begin>=1) return;
            }
            pending=false;
            valid=true;
            DiagnosticLog("PitStop | local baseline ready "+position);
        } catch { pending=false; }
    }
    string Check(const string &in folder) {
        uint begin=Time::Now;
        bool same=valid;
        valid=pending=false;
        cutoff=Time::Stamp;
        string root=IO::FromUserGameFolder(folder);
        if (!IO::FolderExists(root)) return "";
        auto files=IO::IndexFolder(root,true);
        if (files.Length==0) return "";
        if (names is null || names.Length!=files.Length) same=false;
        for (uint i=0;same && i<files.Length;i++) {
            string path=files[i];
            same=names[i]==path && times[i]==IO::FileModifiedTime(path) && sizes[i]==IO::FileSize(path);
        }
        valid=same;
        if (!same) {
            @names=files;
            times.Resize(files.Length);
            sizes.Resize(files.Length);
            serial++;
            position=0;
            pending=true;
        }
        DiagnosticLog("PitStop | "+folder+" metadata "+files.Length+" files in "+(Time::Now-begin)+" ms");
        return "local-"+folder+serial;
    }
}
DiskList localMaps,localReplays;

string RefreshToken(uint kind,bool enabled) {
    if (!enabled || UI::IsKeyDown(UI::Key::LeftShift) || UI::IsKeyDown(UI::Key::RightShift)) return "";
    string token=LiveRevision(kind);
    if (token!="" || IO::FileExists(IO::FromStorageFolder("dirty.flag"))) return token;
    verified=false;
    if (kind==2) return localMaps.Check("Maps");
    return localReplays.Check("Replays");
}

bool mapHook, mapCached, mapQuick=true;
string mapRevision, mapScope;
uint mapAt, mapStarted, mapHits, mapMisses;

bool MapRefresh(CMwStack &in stack, CMwNod@ node) {
    if (refreshStopped) return true;
    try {
        auto a=cast<CGameManiaPlanet>(GetApp());
        if (a is null || a.LoadedManiaTitle is null || a.Editor !is null || a.CurrentPlayground !is null) {
            mapRevision="";
            return true;
        }
        mapStarted=Time::Now;
        string token=RefreshToken(2,mapQuick);
        string scope=a.LoadedManiaTitle.TitleId+"|"+a.ChallengeInfos.Length;
        mapCached=mapQuick && token!="" && token==mapRevision && mapScope==scope &&
            a.ChallengeInfos.Length>0 && (verified || Time::Now-mapAt<600000) &&
            !UI::IsKeyDown(UI::Key::LeftShift) && !UI::IsKeyDown(UI::Key::RightShift);
        if (mapCached) { mapHits++; return false; }
        mapMisses++;
        mapRevision=token;
        mapScope=scope;
        mapAt=Time::Now;
    } catch { mapRevision=""; }
    return true;
}
#endif

string LiveRevision(uint kind=0) {
    verified=false;
    string file = IO::FromStorageFolder("live.txt");
    if (!IO::FileExists(file) || IO::FileExists(IO::FromStorageFolder("dirty.flag"))) return "";
    try {
        IO::File f(file, IO::FileMode::Read);
        string token = f.ReadLine().Trim();
        for (uint i=1;i<=2 && !f.EOF();i++) {
            string line=f.ReadLine().Trim();
            if (i==kind && line!="") token=line;
        }
        int64 audit;
        verified=!f.EOF() && Text::TryParseInt64(f.ReadLine().Trim(),audit) &&
            audit<=Time::Stamp && Time::Stamp-audit<600;
        int64 stamp = IO::FileModifiedTime(file);
        f.Close();
        if (stamp <= Time::Stamp && Time::Stamp-stamp <= 2) return token;
    } catch {}
    return "";
}

bool RefreshIntercept(CMwStack &in stack, CMwNod@ node) {
    if (refreshStopped) return true;
    try {
        refreshAt=Time::Now;
#if MP4
        // RefreshToken already checks the watcher before trying local metadata.
        string token = RefreshToken(1,quick);
#else
        string token = LiveRevision(1);
#endif
        auto a = cast<CGameManiaPlanet>(GetApp());
        if (a is null || a.LoadedManiaTitle is null) return true;
        string scope = a.LoadedManiaTitle.TitleId + "|" + a.ReplayRecordInfos.Length;
        wasCached=false;
        uint age = Time::Now-lastNativeAt;
        if (quick && token != "" && token == lastNative && scope == nativeScope &&
            (verified || age < 600000) && a.ReplayRecordInfos.Length > 0 &&
            !UI::IsKeyDown(UI::Key::LeftShift) && !UI::IsKeyDown(UI::Key::RightShift)) {
            nativeHits++;
            wasCached=true;
            DiagnosticLog("PitStop | cached native refresh " + nativeHits);
            return false;
        }
        lastNative = token;
        nativeScope = scope;
        lastNativeAt = Time::Now;
        nativeMisses++;
        DiagnosticLog("PitStop | native disk refresh, records=" + a.ReplayRecordInfos.Length);
    } catch { lastNative = ""; }
    return true;
}

#if MP4
void AttachRefreshCallbacks() {
    if (!hooked) {
        try {
            Dev::InterceptProc("CGameDataFileManagerScript", "Replay_RefreshFromDisk", RefreshIntercept);
            hooked = true;
            DiagnosticLog("PitStop | monitoring Replay_RefreshFromDisk");
        } catch { DiagnosticWarning("PitStop | callback unavailable: " + getExceptionInfo()); }
    }
    if (!mapHook) {
        try {
            Dev::InterceptProc("CGameDataFileManagerScript","Map_RefreshFromDisk",MapRefresh);
            mapHook=true;
            DiagnosticLog("PitStop | monitoring Map_RefreshFromDisk");
        } catch { DiagnosticWarning("PitStop | map callback unavailable: "+getExceptionInfo()); }
    }
}
#endif

void InitFast() {
    refreshStopped=false;
#if MP4
    target=startTitle;
    bootRevision=LiveRevision(1);
    DiagnosticLog("PitStop | watcher at boot=" + (bootRevision!=""));
    AttachRefreshCallbacks();
    string file = IO::FromStorageFolder("enter.txt");
    if (IO::FileExists(file)) {
        try {
            IO::File f(file, IO::FileMode::Read);
            string id = f.ReadLine().Trim();
            int64 stamp;
            bool valid = Text::TryParseInt64(f.ReadLine().Trim(), stamp);
            f.Close();
            IO::Delete(file);
            if (valid && stamp <= Time::Stamp && Time::Stamp-stamp < 600 && id.EndsWith("@nadeo") && id.StartsWith("TM")) {
                target=id;
                titleOverride=true;
            }
        } catch {}
    }
#endif
}

void StopFast() {
    // Stop accepting work before detaching only our own intercepts.
    refreshStopped=true;
    refreshGeneration++;
    refreshAt=0;
    reading=false;
    indexed=false;
    ClearSwitch("");
#if MP4
    localMaps.pending=localReplays.pending=false;
    localMaps.valid=localReplays.valid=false;
    mapStarted=0;
    mapRevision=lastNative="";
    assetStage=assetFrames=0;
    editPending=assetBusy=false;
    target="";
    if (mapHook) {
        try {
            Dev::ResetInterceptProc("CGameDataFileManagerScript","Map_RefreshFromDisk",MapRefresh);
            mapHook=false;
        } catch { DiagnosticWarning("PitStop | map callback cleanup failed: "+getExceptionInfo()); }
    }
    if (hooked) {
        try {
            Dev::ResetInterceptProc("CGameDataFileManagerScript","Replay_RefreshFromDisk",RefreshIntercept);
            hooked=false;
        } catch { DiagnosticWarning("PitStop | replay callback cleanup failed: "+getExceptionInfo()); }
    }
    EndCatalog();
    if (assignedTitle!="") ReleaseStartup(cast<CGameManiaPlanet>(GetApp()));
#endif
}

void FastUpdate(CGameManiaPlanet@ a, uint now) {
#if MP4
    if (mapStarted!=0) {
        DiagnosticLog("PitStop | map refresh to next update "+(now-mapStarted)+" ms, cached="+mapCached+" records="+a.ChallengeInfos.Length);
        if (!mapCached && hadTitle && mapRevision!="" && (mapRevision.StartsWith("local-") || mapRevision==LiveRevision(2)))
            mapScope=a.LoadedManiaTitle.TitleId+"|"+a.ChallengeInfos.Length;
        mapStarted=0;
    }
    if (!hadTitle) mapRevision="";
    if (refreshAt!=0) {
        DiagnosticLog("PitStop | refresh to next update " + (now-refreshAt) + " ms, cached=" + wasCached);
        if (!wasCached && hadTitle && lastNative!="" && (lastNative.StartsWith("local-") || lastNative==LiveRevision(1)))
            nativeScope=a.LoadedManiaTitle.TitleId+"|"+a.ReplayRecordInfos.Length;
        refreshAt=0;
    }
    if (!directChecked) TakePlan(a,now);
    if (!connectDone) ConnectUpdate(a,now);
    if (target!="" || assignedTitle!="") StartupRoute(a,now);
    if (directTitle!="") DirectUpdate(a,now);
    if (!catalogDone) StartupCatalog(a,now);
    if (localMaps.pending) localMaps.Step();
    else if (catalogDone && localReplays.pending) localReplays.Step();
    if (waitingForMenu || awaitingTrack) return;
#endif
    if (!visible || racing || loading || reading || now-pollAt < 350 || !UI::IsOverlayShown()) return;
    pollAt=now;
    string token=LiveRevision();
    live=token!="";
    if (!mapsOnly && live && indexed && token!=revision) BeginRead();
}

void BeginRead() {
    if (refreshStopped || reading) return;
    reading=true;
    startnew(CoroutineFunc(ReadIndex));
}

void FastControls() {
#if MP4
    Shortcuts();
    auto stationApp=cast<CGameManiaPlanet>(GetApp());
    if (stations && lastContext==1 && !browser && !loading && !racing && stationApp !is null &&
        stationApp.Editor is null && stationApp.ManiaPlanetScriptAPI !is null &&
        !stationApp.ManiaPlanetScriptAPI.ActiveContext_ClassicDialogDisplayed) {
        UI::Text(hadTitle ? "Switch title" : "Open title");
        string[] names={"Lagoon","Valley","Canyon","Stadium"};
        for (uint j=0;j<names.Length;j++) {
            UI::SameLine();
            if (UI::Button(names[j])) EnterStation(names[j]);
        }
        auto api=cast<CGameManiaPlanet>(GetApp()).ManiaPlanetScriptAPI;
        if (UI::TreeNode("All installed titles")) {
            titleFilter=UI::InputText("Filter titles",titleFilter);
            string filter=titleFilter.ToLower();
            for (uint j=0;j<api.TitleIdsInstalled.Length;j++) {
                string id=api.TitleIdsInstalled[j];
                if (filter!="" && !id.ToLower().Contains(filter)) continue;
                if (UI::Button(id+"##title"+j)) { api.EnterTitle(id); break; }
            }
            UI::TreePop();
        }
    }
    if (ready && hadTitle && !stations && previousServer!="") {
        auto app=cast<CGameManiaPlanet>(GetApp());
        if (app.LoadedManiaTitle !is null && app.LoadedManiaTitle.TitleId==previousServerTitle) {
            if (UI::Button("Rejoin last server"))
                app.ManiaPlanetScriptAPI.Dialog_JoinServer(previousServer,"",false,false,previousServerTitle,false,false);
            if (UI::IsItemHovered()) UI::SetTooltip(previousServer);
        }
    }
#endif
    UI::Text(live ? "Live index" : "Standalone");
    if (hooked) {
        UI::SameLine();
        quick=UI::Checkbox("Reuse unchanged replay list",quick);
        if (UI::IsItemHovered()) UI::SetTooltip("Hold Shift during native Refresh to force a full scan.");
        UI::SameLine();
        UI::Text(nativeHits + " cached / " + nativeMisses + " full");
    }
#if MP4
    if (mapHook) {
        mapQuick=UI::Checkbox("Reuse unchanged map list",mapQuick);
        if (UI::IsItemHovered()) UI::SetTooltip("Hold Shift during Refresh to rescan maps.");
        UI::SameLine();
        UI::Text(mapHits+" cached / "+mapMisses+" full");
    }
    if (basket.Length>0) {
        if (ready && UI::Button("Edit selected ("+basket.Length+")")) {
            auto a=cast<CGameManiaPlanet>(GetApp());
            MwFastBuffer<wstring> list;
            for (uint j=0;j<basket.Length;j++) {
                if (!IO::FileExists(IO::FromUserGameFolder(basket[j]))) {
                    note="Selection contains a missing replay. Clear it and try again.";
                    return;
                }
                list.Add(wstring(basket[j].SubStr(8).Replace("/","\\")));
            }
            a.ManiaTitleControlScriptAPI.EditReplay(list);
        }
        if (ready) UI::SameLine();
        if (UI::Button("Clear selection")) basket.Resize(0);
    }
#endif
}

string titleFilter;

void EnterStation(const string &in name) {
    auto app = cast<CGameManiaPlanet>(GetApp());
    app.ManiaPlanetScriptAPI.EnterTitle("TM"+name+"@nadeo");
}
