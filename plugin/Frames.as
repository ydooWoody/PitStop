// Update callbacks measure time between game updates, not GPU presents.
// Separate the browser overlay from a page retained after it was hidden.
uint frameStart, frameMode, frameCount, lateCount, framePeak, framePeakAt;
uint framePoll, frameLog, lastFrameMode;
bool pageActive;
string[] frameSummary={"","",""};

void FrameReset() {
    frameStart=frameCount=lateCount=framePeak=framePeakAt=0;
}

void FrameContext(CGameManiaPlanet@ a,uint now) {
    if (loading || (!racing && !browser) || a.Editor !is null) {
        pageActive=false;
        FrameReset();
        return;
    }
    if (now-framePoll>=250 || browser || frameStart==0) {
        framePoll=now;
        pageActive=false;
        if (!browser && a.SystemOverlay !is null) {
            auto b=a.SystemOverlay.ManialinkBrowser;
            pageActive=b !is null && b.Manialink_Active && (b.CurrentPage !is null || b.CurrentManiaApp !is null);
        }
    }
    uint mode=browser ? 2 : pageActive ? 1 : 0;
    if (frameStart==0 || frameMode!=mode || lastPhase==now) {
        FrameReset();
        frameMode=mode;
        frameStart=now;
    }
}

void FrameSample(uint now,uint gap) {
    if (frameStart==0 || now==frameStart) return;
    frameCount++;
    if (gap>=17) lateCount++;
    if (gap>framePeak) { framePeak=gap; framePeakAt=now; }
    uint span=now-frameStart;
    if (span<2000) return;
    string label=frameMode==2 ? "ManiaLink" : frameMode==1 ? "HiddenPage" : "Race";
    frameSummary[frameMode]=label+"    "+(frameCount*1000/span)+" updates/s    "+lateCount+" over 16 ms    worst "+framePeak+" ms";
    if (frameLog==0 || lastFrameMode!=frameMode || framePeak>=50 || now-frameLog>=30000) {
        Timing("frames "+label+" span="+span+" count="+frameCount+" late="+lateCount+
            " peak="+framePeak+" ago="+(now-framePeakAt));
        frameLog=now;
        lastFrameMode=frameMode;
    }
    FrameReset();
    frameStart=now;
}

void FramePanel() {
    if (!UI::TreeNode("Frame pacing and ManiaLink")) return;
    UI::TextWrapped("Latest two-second samples by state. Loading screens are excluded. A hidden active page may be idle.");
    for (uint i=0;i<frameSummary.Length;i++) if (frameSummary[i]!="") UI::Text(frameSummary[i]);
    if (pageActive && !browser && racing && !loading) {
        auto a=cast<CGameManiaPlanet>(GetApp());
        if (UI::Button("Quit hidden ManiaLink page") && a !is null && a.SystemOverlay !is null &&
            !a.ManiaPlanetScriptAPI.ActiveContext_ManialinkBrowserDisplayed) {
            auto b=a.SystemOverlay.ManialinkBrowser;
            if (b !is null && b.Manialink_Active) b.ManialinkBrowser_OnQuit();
        }
        if (UI::IsItemHovered()) UI::SetTooltip("Closes the current in-game page. Unsaved page input can be lost.");
    }
    UI::TreePop();
}
