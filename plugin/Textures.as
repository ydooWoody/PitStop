#if MP4
// File names only. The game resolves these in its own mounted collection.
// These were resident after returning from the first Lagoon campaign map tested.
const string[] lagoonTextures={
    "Arena_D.dds", "Arena_N.dds", "Arena_S.dds", "BirdSea_D.dds",
    "BirdSea_S.dds", "Bird_D.dds", "Bird_S.dds", "BuildingCubeInside.dds",
    "BuildingCubeInsideLounge.dds", "BuildingNeon_I.dds", "Canvas_D.dds", "Canvas_N.dds",
    "Canvas_S.dds", "CityFloor_D.dds", "CityFloor_N.dds", "CityFloor_S.dds",
    "CityFloor_X2.dds", "City_D.dds", "City_N.dds", "City_S.dds",
    "CliffPxz_D.dds", "CliffPxz_N.dds", "CliffPxz_S.dds", "Decals3D2_D .dds",
    "Decals3D_D.dds", "DecalsGround_D.dds", "DecalsGround_N.dds", "DecalsGround_S.dds",
    "Dirt_D.dds", "Dirt_N.dds", "Dirt_S.dds", "Dirt_X2.dds",
    "FieldMud_D.dds", "FieldMud_N.dds", "FieldMud_S.dds", "Field_D.dds",
    "Field_N.dds", "Field_S.dds", "Glass_N.dds", "HillPxz_D.dds",
    "HillPxz_N.dds", "HillPxz_S.dds", "HotelTrans_D.dds", "HotelTrans_N.dds",
    "HotelTrans_S.dds", "Hotel_D.dds", "Hotel_I.dds", "Hotel_N.dds",
    "Hotel_S.dds", "Land_D.dds", "Land_N.dds", "Land_S.dds",
    "Land_X2.dds", "Lawn_D.dds", "Lawn_N.dds", "Lawn_S.dds",
    "Lights_D.dds", "Lights_I.dds", "Lights_N.dds", "Lights_S.dds",
    "Objects_D.dds", "Objects_N.dds", "Objects_S.dds", "RoadMain_D.dds",
    "RoadMain_N.dds", "RoadMain_S.dds", "RoadStructure_D.dds", "RoadStructure_N.dds",
    "RoadStructure_S.dds", "RocksTop_D.dds", "RocksTop_N.dds", "RocksTop_S.dds",
    "Sand_D.dds", "Sand_N.dds", "Sand_S.dds", "ScreenMask_D.dds",
    "SeaFloor_D.dds", "SeaFloor_N.dds", "SeaFloor_S.dds", "SeaFloor_X2.dds",
    "StartSignGlow.dds", "ThemeParkNeon_I.dds", "ThemeParkRoad_D.dds", "ThemeParkRoad_N.dds",
    "ThemeParkRoad_S.dds", "ThemeParkStructure_D.dds", "ThemeParkStructure_N.dds", "ThemeParkStructure_S.dds",
    "TransitionRoad_D.dds", "TransitionRoad_N.dds", "TransitionRoad_S.dds", "TransitionRocks_D.dds",
    "TransitionRocks_N.dds", "TransitionRocks_S.dds", "Transition_D.dds", "Transition_N.dds",
    "Transition_S.dds", "Transparents_D.dds", "Transparents_N.dds", "Transparents_S.dds",
    "TreeSprite_D.dds", "TreeSprite_N.dds", "WarpGWeight.dds", "WarpPxz_D.dds",
    "WarpPxz_N.dds", "WarpSand_D.dds", "WarpSat_D.dds", "WheelStructure_D.dds",
    "WheelStructure_I.dds", "WheelStructure_N.dds", "WheelStructure_S.dds", "WheelTrans_D.dds",
    "WheelTrans_N.dds", "WheelTrans_S.dds", "WheelWindow_D.dds", "WheelWindow_N.dds",
    "WheelWindow_S.dds", "Wheel_D.dds", "Wheel_N.dds", "Wheel_S.dds"
};

[Setting hidden]
bool warmTextures=true;
bool textureDone;
uint textureMenuAt;
string textureStatus, learnEnv, textureTitle, textureEnv;
uint textureGeneration;
[Setting hidden]
string recentEnvironments="";

string TextureEnvironment(const string &in title) {
    string id=title.ToLower();
    if (id=="tmlagoon@nadeo") return "Lagoon";
    if (id=="tmcanyon@nadeo") return "Canyon";
    if (id=="tmvalley@nadeo") return "Valley";
    if (id=="tmstadium@nadeo") return "Stadium";
    return "";
}

