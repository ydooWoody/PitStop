#if TURBO
// Turbo's log header has whole seconds. Estimate the wall-clock boundary
// only between consecutive updates close enough to bracket it reliably.
int64 prevSecond, anchorSecond;
uint prevClockTick, anchorTick;
void AlignTurboClock(uint now) {
    if (anchorSecond!=0 && now-anchorTick<60000) return;
    int64 second=Time::Stamp;
    if (second==prevSecond+1 && now-prevClockTick<=40) {
        anchorSecond=second;
        anchorTick=now-(now-prevClockTick)/2;
    }
    prevSecond=second;
    prevClockTick=now;
}
#endif

void Timing(const string &in message) {
    if (!verboseConsoleDiagnostics) return;
#if TURBO
    uint delta=uint(Time::Now)-anchorTick;
    if (anchorSecond!=0 && delta<120000) {
        uint ms=delta%1000;
        string fraction=(ms<10 ? "00" : ms<100 ? "0" : "")+ms;
        print("["+Time::FormatString("%H:%M:%S",anchorSecond+delta/1000)+"."+fraction+"] PitStop | "+message);
        return;
    }
#endif
    print("PitStop | "+message);
}
