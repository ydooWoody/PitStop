// Only count a transition while the game is changing state. Time spent
// choosing a station or browsing a server list is not a loading interval.
uint loadGap,loadGapTotal,loadCount,slowCount;
string[] slowRows;
void LongEvent(const string &in name,uint elapsed,uint worstGap) {
    if (elapsed<2000) return;
    string row=name+"  "+elapsed+" ms  |  longest update gap "+worstGap+" ms";
    if (slowRows.Length>=10) slowRows.RemoveAt(0);
    slowRows.InsertLast(row);
    slowCount++;
    Timing("long "+row);
}

#if MP4
uint enteringAt,enteringGap,joinAt,joinGap;
bool joiningChannel;
uint swapAt,swapGap,swapPending,swapPoll,swapPeak,swapLast;
bool atStationWithTitle;
// Returning to the station card leaves the old title mounted. Start timing
// only when the engine leaves that card, excluding any time spent browsing.
void TitleSwap(CGameManiaPlanet@ a,uint now,uint gap,int ctx,bool title,bool play,bool load,bool menu) {
    if (ctx==1 && menu && title && !play && !load) {
        atStationWithTitle=true;
        swapAt=0;
        return;
    }
    if (atStationWithTitle && ctx==16 && !play && !load) {
        swapAt=now;
        swapGap=swapPending=swapPeak=swapLast=0;
    }
    atStationWithTitle=false;
    if (swapAt==0) return;
    if (play || load || ctx==1 || ctx==13 || browser || a.Editor !is null || now-swapAt>60000) {
        swapAt=0;
        return;
    }
    if (now!=swapAt && gap>swapGap) swapGap=gap;
    if (ctx==15 && title && !menu) {
        LongEvent("Station switch to title menu",now-swapAt,swapGap);
        DiagnosticLog("PitStop | switch elapsed="+(now-swapAt)+" pending="+swapPeak);
        swapAt=0;
        return;
    }
    if (now-swapPoll<100) return;
    swapPoll=now;
    try {
        if (now-swapLast>300 || !RequestPending(a)) swapPending=0;
        else {
            if (swapPending==0) swapPending=now;
            if (now-swapPending>swapPeak) swapPeak=now-swapPending;
        }
        swapLast=now;
    } catch { swapPending=0; }
}
void TransitionTimes(uint now,uint gap,int ctx,bool title,bool play,bool load,bool channels) {
    if (!hadTitle && title && enteringAt==0) {
        enteringAt=now;
        enteringGap=0;
    }
    if (enteringAt!=0) {
        if (gap>enteringGap && enteringAt!=now) enteringGap=gap;
        if (!title || play || load || ctx==15 || ctx==2 || ctx==13 || now-enteringAt>90000) {
            if (title && now-enteringAt<=90000) LongEvent("Title initialization",now-enteringAt,enteringGap);
            enteringAt=0;
        }
    }
    if (ctx==13 && !play && !load && joinAt==0) {
        joinAt=now;
        joinGap=0;
        joiningChannel=channels;
    }
    if (joinAt!=0) {
        if (gap>joinGap && joinAt!=now) joinGap=gap;
        if (load || play || ctx!=13 || now-joinAt>90000) {
            if ((load || play) && now-joinAt<=90000)
                LongEvent(joiningChannel ? "Channel before map" : "Multiplayer before map",now-joinAt,joinGap);
            joinAt=0;
        }
    }
}
#endif

void LoadTimes(uint now,bool load,bool multi) {
    uint gap=lastTick==0 ? 0 : now-lastTick;
    if (load && !loading) { loadGap=0; loadGapTotal=0; }
    if (loading) {
        if (gap>loadGap) loadGap=gap;
        if (gap>=1000) loadGapTotal+=gap;
        if (!load) {
            uint elapsed=now-loadStarted;
            loadCount++;
            LongEvent(multi ? "Online map" : "Local map",elapsed,loadGap);
            if (elapsed>=1000)
                DiagnosticLog("PitStop | map total="+elapsed+" gaps1s="+loadGapTotal+" remaining="+(elapsed-loadGapTotal)+" reduced="+reduced);
        }
    } else if (gap>=1000) LongEvent(phase+" update gap",gap,gap);
}

void LongPanel() {
    if (!UI::TreeNode("Delays of two seconds or more")) return;
#if MP4
    if (longestPending>2000) UI::Text("Startup with pending master server requests, longest stretch  "+longestPending+" ms");
#endif
    UI::Text(loadCount+" load screens  |  "+slowCount+" long events");
    UI::TextWrapped("A freeze may be part of a longer transition. Times can overlap.");
    for (int i=int(slowRows.Length)-1;i>=0;i--) UI::Text(slowRows[i]);
    UI::TreePop();
}