string TextureList(const string &in env) {
    return IO::FromStorageFolder("textures-"+env+".txt");
}

// Community titles can mix environments. Keep only their latest observed
// collection, never a map name, player, path or server. Only allow four roots.
string KnownCollection(const string &in name) {
    return TextureEnvironment("TM"+name+"@nadeo");
}

string MenuEnvironment(CGameManiaTitle@ title) {
    string env=TextureEnvironment(title.TitleId);
    if (env!="") return env;
    string key=title.TitleId.ToLower()+"=";
    auto rows=recentEnvironments.Split("|");
    for (uint i=0;i<rows.Length && i<24;i++)
        if (rows[i].StartsWith(key)) return KnownCollection(rows[i].SubStr(key.Length));
    return TextureEnvironment(title.BaseTitleId);
}

void RememberCollection(const string &in id,const string &in env) {
    if (TextureEnvironment(id)!="" || id=="" || id.Length>150 || id.Contains("|") ||
        id.Contains("=") || id.Contains("\n") || id.Contains("\r") || env=="") return;
    string key=id.ToLower()+"=";
    string result=key+env;
    auto rows=recentEnvironments.Split("|");
    uint count=1;
    for (uint i=0;i<rows.Length && count<24;i++) {
        if (rows[i]=="" || rows[i].StartsWith(key) || rows[i].Length>160) continue;
        result+="|"+rows[i];
        count++;
    }
    recentEnvironments=result;
}

bool CanQueueTexture(CGameManiaPlanet@ a) {
    return warmTextures && ready && hadTitle && lastContext==15 && !loading && !racing &&
        !stations && !browser && !joined && !waitingForMenu && !awaitingTrack &&
        a.LoadedManiaTitle !is null && a.Editor is null && a.CurrentPlayground is null &&
        a.ManiaPlanetScriptAPI !is null && !a.ManiaPlanetScriptAPI.ActiveContext_ClassicDialogDisplayed &&
        a.ManiaPlanetScriptAPI.CurrentServerLogin=="" &&
        !UI::IsKeyDown(UI::Key::LeftShift) && !UI::IsKeyDown(UI::Key::RightShift);
}

CSystemFidsFolder@ TextureFolder(CGameManiaPlanet@ a,const string &in env) {
    auto cat=a.GlobalCatalog;
    if (cat is null) return null;
    for (uint i=0;i<cat.Chapters.Length;i++) {
        auto ch=cat.Chapters[i];
        if (ch is null || ch.CollectionFid is null) continue;
        auto pack=ch.CollectionFid;
        if (string(pack.FileName).ToLower()!=env.ToLower()+".collection.gbx") continue;
        auto parent=pack.ParentFolder;
        if (parent is null || parent.ParentFolder is null) return null;
        return Fids::GetFidsFolder(parent.ParentFolder,env+"/Media/Texture/Image");
    }
    return null;
}

// Learn only from the mounted environment after a real run has ended.
// Never interpret a saved name as a path or load anything outside this folder.
void RememberTextures(CGameManiaPlanet@ a,const string &in env) {
    auto folder=TextureFolder(a,env);
    if (folder is null) return;
    string names="";
    uint count=0;
    for (uint i=0;i<folder.Leaves.Length && i<2048 && count<256;i++) {
        auto fid=folder.Leaves[i];
        if (fid is null || fid.Nod is null || cast<CPlugFileDds>(fid.Nod) is null) continue;
        string name=string(fid.FileName);
        if (name.Length>180 || !name.ToLower().EndsWith(".dds") || name.Contains("\n") || name.Contains("\r")) continue;
        names+=name+"\n";
        count++;
    }
    if (count<8) return;
    IO::File file(TextureList(env),IO::FileMode::Write);
    file.Write(names);
    file.Close();
    textureStatus=env+" textures saved for next launch: "+count;
    DiagnosticLog("PitStop | texture profile "+env+" "+count);
}

