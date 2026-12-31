// Keep telemetry and user-visible panels running regardless of logging level.
// Console profiling is optional; actual problems are reported at all levels.
[Setting category="Diagnostics" name="Verbose console diagnostics" description="Write timing, frame pacing, callback gaps, and routine refresh details to the Openplanet log. Leave off for normal play; dashboard counters and error warnings remain active."]
bool verboseConsoleDiagnostics = false;

void DiagnosticLog(const string &in message) {
    if (!verboseConsoleDiagnostics) return;
    print(message);
}

void DiagnosticWarning(const string &in message) {
    warn(message);
}
