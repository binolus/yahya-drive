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

#include <cstdint>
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

// A small window saying the first start is unpacking, so a slow disk
// doesn't look like nothing happened.
HWND ShowUnpacking() {
  HWND w = CreateWindowExW(WS_EX_TOOLWINDOW | WS_EX_TOPMOST, L"STATIC", L"Yahya Drive: preparing first start...",
                           WS_POPUP | WS_BORDER | WS_VISIBLE | SS_CENTER | SS_CENTERIMAGE, 0, 0, 360, 70, nullptr,
                           nullptr, GetModuleHandleW(nullptr), nullptr);
  if (!w) return nullptr;
  RECT area{};
  SystemParametersInfoW(SPI_GETWORKAREA, 0, &area, 0);
  SetWindowPos(w, HWND_TOPMOST, (area.left + area.right - 360) / 2, (area.top + area.bottom - 70) / 2, 0, 0,
               SWP_NOSIZE);
  UpdateWindow(w);
  return w;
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
  HWND note = quiet ? nullptr : ShowUnpacking();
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
  if (note) DestroyWindow(note);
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