void QueueTextures() {
    auto a=cast<CGameManiaPlanet>(GetApp());
    if (a is null || !CanQueueTexture(a)) return;
    string id=a.LoadedManiaTitle.TitleId;
    string env=textureEnv;
    uint generation=textureGeneration;
    if (env=="" || id!=textureTitle) return;
    try {
        string[] names;
        if (env=="Lagoon") names=lagoonTextures;
        else {
            string path=TextureList(env);
            if (IO::FileExists(path) && IO::FileSize(path)<=65536) {
                IO::File file(path,IO::FileMode::Read);
                for (uint i=0;i<256 && !file.EOF();i++) {
                    string name=file.ReadLine().Trim();
                    if (name.Length<=180 && name.ToLower().EndsWith(".dds")) names.InsertLast(name);
                }
                file.Close();
            }
            if (names.Length<8) {
                textureStatus="Play a "+env+" map and return to this menu to learn textures for next entry.";
                return;
            }
        }
        auto folder=TextureFolder(a,env);
        if (folder is null) { DiagnosticWarning("PitStop | texture folder unavailable"); return; }
        uint begin=Time::Now, count=0, total=0, peak=0;
        uint maxBytes=1152*1024*1024;
        // One request per menu frame. No updating game settings, waiting for
        // completion, holding bitmap references or starting a dummy map.
        for (uint i=0;i<folder.Leaves.Length && i<2048 && count<144;i++) {
            if (generation!=textureGeneration) return;
            if (!CanQueueTexture(a) || a.LoadedManiaTitle.TitleId!=id || Time::Now-begin>6000) break;
            auto fid=folder.Leaves[i];
            if (fid is null || fid.Nod !is null || fid.ByteSize==0 || fid.ByteSize>maxBytes-total ||
                names.Find(string(fid.FileName))<0) continue;
            uint before=Time::Now;
            Fids::Preload(fid);
            uint cost=Time::Now-before;
            if (cost>peak) peak=cost;
            total+=fid.ByteSize;
            count++;
            if (cost>=12) break;
            yield();
        }
        if (generation!=textureGeneration) return;
        textureStatus=env+" textures requested this visit: "+count;
        DiagnosticLog("PitStop | texture requests "+count+" MiB="+(total/1048576)+" peakMs="+peak+" elapsed="+(Time::Now-begin)+" env="+env);
    } catch { DiagnosticWarning("PitStop | texture preload stopped: "+getExceptionInfo()); }
}

bool sawTextureMap, skipTextureVisit;
void TextureUpdate(CGameManiaPlanet@ a,uint now) {
    if (!warmTextures || !hadTitle || a.LoadedManiaTitle is null || (stations && lastContext==16)) {
        if (textureTitle!="") {
            textureGeneration++;
            textureTitle=textureStatus=learnEnv=textureEnv="";
        }
        return;
    }
    if (racing && sawTextureMap && !loading) return;
    if (textureTitle!=a.LoadedManiaTitle.TitleId) {
        textureGeneration++;
        textureTitle=a.LoadedManiaTitle.TitleId;
        textureStatus=learnEnv="";
        textureEnv=MenuEnvironment(a.LoadedManiaTitle);
        textureMenuAt=0;
        sawTextureMap=textureDone=skipTextureVisit=false;
    }
    if (loading || racing || joined || a.Editor !is null) {
        textureDone=true;
        if (loading) sawTextureMap=false;
        if (!skipTextureVisit && racing && !loading && !joined && hasMap && a.Editor is null && !sawTextureMap) {
            sawTextureMap=true;
            learnEnv=KnownCollection(a.ManiaPlanetScriptAPI.CurrentMap.CollectionName);
        }
        return;
    }
    sawTextureMap=false;
    if (stations || !ready || lastContext!=15 || browser) { textureMenuAt=0; return; }
    if (UI::IsKeyDown(UI::Key::LeftShift) || UI::IsKeyDown(UI::Key::RightShift)) {
        textureDone=skipTextureVisit=true;
        learnEnv="";
        return;
    }
    if (learnEnv!="" && CanQueueTexture(a)) {
        try {
            RememberCollection(textureTitle,learnEnv);
            if (learnEnv!="Lagoon" && !IO::FileExists(TextureList(learnEnv))) RememberTextures(a,learnEnv);
        } catch { DiagnosticWarning("PitStop | texture profile unavailable"); }
        learnEnv="";
    }
    if (textureDone || textureEnv=="") return;
    if (textureMenuAt==0) textureMenuAt=now;
    // Requests during the initial burst of title I/O had little effect.
    // This timer never gates map launch or the user's inputs.
    if (now-textureMenuAt<1700 || !CanQueueTexture(a)) return;
    textureDone=true;
    startnew(CoroutineFunc(QueueTextures));
}
#endif
