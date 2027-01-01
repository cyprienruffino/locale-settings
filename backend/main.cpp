// AppLoad backend for locale-settings: runs the settings script
// (backend/locale-settings) for the frontend.
#include "appload.h"

#include <array>
#include <cstdio>
#include <iostream>
#include <cerrno>
#include <cstring>
#include <string>
#include <vector>

#include <fcntl.h>
#include <limits.h>
#include <sys/wait.h>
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

// The script's output, run with these arguments, without a shell; status:
// its exit status, or -1 if it couldn't run or was killed
std::string run(const std::string &script, std::vector<std::string> args, int *status,
    bool withErrors = true)
{
    *status = -1;
    int fds[2];
    if (pipe2(fds, O_CLOEXEC) != 0) {
        return std::string("can't run the script: ") + strerror(errno);
    }
    args.insert(args.begin(), script);
    std::vector<char *> argv;
    for (auto &arg : args) {
        argv.push_back(arg.data());
    }
    argv.push_back(nullptr);

    const pid_t pid = fork();
    if (pid == 0) {
        dup2(fds[1], STDOUT_FILENO);
        const int err = withErrors ? fds[1] : open("/dev/null", O_WRONLY);
        if (err >= 0) {
            dup2(err, STDERR_FILENO);
        }
        execv(script.c_str(), argv.data());
        _exit(127);
    }
    close(fds[1]);
    if (pid < 0) {
        close(fds[0]);
        return std::string("can't run the script: ") + strerror(errno);
    }
    std::string output;
    std::array<char, 4096> buffer {};
    ssize_t n;
    while ((n = read(fds[0], buffer.data(), buffer.size())) != 0) {
        if (n < 0) {
            if (errno == EINTR) {
                continue;
            }
            break;
        }
        output.append(buffer.data(), n);
    }
    close(fds[0]);
    int wstatus = 0;
    while (waitpid(pid, &wstatus, 0) < 0) {
        if (errno != EINTR) {
            return output;
        }
    }
    if (WIFEXITED(wstatus)) {
        *status = WEXITSTATUS(wstatus);
        if (*status == 127 && output.empty()) {
            output = "can't run " + script;
        }
    } else if (WIFSIGNALED(wstatus)) {
        output += "\nthe script was killed (signal " + std::to_string(WTERMSIG(wstatus)) + ")";
    }
    return output;
}

void sendStatus(appload::Connection &appload, const std::string &script)
{
    int status = 0;
    const std::string output = run(script, { "status" }, &status, false);
    appload.send(status == 0 ? MSG_STATE : MSG_ERROR, output);
}

void set(appload::Connection &appload, const std::string &script, const char *what, const std::string &value)
{
    if (!safeArgument(value)) {
        appload.send(MSG_ERROR, "invalid value: " + value);
        return;
    }
    int status = 0;
    const std::string output = run(script, { what, value }, &status);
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
            const std::string output = run(script, { "zones" }, &status, false);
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
