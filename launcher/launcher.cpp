// Yahya Drive portable launcher.
//
// The app (a Flutter build folder) is zipped and appended to this exe,
// followed by a trailer: 16 ASCII hex chars of version, the payload size as
// a little-endian uint64, then the 8-byte magic "YDPAYLD1". On start the
// payload is unpacked once per version into <exe folder>\runtime\<version>,
// and the app is started from there with YAHYA_DRIVE_HOME set to the exe
// folder, where it keeps all its data.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <shellapi.h>
#include <winsock2.h>
#include <ws2tcpip.h>

#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cwchar>
#include <string>
#include <vector>

namespace {

constexpr char kMagic[8] = {'Y', 'D', 'P', 'A', 'Y', 'L', 'D', '1'};
constexpr size_t kVersionLen = 16;
constexpr size_t kTrailerLen = kVersionLen + 8 + 8;
constexpr wchar_t kAppExe[] = L"YahyaDriveApp.exe";
constexpr wchar_t kTitle[] = L"Yahya Drive";

void Fail(const std::wstring& message) {
  MessageBoxW(nullptr, message.c_str(), kTitle, MB_ICONERROR | MB_OK);
}

std::wstring LastError() {
  wchar_t* text = nullptr;
  FormatMessageW(FORMAT_MESSAGE_ALLOCATE_BUFFER | FORMAT_MESSAGE_FROM_SYSTEM | FORMAT_MESSAGE_IGNORE_INSERTS,
                 nullptr, GetLastError(), 0, reinterpret_cast<wchar_t*>(&text), 0, nullptr);
  std::wstring out = text ? text : L"unknown error";
  if (text) LocalFree(text);
  return out;
}

std::wstring ModulePath() {
  std::vector<wchar_t> buf(MAX_PATH);
  for (;;) {
    DWORD n = GetModuleFileNameW(nullptr, buf.data(), static_cast<DWORD>(buf.size()));
    if (n < buf.size()) return std::wstring(buf.data(), n);
    buf.resize(buf.size() * 2);
  }
}

std::wstring DirName(const std::wstring& path) {
  size_t slash = path.find_last_of(L"\\/");
  return slash == std::wstring::npos ? L"." : path.substr(0, slash);
}

bool Exists(const std::wstring& path) { return GetFileAttributesW(path.c_str()) != INVALID_FILE_ATTRIBUTES; }

void RemoveTree(const std::wstring& dir) {
  // SHFileOperation wants a double-null-terminated list.
  std::wstring from = dir;
  from.push_back(L'\0');
  SHFILEOPSTRUCTW op{};
  op.wFunc = FO_DELETE;
  op.pFrom = from.c_str();
  op.fFlags = FOF_NO_UI;
  SHFileOperationW(&op);
}

struct Payload {
  uint64_t offset = 0;
  uint64_t size = 0;
  std::wstring version;
};

bool ReadPayload(HANDLE file, Payload* out) {
  LARGE_INTEGER total{};
  if (!GetFileSizeEx(file, &total) || static_cast<uint64_t>(total.QuadPart) < kTrailerLen) return false;
  LARGE_INTEGER pos{};
  pos.QuadPart = total.QuadPart - static_cast<LONGLONG>(kTrailerLen);
  if (!SetFilePointerEx(file, pos, nullptr, FILE_BEGIN)) return false;
  char trailer[kTrailerLen];
  DWORD read = 0;
  if (!ReadFile(file, trailer, kTrailerLen, &read, nullptr) || read != kTrailerLen) return false;
  if (std::memcmp(trailer + kVersionLen + 8, kMagic, sizeof(kMagic)) != 0) return false;
  uint64_t size = 0;
  std::memcpy(&size, trailer + kVersionLen, 8);
  if (size + kTrailerLen > static_cast<uint64_t>(total.QuadPart)) return false;
  for (size_t i = 0; i < kVersionLen; i++) {
    char c = trailer[i];
    bool hex = (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f');
    if (!hex) return false;
    out->version.push_back(static_cast<wchar_t>(c));
  }
  out->size = size;
  out->offset = static_cast<uint64_t>(total.QuadPart) - kTrailerLen - size;
  return true;
}

bool CopyRange(HANDLE from, uint64_t offset, uint64_t size, const std::wstring& to) {
  HANDLE out = CreateFileW(to.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (out == INVALID_HANDLE_VALUE) return false;
  LARGE_INTEGER pos{};
  pos.QuadPart = static_cast<LONGLONG>(offset);
  bool ok = SetFilePointerEx(from, pos, nullptr, FILE_BEGIN) != 0;
  std::vector<char> buf(4 << 20);
  while (ok && size > 0) {
    DWORD want = static_cast<DWORD>(size < buf.size() ? size : buf.size());
    DWORD got = 0, wrote = 0;
    ok = ReadFile(from, buf.data(), want, &got, nullptr) && got == want &&
         WriteFile(out, buf.data(), got, &wrote, nullptr) && wrote == got;
    size -= got;
  }
  CloseHandle(out);
  return ok;
}

DWORD RunHidden(std::wstring command, const std::wstring& cwd) {
  STARTUPINFOW si{};
  si.cb = sizeof(si);
  PROCESS_INFORMATION pi{};
  if (!CreateProcessW(nullptr, command.data(), nullptr, nullptr, FALSE, CREATE_NO_WINDOW, nullptr, cwd.c_str(), &si,
                      &pi)) {
    return static_cast<DWORD>(-1);
  }
  WaitForSingleObject(pi.hProcess, INFINITE);
  DWORD code = 1;
  GetExitCodeProcess(pi.hProcess, &code);
  CloseHandle(pi.hThread);
  CloseHandle(pi.hProcess);
  return code;
}

struct UnpackingNotice {
  HWND window = nullptr;
  HFONT font = nullptr;
};

// A small window saying the first start is unpacking, using the modern
// Windows UI font (Segoe UI) rather than the legacy bitmap SYSTEM_FONT.
UnpackingNotice ShowUnpacking() {
  UnpackingNotice notice;
  HDC screen = GetDC(nullptr);
  int dpi = screen ? GetDeviceCaps(screen, LOGPIXELSY) : 96;
  if (screen) ReleaseDC(nullptr, screen);
  int width = MulDiv(360, dpi, 96);
  int height = MulDiv(68, dpi, 96);

  HWND w = CreateWindowExW(WS_EX_TOOLWINDOW | WS_EX_TOPMOST, L"STATIC",
                           L"Preparing Yahya Drive...",
                           WS_POPUP | WS_BORDER | WS_VISIBLE | SS_CENTER | SS_CENTERIMAGE,
                           0, 0, width, height, nullptr, nullptr, GetModuleHandleW(nullptr), nullptr);
  if (!w) return notice;

  NONCLIENTMETRICSW ncm{};
  ncm.cbSize = sizeof(ncm);
  if (SystemParametersInfoW(SPI_GETNONCLIENTMETRICS, sizeof(ncm), &ncm, 0)) {
    ncm.lfMessageFont.lfHeight = -MulDiv(10, dpi, 72);
    notice.font = CreateFontIndirectW(&ncm.lfMessageFont);
    if (notice.font) {
      SendMessageW(w, WM_SETFONT, reinterpret_cast<WPARAM>(notice.font), TRUE);
    }
  }

  RECT area{};
  SystemParametersInfoW(SPI_GETWORKAREA, 0, &area, 0);
  SetWindowPos(w, HWND_TOPMOST, (area.left + area.right - width) / 2,
               (area.top + area.bottom - height) / 2, 0, 0, SWP_NOSIZE);
  UpdateWindow(w);
  notice.window = w;
  return notice;
}

bool Unpack(HANDLE self, const Payload& payload, const std::wstring& runtime, const std::wstring& target, bool quiet) {
  CreateDirectoryW(runtime.c_str(), nullptr);
  std::wstring staging = target + L".partial";
  std::wstring zip = runtime + L"\\payload-" + payload.version + L".zip";
  if (Exists(staging)) RemoveTree(staging);
  if (!CreateDirectoryW(staging.c_str(), nullptr)) {
    Fail(L"Couldn't create " + staging + L":\n" + LastError());
    return false;
  }
  UnpackingNotice note = quiet ? UnpackingNotice{} : ShowUnpacking();
  bool ok = CopyRange(self, payload.offset, payload.size, zip);
  if (!ok) {
    Fail(L"Couldn't write " + zip + L":\n" + LastError());
  } else {
    wchar_t system[MAX_PATH];
    GetSystemDirectoryW(system, MAX_PATH);
    std::wstring tar = std::wstring(system) + L"\\tar.exe";
    DWORD code = RunHidden(L"\"" + tar + L"\" -xf \"" + zip + L"\"", staging);
    ok = code == 0;
    if (!ok) Fail(L"Couldn't unpack the app (tar exit code " + std::to_wstring(static_cast<int>(code)) + L").");
  }
  DeleteFileW(zip.c_str());
  if (ok && !MoveFileExW(staging.c_str(), target.c_str(), 0)) {
    Fail(L"Couldn't move the app into " + target + L":\n" + LastError());
    ok = false;
  }
  if (!ok) RemoveTree(staging);
  if (note.window) DestroyWindow(note.window);
  if (note.font) DeleteObject(note.font);
  return ok;
}

// Older versions go once a new one is in place. One still running stays,
// since Windows won't delete its files, and goes on a later start.
void RemoveOldVersions(const std::wstring& runtime, const std::wstring& keep) {
  WIN32_FIND_DATAW fd;
  HANDLE find = FindFirstFileW((runtime + L"\\*").c_str(), &fd);
  if (find == INVALID_HANDLE_VALUE) return;
  do {
    std::wstring name = fd.cFileName;
    if (name == L"." || name == L".." || name == keep) continue;
    if (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) {
      std::wstring dir = runtime + L"\\" + name;
      if (!Exists(dir + L"\\" + kAppExe) || DeleteFileW((dir + L"\\" + kAppExe).c_str())) RemoveTree(dir);
    }
  } while (FindNextFileW(find, &fd));
  FindClose(find);
}

void WaitForPid(DWORD pid) {
  if (pid == 0) return;
  HANDLE proc = OpenProcess(SYNCHRONIZE, FALSE, pid);
  if (!proc) return;
  WaitForSingleObject(proc, 20000);
  CloseHandle(proc);
}

bool ParsePid(const wchar_t* text, DWORD* out) {
  if (!text || !*text) return false;
  wchar_t* end = nullptr;
  unsigned long value = std::wcstoul(text, &end, 10);
  if (end == text || *end != L'\0' || value == 0) return false;
  *out = static_cast<DWORD>(value);
  return true;
}

// Reads the port the running instance published for its loopback IPC. A
// second copy can wake it (and hand over Send to paths) without loading the
// Flutter engine at all.
bool ReadInstancePort(const std::wstring& home, int* port) {
  std::wstring path = home + L"\\data\\tdlib\\instance.port";
  HANDLE file = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE,
                            nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file == INVALID_HANDLE_VALUE) return false;
  char text[32] = {};
  DWORD read = 0;
  bool got = ReadFile(file, text, sizeof(text) - 1, &read, nullptr) && read > 0;
  CloseHandle(file);
  if (!got) return false;
  int parsed = std::atoi(text);
  if (parsed <= 0 || parsed > 65535) return false;
  *port = parsed;
  return true;
}

std::string JsonEscape(const std::wstring& value) {
  int bytes = WideCharToMultiByte(CP_UTF8, 0, value.data(), static_cast<int>(value.size()),
                                  nullptr, 0, nullptr, nullptr);
  if (bytes <= 0) return {};
  std::string utf8(static_cast<size_t>(bytes), '\0');
  WideCharToMultiByte(CP_UTF8, 0, value.data(), static_cast<int>(value.size()),
                      utf8.data(), bytes, nullptr, nullptr);
  std::string out;
  out.reserve(utf8.size() + 8);
  for (unsigned char c : utf8) {
    switch (c) {
      case '"': out += "\\\""; break;
      case '\\': out += "\\\\"; break;
      case '\n': out += "\\n"; break;
      case '\r': out += "\\r"; break;
      case '\t': out += "\\t"; break;
      default:
        if (c < 0x20) {
          char hex[7];
          std::snprintf(hex, sizeof(hex), "\\u%04x", c);
          out += hex;
        } else {
          out.push_back(static_cast<char>(c));
        }
    }
  }
  return out;
}

std::string WakeMessage(const std::vector<std::wstring>& args) {
  if (args.empty()) return "show\n";
  std::string json = "{\"action\":\"upload\",\"paths\":[";
  bool first = true;
  for (const auto& arg : args) {
    if (arg.empty()) continue;
    if (!first) json += ',';
    first = false;
    json += '\"' + JsonEscape(arg) + '\"';
  }
  json += "]}\n";
  return json;
}

// Wakes the instance already running in the tray. Returns false when no
// instance answers, so the caller starts a new one as usual.
bool TryWakeHolder(const std::wstring& home, const std::vector<std::wstring>& args) {
  int port = 0;
  if (!ReadInstancePort(home, &port)) return false;

  WSADATA wsa{};
  if (WSAStartup(MAKEWORD(2, 2), &wsa) != 0) return false;
  bool woke = false;
  SOCKET socket_fd = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
  if (socket_fd != INVALID_SOCKET) {
    sockaddr_in address{};
    address.sin_family = AF_INET;
    address.sin_port = htons(static_cast<u_short>(port));
    inet_pton(AF_INET, "127.0.0.1", &address.sin_addr);
    if (connect(socket_fd, reinterpret_cast<sockaddr*>(&address), sizeof(address)) == 0) {
      std::string message = WakeMessage(args);
      int sent = send(socket_fd, message.data(), static_cast<int>(message.size()), 0);
      woke = sent == static_cast<int>(message.size());
    }
    closesocket(socket_fd);
  }
  WSACleanup();
  return woke;
}

// Quotes an argument for CreateProcessW so spaces, quotes, and trailing
// backslashes (such as drive roots from Windows Send to) survive intact.
std::wstring QuoteCommandLineArg(const std::wstring& arg) {
  std::wstring out = L"\"";
  size_t backslashes = 0;
  for (wchar_t c : arg) {
    if (c == L'\\') {
      backslashes++;
    } else if (c == L'"') {
      out.append(backslashes * 2 + 1, L'\\');
      out.push_back(L'"');
      backslashes = 0;
    } else {
      out.append(backslashes, L'\\');
      out.push_back(c);
      backslashes = 0;
    }
  }
  out.append(backslashes * 2, L'\\');
  out.push_back(L'"');
  return out;
}

}  // namespace

int APIENTRY wWinMain(HINSTANCE, HINSTANCE, wchar_t*, int) {
  const std::wstring self = ModulePath();
  const std::wstring home = DirName(self);
  const std::wstring runtime = home + L"\\runtime";

  int argc = 0;
  wchar_t** argv = CommandLineToArgvW(GetCommandLineW(), &argc);
  bool hidden = false;
  DWORD waitPid = 0;
  std::vector<std::wstring> passArgs;
  for (int i = 1; argv && i < argc; i++) {
    if (std::wcscmp(argv[i], L"--wait-pid") == 0 && i + 1 < argc) {
      ParsePid(argv[++i], &waitPid);
      continue;
    }
    if (std::wcscmp(argv[i], L"--hidden") == 0) hidden = true;
    passArgs.emplace_back(argv[i]);
  }
  if (argv) LocalFree(argv);

  // An app already in the tray wakes instantly: no payload unpack, no
  // Flutter engine. A hidden start or an in-app update must still launch a
  // fresh copy, so they never take this path.
  if (!hidden && waitPid == 0 && TryWakeHolder(home, passArgs)) return 0;

  // When started by an in-app update, wait for the old app process to finish
  // flushing TDLib and unmounting WebDAV before cleaning up and launching.
  if (waitPid != 0) WaitForPid(waitPid);
  DeleteFileW((self + L".old").c_str());
  DeleteFileW((self + L".new").c_str());

  HANDLE file = CreateFileW(self.c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING, 0, nullptr);
  if (file == INVALID_HANDLE_VALUE) {
    Fail(L"Couldn't read " + self + L":\n" + LastError());
    return 1;
  }
  Payload payload;
  if (!ReadPayload(file, &payload)) {
    CloseHandle(file);
    Fail(L"This copy of Yahya Drive is damaged: the app inside it is missing.");
    return 1;
  }
  const std::wstring target = runtime + L"\\" + payload.version;
  const std::wstring app = target + L"\\" + kAppExe;

  // Two launchers started at once unpack only once.
  HANDLE mutex = CreateMutexW(nullptr, FALSE, L"Local\\YahyaDriveLauncher");
  if (mutex) WaitForSingleObject(mutex, INFINITE);
  bool ready = Exists(app) || Unpack(file, payload, runtime, target, hidden);
  if (ready) RemoveOldVersions(runtime, payload.version);
  if (mutex) {
    ReleaseMutex(mutex);
    CloseHandle(mutex);
  }
  CloseHandle(file);
  if (!ready) return 1;

  SetEnvironmentVariableW(L"YAHYA_DRIVE_HOME", home.c_str());
  SetEnvironmentVariableW(L"YAHYA_DRIVE_LAUNCHER", self.c_str());

  // Pass the launcher's own arguments (--hidden, Windows Send to paths, etc.) on.
  std::wstring command = QuoteCommandLineArg(app);
  for (const auto& arg : passArgs) {
    command += L" ";
    command += QuoteCommandLineArg(arg);
  }

  STARTUPINFOW si{};
  si.cb = sizeof(si);
  PROCESS_INFORMATION pi{};
  if (!CreateProcessW(app.c_str(), command.data(), nullptr, nullptr, FALSE, 0, nullptr, target.c_str(), &si, &pi)) {
    Fail(L"Couldn't start " + app + L":\n" + LastError());
    return 1;
  }
  if (!hidden) AllowSetForegroundWindow(pi.dwProcessId);
  CloseHandle(pi.hThread);
  CloseHandle(pi.hProcess);
  return 0;
}
