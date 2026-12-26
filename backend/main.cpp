// AppLoad backend for locale-settings: runs the settings script
// (backend/locale-settings) for the frontend.
#include "appload.h"

#include <array>
#include <cstdio>
#include <iostream>
#include <string>

#include <limits.h>
#include <unistd.h>

namespace {

// Must match ui/main.qml
constexpr int MSG_STATUS = 1;   // frontend -> backend: the status, please
constexpr int MSG_ZONES = 2;    // the time zones to choose from
constexpr int MSG_TIMEZONE = 3; // set the time zone (a zone's name)
constexpr int MSG_KEYBOARD = 4; // set the keyboard layout (an InputLocale, or "auto")
constexpr int MSG_STATE = 100;  // backend -> frontend: the script's status JSON
constexpr int MSG_ERROR = 101;  // what went wrong
constexpr int MSG_ZONE_LIST = 102; // the zones, one per line
constexpr int MSG_DONE = 103;   // a setting was applied (what was set)

std::string scriptPath()
{
    std::array<char, PATH_MAX> exe {};
    const ssize_t n = readlink("/proc/self/exe", exe.data(), exe.size() - 1);
    std::string dir = n > 0 ? std::string(exe.data(), n) : std::string(".");
    dir = dir.substr(0, dir.rfind('/'));
    return dir + "/locale-settings";
}

// A value given to the script as one argument: only the characters zone
// names and locales use
bool safeArgument(const std::string &value)
{
    if (value.empty() || value.size() > 64) {
        return false;
    }
    for (const char c : value) {
        const bool ok = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')
            || c == '/' || c == '_' || c == '-' || c == '+';
        if (!ok) {
            return false;
        }
    }
    return value.find("..") == std::string::npos;
}

// The command's output (and its exit status)
std::string run(const std::string &command, int *status, bool withErrors = true)
{
    std::string output;
    FILE *pipe = popen((command + (withErrors ? " 2>&1" : " 2>/dev/null")).c_str(), "r");
    if (!pipe) {
        *status = -1;
        return "can't run " + command;
    }
    std::array<char, 4096> buffer {};
    size_t n;
    while ((n = fread(buffer.data(), 1, buffer.size(), pipe)) > 0) {
        output.append(buffer.data(), n);
    }
    *status = pclose(pipe);
    return output;
}

void sendStatus(appload::Connection &appload, const std::string &script)
{
    int status = 0;
    const std::string output = run(script + " status", &status, false);
    appload.send(status == 0 ? MSG_STATE : MSG_ERROR, output);
}

void set(appload::Connection &appload, const std::string &script, const char *what, const std::string &value)
{
    if (!safeArgument(value)) {
        appload.send(MSG_ERROR, "invalid value: " + value);
        return;
    }
    int status = 0;
    const std::string output = run(script + " " + what + " " + value, &status);
    if (status != 0) {
        appload.send(MSG_ERROR, output);
    } else {
        appload.send(MSG_DONE, what);
    }
    sendStatus(appload, script);
}

} // namespace

int main(int argc, char *argv[])
{
    if (argc < 2) {
        std::cerr << "Usage: " << argv[0] << " <appload socket path>" << std::endl;
        return 1;
    }
    appload::Connection appload;
    if (!appload.connect(argv[1])) {
        perror("connect");
        return 1;
    }
    const std::string script = scriptPath();

    appload::Message message;
    while (appload.receive(&message)) {
        switch (message.type) {
        case appload::MSG_TERMINATE:
            return 0;
        case appload::MSG_NEW_FRONTEND:
        case MSG_STATUS:
            sendStatus(appload, script);
            break;
        case MSG_ZONES: {
            int status = 0;
            const std::string output = run(script + " zones", &status, false);
            appload.send(status == 0 ? MSG_ZONE_LIST : MSG_ERROR, output);
            break;
        }
        case MSG_TIMEZONE:
            set(appload, script, "timezone", message.contents);
            break;
        case MSG_KEYBOARD:
            set(appload, script, "keyboard", message.contents);
            break;
        default:
            break;
        }
    }
    return 0;
}
