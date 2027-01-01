bool visible, reduced, flares, tess, browser, ready, hadTitle, racing;
uint started, lastTick, lastPhase, worst, spikes, frames, lastLoad;
string phase, previous, note;
bool loading, stations;
uint loadStarted;
int lastContext=-1;
bool channelPage, hasMap, joined;
#if MP4
string previousServer, previousServerTitle;
bool fromChannel;
#endif
#if MP4
CGameDisplaySettingsWrapper::EFxBloomHdr bloom;
CGameDisplaySettingsWrapper::EFxMotionBlur blur;
CGameDisplaySettingsWrapper::EWaterReflect water;
CGameDisplaySettingsWrapper::EVehicleReflect car;
CGameDisplaySettingsWrapper::ERealtimeSSAA ssaa;
bool savedFx;
#endif

void Graphics(bool low) {
    auto a = cast<CGameManiaPlanet>(GetApp());
    if (a is null || a.Viewport is null || low == reduced) return;
    auto v = a.Viewport;
    if (low) {
        flares = v.EnableLightFlares;
        tess = v.EnableTessellation;
    }
    v.EnableLightFlares = low ? false : flares;
    v.EnableTessellation = low ? false : tess;
    reduced = low;
#if MP4
    if (a.ManiaPlanetScriptAPI is null) return;
    auto d = a.ManiaPlanetScriptAPI.DisplaySettings;
    if (d is null) return;
    if (low) {
        bloom = d.FxBloomHdr;
        blur = d.FxMotionBlur;
        water = d.WaterReflect;
        car = d.VehicleReflect;
        ssaa = d.RealtimeSSAA;
        savedFx = true;
        d.FxBloomHdr = CGameDisplaySettingsWrapper::EFxBloomHdr::None;
        d.FxMotionBlur = CGameDisplaySettingsWrapper::EFxMotionBlur::None;
        d.WaterReflect = CGameDisplaySettingsWrapper::EWaterReflect::Low;
        d.VehicleReflect = CGameDisplaySettingsWrapper::EVehicleReflect::Low;
        d.RealtimeSSAA = CGameDisplaySettingsWrapper::ERealtimeSSAA::Disabled;
    } else if (savedFx) {
        d.FxBloomHdr = bloom;
        d.FxMotionBlur = blur;
        d.WaterReflect = water;
        d.VehicleReflect = car;
        d.RealtimeSSAA = ssaa;
        savedFx = false;
    }
#endif
}

// Openplanet can enable an existing module without running Main again.
void OnEnabled() {
    if (!refreshStopped) return;
    refreshStopped=false;
    lastTick=0;
    lastPhase=Time::Now;
#if MP4
    AttachRefreshCallbacks();
#endif
}

void OnDisabled() { StopFast(); Graphics(false); }
void OnDestroyed() { StopFast(); Graphics(false); }

void Main() {
    started = lastPhase = Time::Now;
    DiagnosticLog("PitStop | script started");
    InitFast();
}

uint lastPlayPoll;
void RecordFrame(uint gap) {
    frames++;
    if (gap > worst) worst = gap;
    if (gap >= 50) spikes++;
}

