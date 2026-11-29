#include "flutter_window.h"

#include <shellapi.h>

#include <optional>
#include <string>
#include <vector>

#include <flutter/standard_method_codec.h>

#include "drag_out.h"
#include "flutter/generated_plugin_registrant.h"
#include "utils.h"

namespace {

flutter::EncodableList ReadClipboardFiles(HWND hwnd) {
  flutter::EncodableList paths;
  if (!IsClipboardFormatAvailable(CF_HDROP)) {
    return paths;
  }
  if (!OpenClipboard(hwnd)) {
    return paths;
  }
  HANDLE data = GetClipboardData(CF_HDROP);
  if (data) {
    HDROP drop = static_cast<HDROP>(data);
    UINT count = DragQueryFileW(drop, 0xFFFFFFFF, nullptr, 0);
    for (UINT i = 0; i < count; ++i) {
      UINT len = DragQueryFileW(drop, i, nullptr, 0);
      if (len == 0) continue;
      std::wstring wide(len + 1, L'\0');
      if (DragQueryFileW(drop, i, wide.data(), len + 1) > 0) {
        std::string utf8 = Utf8FromUtf16(wide.c_str());
        if (!utf8.empty()) {
          paths.emplace_back(utf8);
        }
      }
    }
  }
  CloseClipboard();
  return paths;
}

std::wstring Utf16FromUtf8(const std::string& utf8) {
  if (utf8.empty()) return {};
  int needed = MultiByteToWideChar(CP_UTF8, 0, utf8.data(),
                                   static_cast<int>(utf8.size()), nullptr, 0);
  if (needed <= 0) return {};
  std::wstring wide(static_cast<size_t>(needed), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()),
                      wide.data(), needed);
  return wide;
}

std::vector<VirtualDragItem> ParseDragItems(
    const flutter::EncodableValue* args) {
  std::vector<VirtualDragItem> items;
  if (!args) return items;
  const auto* list = std::get_if<flutter::EncodableList>(args);
  if (!list) return items;
  for (const auto& entry : *list) {
    const auto* map = std::get_if<flutter::EncodableMap>(&entry);
    if (!map) continue;
    VirtualDragItem item;
    for (const auto& [k, v] : *map) {
      const auto* key = std::get_if<std::string>(&k);
      if (!key) continue;
      if (*key == "name") {
        if (const auto* s = std::get_if<std::string>(&v)) {
          item.name = Utf16FromUtf8(*s);
        }
      } else if (*key == "isDir") {
        if (const auto* b = std::get_if<bool>(&v)) item.is_dir = *b;
      } else if (*key == "size") {
        if (const auto* n = std::get_if<int64_t>(&v)) {
          item.size = *n > 0 ? static_cast<uint64_t>(*n) : 0;
        } else if (const auto* n32 = std::get_if<int32_t>(&v)) {
          item.size = *n32 > 0 ? static_cast<uint64_t>(*n32) : 0;
        }
      } else if (*key == "modifiedMs") {
        if (const auto* n = std::get_if<int64_t>(&v)) {
          item.modified_ms = *n > 0 ? static_cast<uint64_t>(*n) : 0;
        } else if (const auto* n32 = std::get_if<int32_t>(&v)) {
          item.modified_ms = *n32 > 0 ? static_cast<uint64_t>(*n32) : 0;
        }
      } else if (*key == "url") {
        if (const auto* s = std::get_if<std::string>(&v)) {
          item.url = Utf16FromUtf8(*s);
        }
      } else if (*key == "localPath") {
        if (const auto* s = std::get_if<std::string>(&v)) {
          item.local_path = Utf16FromUtf8(*s);
        }
      }
    }
    if (!item.name.empty()) items.push_back(std::move(item));
  }
  return items;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  clipboard_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "telegrive/clipboard",
          &flutter::StandardMethodCodec::GetInstance());
  clipboard_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "files") {
          result->Success(
              flutter::EncodableValue(ReadClipboardFiles(GetHandle())));
        } else {
          result->NotImplemented();
        }
      });
  drag_out_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "telegrive/drag_out",
          &flutter::StandardMethodCodec::GetInstance());
  drag_out_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "startDrag") {
          auto items = ParseDragItems(call.arguments());
          std::string outcome = StartVirtualFileDrag(GetHandle(), items);
          result->Success(flutter::EncodableValue(outcome));
        } else {
          result->NotImplemented();
        }
      });
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  // Visibility is controlled by DesktopWindow.open via window_manager so
  // --hidden startups (Open at login) stay in the system tray without flashing
  // a window on the first frame.

  return true;
}

void FlutterWindow::OnDestroy() {
  drag_out_channel_ = nullptr;
  clipboard_channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
