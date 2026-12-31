#if MP4
// The ordinary startup field is consumed by the game after profile selection.
// Never set the single-title/test modes or replace a launcher or protocol link.
string assignedTitle;
bool triedStartup, catalogDone;
uint catalogAt, nextCatalogPoll;
CGameCtnReplayRecordInfo@ shellRecord;

void ReleaseStartup(CGameManiaPlanet@ a) {
    if (assignedTitle!="" && a !is null && a.StartupManiaTitle==assignedTitle)
        a.StartupManiaTitle="";
    assignedTitle="";
}

void StartupRoute(CGameManiaPlanet@ a,uint now) {
    if (target=="") { ReleaseStartup(a); return; }
    if (hadTitle || racing || loading || a.Editor !is null || now-started>600000 ||
        UI::IsKeyDown(UI::Key::LeftShift) || UI::IsKeyDown(UI::Key::RightShift)) {
        ReleaseStartup(a);
        target="";
        return;
    }
    if (!triedStartup) {
        triedStartup=true;
        if (a.CmdLineUrlMptp!="" || a.StartupManiaTitle!="") { target=""; return; }
        if (!stations && lastContext==16 &&
            (target=="TMLagoon@nadeo" || target=="TMCanyon@nadeo" ||
             target=="TMValley@nadeo" || target=="TMStadium@nadeo") &&
            IO::FileExists(IO::FromUserGameFolder("Packs/"+target+".Title.Pack.gbx"))) {
            a.StartupManiaTitle=target;
            if (a.StartupManiaTitle==target) {
                assignedTitle=target;
                DiagnosticLog("PitStop | native startup requested");
            }
        }
    }
    if (!stations) { stationSince=0; return; }
    if (stationSince==0) stationSince=now;
    if (assignedTitle!="") {
        if (now-stationSince<1500) return;
        ReleaseStartup(a);
    }
    if (lastContext!=1 || now-stationSince<50+attempts*550 ||
        a.ManiaPlanetScriptAPI.ActiveContext_ClassicDialogDisplayed) return;
    if (!Installed(a,target)) {
        if (now-stationSince>2000) { DiagnosticWarning("PitStop | startup title unavailable"); target=""; }
        else attempts++;
        return;
    }
    string id=target;
    if (++attempts>=9) target="";
    DiagnosticLog("PitStop | requesting "+id);
    a.ManiaPlanetScriptAPI.EnterTitle(id);
}

void EndCatalog() {
    @shellRecord=null;
    bootRevision="";
    catalogDone=true;
}

// Observe the shell catalog being replaced, rather than assuming that entering
// a title or seeing an unchanged count means that a fresh scan has finished.
void StartupCatalog(CGameManiaPlanet@ a,uint now) {
    if (catalogDone) return;
    if (!hooked || !quick || nativeMisses!=0 || racing || loading || a.Editor !is null ||
        now-started>600000) { EndCatalog(); return; }
    if (shellRecord is null) {
        if (hadTitle) { EndCatalog(); return; }
        if (now<nextCatalogPoll) return;
        nextCatalogPoll=now+50;
        if (a.ReplayRecordInfos.Length==0 || a.ReplayRecordInfos[0] is null) return;
        @shellRecord=a.ReplayRecordInfos[0];
        catalogAt=now;
        DiagnosticLog("PitStop | shell catalog "+a.ReplayRecordInfos.Length);
        if (bootRevision=="") {
            if (IO::FileExists(IO::FromStorageFolder("dirty.flag"))) { EndCatalog(); return; }
            // Capture filenames before title entry. Metadata validation must
            // still finish and be checked again on the editor's first refresh.
            try { bootRevision=localReplays.Check("Replays"); } catch { EndCatalog(); }
        }
        return;
    }
    if (!hadTitle || stations || (lastContext!=15 && lastContext!=2)) return;
    uint count=a.ReplayRecordInfos.Length;
    if (count>0 && a.ReplayRecordInfos[0] !is null && shellRecord !is a.ReplayRecordInfos[0] &&
        bootRevision!="" && (bootRevision.StartsWith("local-") || bootRevision==LiveRevision(1))) {
        lastNative=bootRevision;
        lastNativeAt=now;
        nativeScope=a.LoadedManiaTitle.TitleId+"|"+count;
        DiagnosticLog("PitStop | startup catalog "+count+" after "+(now-catalogAt)+" ms");
    }
    EndCatalog();
}
#endif