void Update(float dt) {
    if (refreshStopped) return;
    uint now = Time::Now;
#if MP4
    ProfileAssetGap(now);
#endif
#if TURBO
    AlignTurboClock(now);
#endif
    auto a = cast<CGameManiaPlanet>(GetApp());
    if (a is null) return;
    bool playing = a.CurrentPlayground !is null;
    if (playing && racing && !loading && now-lastPlayPoll<25) {
        FrameSample(now,now-lastTick);
        RecordFrame(now-lastTick);
        lastTick=now;
        return;
    }
    lastPlayPoll=now;
    auto api = a.ManiaPlanetScriptAPI;
    if (api is null) return;
#if TURBO
    auto ctl = a.ManiaTitleFlowScriptAPI;
#else
    auto ctl = a.ManiaTitleControlScriptAPI;
#endif
    ready = !playing && ctl !is null && ctl.IsReady && a.Editor is null;
    bool title = a.LoadedManiaTitle !is null;
#if MP4
    ready=ready && title;
#endif
    bool web = api.ActiveContext_ManialinkBrowserDisplayed;
    bool menu = api.ActiveContext_MenuStationsDisplayed;
#if TURBO
    joined=api.ActiveContext==CGameManiaPlanetScriptAPI::EContext::Multi ||
        api.ActiveContext==CGameManiaPlanetScriptAPI::EContext::MultiLoadScreen;
    hasMap=api.CurrentMap !is null;
    if (lastContext!=int(api.ActiveContext)) {
        lastContext=int(api.ActiveContext);
        Timing("context "+lastContext+" ready="+ready+" map="+hasMap+" online="+joined);
    }
#else
    bool channels=menu && api.ActiveContext_MenuStationsPage==CGameManiaPlanetScriptAPI::EMenuStationsPage::Channels;
    bool mapPresent=api.CurrentMap !is null;
    bool connected=playing && api.ActiveContext==CGameManiaPlanetScriptAPI::EContext::Multi;
    if (channels) fromChannel=true;
    if (menu && !channels && !title && lastContext==1 && !channelPage) fromChannel=false;
    if (connected && !joined && title && !fromChannel && api.CurrentServerLogin.Length>0) {
        previousServer=api.CurrentServerLogin;
        previousServerTitle=a.LoadedManiaTitle.TitleId;
    }
    if (lastContext!=int(api.ActiveContext) || channels!=channelPage || mapPresent!=hasMap || connected!=joined) {
        lastContext=int(api.ActiveContext);
        channelPage=channels;
        hasMap=mapPresent;
        joined=connected;
        DiagnosticLog("PitStop | context "+lastContext+" channels="+channels+" map="+mapPresent+" online="+connected);
    }
#endif
    bool load = api.ActiveContext == CGameManiaPlanetScriptAPI::EContext::SoloLoadScreen
             || api.ActiveContext == CGameManiaPlanetScriptAPI::EContext::MultiLoadScreen;
    if (a.Network !is null && a.Network.PlaygroundClientScriptAPI !is null)
        load = load || a.Network.PlaygroundClientScriptAPI.IsLoadingScreen;
#if MP4
    TransitionTimes(now,lastTick==0 ? 0 : now-lastTick,lastContext,title,playing,load,channels);
    if (atStationWithTitle || swapAt!=0 || (menu && title))
        TitleSwap(a,now,lastTick==0 ? 0 : now-lastTick,lastContext,title,playing,load,menu);
#endif
    LoadTimes(now,load,api.ActiveContext==CGameManiaPlanetScriptAPI::EContext::Multi);
    if (lastTick > 0 && now - lastTick >= 300) {
        Timing("callback gap " + (now-lastTick) + " ms in " + phase);
    }
    if (phase == "" || load != loading || web != browser || title != hadTitle || playing != racing || menu != stations) {
        if (load && !loading) loadStarted=now;
        if (loading && !load) {
            lastLoad = now - loadStarted;
            Timing("load complete "+lastLoad+" ms, online="+(api.ActiveContext==CGameManiaPlanetScriptAPI::EContext::Multi));
        }
        previous = phase + " " + (now - lastPhase) + " ms";
        lastPhase = now;
        phase = load ? "Loading" : web ? "Browser" : playing ? "Playground" : title ? "Title" : menu ? "Stations" : "Shell";
        DiagnosticLog("PitStop | +" + (now-started) + " ms | " + phase + " | previous " + previous);
        loading = load;
        browser = web;
        hadTitle = title;
        racing = playing;
        stations = menu;
    }
    FrameContext(a,now);
    if (lastTick>0) FrameSample(now,now-lastTick);
    if (lastTick > 0 && !load && !loading && lastPhase != now) {
        RecordFrame(now-lastTick);
    }
    lastTick = now;
    FastUpdate(a, now);
    SwitchUpdate(a,now);
#if MP4
    if (editPending) CheckEditorOpen(a,now);
    UpdateAssetTrip(a,now);
    if (assetStage==0 && (warmTextures || textureTitle!="")) TextureUpdate(a,now);
#else
    if (turboWarm || turboPending!="") TurboTextureUpdate(a,now);
#endif
    if (playing && ownedSolo && visible && !load && UI::IsOverlayShown()) SearchStep();
    if (visible && !playing && !load && UI::IsOverlayShown()) SearchStep();
}

void RenderMenu() {
    if (UI::MenuItem("PitStop", "", visible)) visible = !visible;
}

void RenderInterface() {
    if (!visible) return;
    UI::SetNextWindowSize(660, 480, UI::Cond::FirstUseEver);
    if (UI::Begin("PitStop", visible)) {
        UI::Text(phase + "  |  Last load screen " + lastLoad + " ms  |  Previous " + previous);
        UI::Text(frames + " frames  |  " + spikes + " gaps >= 50 ms  |  Worst " + worst + " ms");
        UI::SameLine();
        if (UI::Button("Reset")) {
            frames = spikes = worst = 0;
            FrameReset();
            for (uint i=0;i<frameSummary.Length;i++) frameSummary[i]="";
            frameLog=0;
        }
#if MP4
        AssetPanel(cast<CGameManiaPlanet>(GetApp()));
#endif
        FramePanel();
        LongPanel();
        if (UI::Button(reduced ? "Restore graphics" : "Reduce effects")) Graphics(!reduced);
        UI::SameLine();
#if MP4
        UI::Text("Flares, tessellation, bloom, blur, reflections, SSAA");
        warmTextures=UI::Checkbox("Preload first-map textures in the title menu",warmTextures);
        if (UI::IsItemHovered()) UI::SetTooltip("Uses extra memory and disk bandwidth. Hold Shift in the menu to skip. Turning off stops new requests.");
        if (warmTextures && textureStatus!="") UI::TextWrapped(textureStatus);
#else
        UI::Text("Flares and tessellation");
        turboWarm=UI::Checkbox("Experimental: preload last environment on next launch",turboWarm);
        if (turboWarm) UI::TextWrapped(turboStatus);
#endif
        auto a = cast<CGameManiaPlanet>(GetApp());
        if (browser && a !is null && a.SystemOverlay !is null && a.SystemOverlay.ManialinkBrowser !is null)
            if (UI::Button("Close ManiaLink browser")) a.SystemOverlay.ManialinkBrowser.ManialinkBrowser_OnQuit();
        UI::Separator();
        Library();
    }
    UI::End();
}
