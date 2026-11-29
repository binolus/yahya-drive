#ifndef RUNNER_DRAG_OUT_H_
#define RUNNER_DRAG_OUT_H_

#include <windows.h>

#include <cstdint>
#include <string>
#include <vector>

struct VirtualDragItem {
  std::wstring name;       // Relative path with '\' separators (e.g. "Folder\Report.pdf")
  bool is_dir = false;
  uint64_t size = 0;
  uint64_t modified_ms = 0;
  std::wstring url;        // Loopback StreamServer URL (empty for dirs or local files)
  std::wstring local_path; // Optional existing local file path (offline cache)
};

// Runs a native Win32 OLE drag-out operation (CFSTR_FILEDESCRIPTORW +
// CFSTR_FILECONTENTS with async Explorer copy support).
// Returns "copied", "cancelled", or "error".
std::string StartVirtualFileDrag(HWND hwnd,
                                 const std::vector<VirtualDragItem>& items);

#endif  // RUNNER_DRAG_OUT_H_
