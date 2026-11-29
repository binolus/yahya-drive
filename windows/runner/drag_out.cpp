#include "drag_out.h"

#include <ole2.h>
#include <shlobj.h>
#include <shlwapi.h>
#include <winhttp.h>

#include <algorithm>
#include <atomic>
#include <cstring>
#include <mutex>
#include <thread>
#include <utility>
#include <vector>

namespace {

FILETIME UnixMsToFileTime(uint64_t ms) {
  constexpr uint64_t kEpochDiff100Ns = 116444736000000000ULL;
  uint64_t ticks = ms * 10000ULL + kEpochDiff100Ns;
  FILETIME ft{};
  ft.dwLowDateTime = static_cast<DWORD>(ticks & 0xFFFFFFFFULL);
  ft.dwHighDateTime = static_cast<DWORD>(ticks >> 32);
  return ft;
}

bool FormatEtcMatches(const FORMATETC& a, const FORMATETC& b) {
  return a.cfFormat == b.cfFormat && a.dwAspect == b.dwAspect &&
         (a.lindex == b.lindex || a.lindex == -1 || b.lindex == -1) &&
         ((a.tymed & b.tymed) != 0);
}

// Runs a blocking operation on a background thread while pumping Win32
// messages if invoked on the UI thread, preventing deadlocks when a
// synchronous drop target reads from our Dart StreamServer on the UI thread.
template <typename Fn>
auto RunWithoutBlockingUi(DWORD ui_thread_id, Fn&& fn) -> decltype(fn()) {
  if (GetCurrentThreadId() != ui_thread_id) {
    return fn();
  }
  using ResultT = decltype(fn());
  ResultT result{};
  HANDLE done = CreateEventW(nullptr, TRUE, FALSE, nullptr);
  std::thread worker([&]() {
    result = fn();
    if (done) SetEvent(done);
  });
  if (done) {
    while (true) {
      DWORD wait = MsgWaitForMultipleObjects(1, &done, FALSE, 25, QS_ALLINPUT);
      if (wait == WAIT_OBJECT_0) break;
      MSG msg{};
      while (PeekMessageW(&msg, nullptr, 0, 0, PM_REMOVE)) {
        TranslateMessage(&msg);
        DispatchMessageW(&msg);
      }
    }
    CloseHandle(done);
  }
  worker.join();
  return result;
}

// Lazily streams a single remote file from Yahya Drive's loopback StreamServer
// via WinHTTP so Windows File Explorer copies it with its native progress UI.
class WinHttpFileStream final : public IStream {
 public:
  WinHttpFileStream(VirtualDragItem item, DWORD ui_thread_id)
      : item_(std::move(item)), ui_thread_id_(ui_thread_id) {}

  ~WinHttpFileStream() { CloseHandles(); }

  // IUnknown
  STDMETHODIMP QueryInterface(REFIID riid, void** ppv) override {
    if (!ppv) return E_POINTER;
    if (riid == IID_IUnknown || riid == IID_ISequentialStream ||
        riid == IID_IStream) {
      *ppv = static_cast<IStream*>(this);
      AddRef();
      return S_OK;
    }
    *ppv = nullptr;
    return E_NOINTERFACE;
  }

  STDMETHODIMP_(ULONG) AddRef() override { return ++ref_count_; }

  STDMETHODIMP_(ULONG) Release() override {
    ULONG count = --ref_count_;
    if (count == 0) delete this;
    return count;
  }

  // ISequentialStream
  STDMETHODIMP Read(void* pv, ULONG cb, ULONG* pcbRead) override {
    if (!pv) return STG_E_INVALIDPOINTER;
    if (pcbRead) *pcbRead = 0;
    if (cb == 0) return S_OK;

    return RunWithoutBlockingUi(ui_thread_id_, [&]() -> HRESULT {
      if (!EnsureOpen()) return E_FAIL;
      if (eof_) return S_FALSE;

      DWORD total_read = 0;
      auto* dst = static_cast<BYTE*>(pv);
      while (total_read < cb) {
        DWORD got = 0;
        if (!WinHttpReadData(request_, dst + total_read, cb - total_read,
                             &got)) {
          return HRESULT_FROM_WIN32(GetLastError());
        }
        if (got == 0) {
          eof_ = true;
          break;
        }
        total_read += got;
        position_ += got;
      }
      if (pcbRead) *pcbRead = total_read;
      return total_read < cb ? S_FALSE : S_OK;
    });
  }

  STDMETHODIMP Write(const void*, ULONG, ULONG*) override {
    return STG_E_ACCESSDENIED;
  }

  // IStream
  STDMETHODIMP Seek(LARGE_INTEGER dlibMove, DWORD dwOrigin,
                    ULARGE_INTEGER* plibNewPosition) override {
    int64_t target = 0;
    switch (dwOrigin) {
      case STREAM_SEEK_SET:
        target = dlibMove.QuadPart;
        break;
      case STREAM_SEEK_CUR:
        target = static_cast<int64_t>(position_) + dlibMove.QuadPart;
        break;
      case STREAM_SEEK_END:
        target = static_cast<int64_t>(item_.size) + dlibMove.QuadPart;
        break;
      default:
        return STG_E_INVALIDFUNCTION;
    }
    if (target < 0) return STG_E_INVALIDFUNCTION;
    uint64_t utarget = static_cast<uint64_t>(target);
    if (utarget == position_) {
      if (plibNewPosition) plibNewPosition->QuadPart = position_;
      return S_OK;
    }
    if (utarget == 0) {
      CloseHandles();
      position_ = 0;
      eof_ = false;
      if (plibNewPosition) plibNewPosition->QuadPart = 0;
      return S_OK;
    }
    if (utarget == item_.size && !request_) {
      if (plibNewPosition) plibNewPosition->QuadPart = item_.size;
      return S_OK;
    }
    return E_NOTIMPL;
  }

  STDMETHODIMP SetSize(ULARGE_INTEGER) override { return E_NOTIMPL; }

  STDMETHODIMP CopyTo(IStream* pstm, ULARGE_INTEGER cb, ULARGE_INTEGER* pcbRead,
                      ULARGE_INTEGER* pcbWritten) override {
    if (!pstm) return STG_E_INVALIDPOINTER;
    uint64_t left = cb.QuadPart;
    uint64_t total_read = 0;
    uint64_t total_written = 0;
    std::vector<BYTE> buf(64 * 1024);
    while (left > 0) {
      ULONG want = static_cast<ULONG>(
          std::min<uint64_t>(left, static_cast<uint64_t>(buf.size())));
      ULONG got = 0;
      HRESULT hr = Read(buf.data(), want, &got);
      if (FAILED(hr)) return hr;
      if (got == 0) break;
      total_read += got;
      left -= got;
      ULONG wrote = 0;
      hr = pstm->Write(buf.data(), got, &wrote);
      if (FAILED(hr)) return hr;
      total_written += wrote;
      if (hr == S_FALSE) break;
    }
    if (pcbRead) pcbRead->QuadPart = total_read;
    if (pcbWritten) pcbWritten->QuadPart = total_written;
    return S_OK;
  }

  STDMETHODIMP Commit(DWORD) override { return S_OK; }
  STDMETHODIMP Revert() override { return E_NOTIMPL; }
  STDMETHODIMP LockRegion(ULARGE_INTEGER, ULARGE_INTEGER, DWORD) override {
    return E_NOTIMPL;
  }
  STDMETHODIMP UnlockRegion(ULARGE_INTEGER, ULARGE_INTEGER, DWORD) override {
    return E_NOTIMPL;
  }

  STDMETHODIMP Stat(STATSTG* pstatstg, DWORD grfStatFlag) override {
    if (!pstatstg) return STG_E_INVALIDPOINTER;
    ZeroMemory(pstatstg, sizeof(STATSTG));
    pstatstg->type = STGTY_STREAM;
    pstatstg->cbSize.QuadPart = item_.size;
    pstatstg->mtime = UnixMsToFileTime(item_.modified_ms);
    pstatstg->ctime = pstatstg->mtime;
    pstatstg->atime = pstatstg->mtime;
    pstatstg->grfMode = STGM_READ | STGM_SHARE_DENY_WRITE;
    if (!(grfStatFlag & STATFLAG_NONAME)) {
      const std::wstring& leaf = LeafName(item_.name);
      size_t bytes = (leaf.size() + 1) * sizeof(wchar_t);
      auto* copy = static_cast<wchar_t*>(CoTaskMemAlloc(bytes));
      if (!copy) return E_OUTOFMEMORY;
      std::memcpy(copy, leaf.c_str(), bytes);
      pstatstg->pwcsName = copy;
    }
    return S_OK;
  }

  STDMETHODIMP Clone(IStream** ppstm) override {
    if (!ppstm) return E_POINTER;
    *ppstm = new WinHttpFileStream(item_, ui_thread_id_);
    return S_OK;
  }

 private:
  static std::wstring LeafName(const std::wstring& path) {
    size_t pos = path.find_last_of(L"\\/");
    return pos == std::wstring::npos ? path : path.substr(pos + 1);
  }

  bool EnsureOpen() {
    if (request_) return true;
    if (item_.url.empty()) return false;

    URL_COMPONENTS uc{};
    uc.dwStructSize = sizeof(uc);
    wchar_t host[256] = {};
    wchar_t path[2048] = {};
    uc.lpszHostName = host;
    uc.dwHostNameLength = static_cast<DWORD>(std::size(host));
    uc.lpszUrlPath = path;
    uc.dwUrlPathLength = static_cast<DWORD>(std::size(path));
    if (!WinHttpCrackUrl(item_.url.c_str(), 0, 0, &uc)) return false;

    session_ = WinHttpOpen(L"YahyaDrive/1.2", WINHTTP_ACCESS_TYPE_NO_PROXY,
                           WINHTTP_NO_PROXY_NAME, WINHTTP_NO_PROXY_BYPASS, 0);
    if (!session_) return false;
    // Generous read timeout because TDLib may be streaming a large file.
    WinHttpSetTimeouts(session_, 10000, 10000, 30000, 120000);

    connect_ = WinHttpConnect(session_, host, uc.nPort, 0);
    if (!connect_) {
      CloseHandles();
      return false;
    }
    DWORD flags = (uc.nScheme == INTERNET_SCHEME_HTTPS) ? WINHTTP_FLAG_SECURE : 0;
    request_ = WinHttpOpenRequest(connect_, L"GET", path, nullptr,
                                  WINHTTP_NO_REFERER,
                                  WINHTTP_DEFAULT_ACCEPT_TYPES, flags);
    if (!request_) {
      CloseHandles();
      return false;
    }
    if (!WinHttpSendRequest(request_, WINHTTP_NO_ADDITIONAL_HEADERS, 0,
                            WINHTTP_NO_REQUEST_DATA, 0, 0, 0) ||
        !WinHttpReceiveResponse(request_, nullptr)) {
      CloseHandles();
      return false;
    }
    DWORD status = 0;
    DWORD status_len = sizeof(status);
    if (!WinHttpQueryHeaders(
            request_, WINHTTP_QUERY_STATUS_CODE | WINHTTP_QUERY_FLAG_NUMBER,
            WINHTTP_HEADER_NAME_BY_INDEX, &status, &status_len,
            WINHTTP_NO_HEADER_INDEX) ||
        status >= 400) {
      CloseHandles();
      return false;
    }
    return true;
  }

  void CloseHandles() {
    if (request_) {
      WinHttpCloseHandle(request_);
      request_ = nullptr;
    }
    if (connect_) {
      WinHttpCloseHandle(connect_);
      connect_ = nullptr;
    }
    if (session_) {
      WinHttpCloseHandle(session_);
      session_ = nullptr;
    }
  }

  std::atomic<ULONG> ref_count_{1};
  VirtualDragItem item_;
  DWORD ui_thread_id_;
  HINTERNET session_ = nullptr;
  HINTERNET connect_ = nullptr;
  HINTERNET request_ = nullptr;
  uint64_t position_ = 0;
  bool eof_ = false;
};

struct StoredEntry {
  FORMATETC format{};
  STGMEDIUM medium{};
};

// OLE IDataObject + IDataObjectAsyncCapability exposing Yahya Drive files and
// folders to File Explorer as virtual files streamed on demand.
class VirtualFileDataObject final : public IDataObject,
                                    public IDataObjectAsyncCapability {
 public:
  VirtualFileDataObject(std::vector<VirtualDragItem> items, DWORD ui_thread_id)
      : items_(std::move(items)),
        ui_thread_id_(ui_thread_id),
        cf_descriptor_(static_cast<CLIPFORMAT>(
            RegisterClipboardFormatW(CFSTR_FILEDESCRIPTORW))),
        cf_contents_(static_cast<CLIPFORMAT>(
            RegisterClipboardFormatW(CFSTR_FILECONTENTS))),
        cf_preferred_effect_(static_cast<CLIPFORMAT>(
            RegisterClipboardFormatW(CFSTR_PREFERREDDROPEFFECT))) {}

  ~VirtualFileDataObject() {
    for (auto& entry : stored_) {
      ReleaseStgMedium(&entry.medium);
    }
  }

  // IUnknown
  STDMETHODIMP QueryInterface(REFIID riid, void** ppv) override {
    if (!ppv) return E_POINTER;
    if (riid == IID_IUnknown || riid == IID_IDataObject) {
      *ppv = static_cast<IDataObject*>(this);
      AddRef();
      return S_OK;
    }
    if (riid == IID_IDataObjectAsyncCapability) {
      *ppv = static_cast<IDataObjectAsyncCapability*>(this);
      AddRef();
      return S_OK;
    }
    *ppv = nullptr;
    return E_NOINTERFACE;
  }

  STDMETHODIMP_(ULONG) AddRef() override { return ++ref_count_; }

  STDMETHODIMP_(ULONG) Release() override {
    ULONG count = --ref_count_;
    if (count == 0) delete this;
    return count;
  }

  // IDataObject
  STDMETHODIMP GetData(FORMATETC* pfe, STGMEDIUM* pmed) override {
    if (!pfe || !pmed) return E_POINTER;
    ZeroMemory(pmed, sizeof(STGMEDIUM));

    if (pfe->cfFormat == cf_descriptor_ && (pfe->tymed & TYMED_HGLOBAL) &&
        pfe->dwAspect == DVASPECT_CONTENT) {
      return BuildFileGroupDescriptor(pmed);
    }

    if (pfe->cfFormat == cf_contents_ && (pfe->tymed & TYMED_ISTREAM) &&
        pfe->dwAspect == DVASPECT_CONTENT) {
      if (pfe->lindex < 0 ||
          static_cast<size_t>(pfe->lindex) >= items_.size()) {
        return DV_E_LINDEX;
      }
      const auto& item = items_[static_cast<size_t>(pfe->lindex)];
      if (item.is_dir) return E_FAIL;
      IStream* stream = nullptr;
      if (!item.local_path.empty()) {
        HRESULT hr = SHCreateStreamOnFileEx(
            item.local_path.c_str(), STGM_READ | STGM_SHARE_DENY_WRITE,
            FILE_ATTRIBUTE_NORMAL, FALSE, nullptr, &stream);
        if (SUCCEEDED(hr) && stream) {
          pmed->tymed = TYMED_ISTREAM;
          pmed->pstm = stream;
          return S_OK;
        }
      }
      stream = new WinHttpFileStream(item, ui_thread_id_);
      pmed->tymed = TYMED_ISTREAM;
      pmed->pstm = stream;
      return S_OK;
    }

    if (pfe->cfFormat == cf_preferred_effect_ &&
        (pfe->tymed & TYMED_HGLOBAL) && pfe->dwAspect == DVASPECT_CONTENT) {
      HGLOBAL hmem = GlobalAlloc(GMEM_MOVEABLE, sizeof(DWORD));
      if (!hmem) return E_OUTOFMEMORY;
      auto* effect = static_cast<DWORD*>(GlobalLock(hmem));
      *effect = DROPEFFECT_COPY;
      GlobalUnlock(hmem);
      pmed->tymed = TYMED_HGLOBAL;
      pmed->hGlobal = hmem;
      return S_OK;
    }

    std::lock_guard<std::mutex> lock(stored_mutex_);
    for (const auto& entry : stored_) {
      if (FormatEtcMatches(entry.format, *pfe)) {
        return CopyStgMedium(entry.medium, pmed);
      }
    }
    return DV_E_FORMATETC;
  }

  STDMETHODIMP GetDataHere(FORMATETC*, STGMEDIUM*) override {
    return E_NOTIMPL;
  }

  STDMETHODIMP QueryGetData(FORMATETC* pfe) override {
    if (!pfe) return E_POINTER;
    if (pfe->dwAspect != DVASPECT_CONTENT) return DV_E_DVASPECT;
    if (pfe->cfFormat == cf_descriptor_ && (pfe->tymed & TYMED_HGLOBAL)) {
      return S_OK;
    }
    if (pfe->cfFormat == cf_contents_ && (pfe->tymed & TYMED_ISTREAM)) {
      if (pfe->lindex == -1 ||
          (pfe->lindex >= 0 &&
           static_cast<size_t>(pfe->lindex) < items_.size())) {
        return S_OK;
      }
      return DV_E_LINDEX;
    }
    if (pfe->cfFormat == cf_preferred_effect_ && (pfe->tymed & TYMED_HGLOBAL)) {
      return S_OK;
    }
    std::lock_guard<std::mutex> lock(stored_mutex_);
    for (const auto& entry : stored_) {
      if (FormatEtcMatches(entry.format, *pfe)) return S_OK;
    }
    return DV_E_FORMATETC;
  }

  STDMETHODIMP GetCanonicalFormatEtc(FORMATETC*, FORMATETC* pfeOut) override {
    if (!pfeOut) return E_POINTER;
    pfeOut->ptd = nullptr;
    return DATA_S_SAMEFORMATETC;
  }

  STDMETHODIMP SetData(FORMATETC* pfe, STGMEDIUM* pmed,
                       BOOL fRelease) override {
    if (!pfe || !pmed) return E_POINTER;
    std::lock_guard<std::mutex> lock(stored_mutex_);
    for (auto& entry : stored_) {
      if (FormatEtcMatches(entry.format, *pfe)) {
        ReleaseStgMedium(&entry.medium);
        entry.format = *pfe;
        entry.format.ptd = nullptr;
        if (fRelease) {
          entry.medium = *pmed;
          return S_OK;
        }
        return CopyStgMedium(*pmed, &entry.medium);
      }
    }
    StoredEntry next{};
    next.format = *pfe;
    next.format.ptd = nullptr;
    HRESULT hr = S_OK;
    if (fRelease) {
      next.medium = *pmed;
    } else {
      hr = CopyStgMedium(*pmed, &next.medium);
    }
    if (SUCCEEDED(hr)) stored_.push_back(next);
    return hr;
  }

  STDMETHODIMP EnumFormatEtc(DWORD dwDirection,
                             IEnumFORMATETC** ppenum) override {
    if (!ppenum) return E_POINTER;
    if (dwDirection != DATADIR_GET) {
      *ppenum = nullptr;
      return E_NOTIMPL;
    }
    std::vector<FORMATETC> formats;
    formats.push_back(
        {cf_descriptor_, nullptr, DVASPECT_CONTENT, -1, TYMED_HGLOBAL});
    formats.push_back(
        {cf_contents_, nullptr, DVASPECT_CONTENT, -1, TYMED_ISTREAM});
    formats.push_back(
        {cf_preferred_effect_, nullptr, DVASPECT_CONTENT, -1, TYMED_HGLOBAL});
    {
      std::lock_guard<std::mutex> lock(stored_mutex_);
      for (const auto& entry : stored_) {
        formats.push_back(entry.format);
      }
    }
    return SHCreateStdEnumFmtEtc(static_cast<UINT>(formats.size()),
                                 formats.data(), ppenum);
  }

  STDMETHODIMP DAdvise(FORMATETC*, DWORD, IAdviseSink*, DWORD*) override {
    return OLE_E_ADVISENOTSUPPORTED;
  }
  STDMETHODIMP DUnadvise(DWORD) override { return OLE_E_ADVISENOTSUPPORTED; }
  STDMETHODIMP EnumDAdvise(IEnumSTATDATA**) override {
    return OLE_E_ADVISENOTSUPPORTED;
  }

  // IDataObjectAsyncCapability
  STDMETHODIMP SetAsyncMode(BOOL fDoOpAsync) override {
    async_mode_ = fDoOpAsync;
    return S_OK;
  }

  STDMETHODIMP GetAsyncMode(BOOL* pfIsOpAsync) override {
    if (!pfIsOpAsync) return E_POINTER;
    *pfIsOpAsync = async_mode_;
    return S_OK;
  }

  STDMETHODIMP StartOperation(IBindCtx*) override {
    in_operation_ = TRUE;
    return S_OK;
  }

  STDMETHODIMP InOperation(BOOL* pfInAsyncOp) override {
    if (!pfInAsyncOp) return E_POINTER;
    *pfInAsyncOp = in_operation_;
    return S_OK;
  }

  STDMETHODIMP EndOperation(HRESULT, IBindCtx*, DWORD) override {
    in_operation_ = FALSE;
    return S_OK;
  }

 private:
  HRESULT BuildFileGroupDescriptor(STGMEDIUM* pmed) const {
    const size_t count = items_.size();
    const size_t total =
        sizeof(UINT) + (count > 0 ? count * sizeof(FILEDESCRIPTORW) : 0);
    HGLOBAL hmem = GlobalAlloc(GMEM_MOVEABLE | GMEM_ZEROINIT, total);
    if (!hmem) return E_OUTOFMEMORY;

    auto* fgd = static_cast<FILEGROUPDESCRIPTORW*>(GlobalLock(hmem));
    if (!fgd) {
      GlobalFree(hmem);
      return E_OUTOFMEMORY;
    }
    fgd->cItems = static_cast<UINT>(count);
    for (size_t i = 0; i < count; ++i) {
      const auto& item = items_[i];
      FILEDESCRIPTORW& fd = fgd->fgd[i];
      fd.dwFlags = FD_ATTRIBUTES | FD_WRITESTIME | FD_PROGRESSUI;
      fd.ftLastWriteTime = UnixMsToFileTime(item.modified_ms);
      if (item.is_dir) {
        fd.dwFileAttributes = FILE_ATTRIBUTE_DIRECTORY;
      } else {
        fd.dwFlags |= FD_FILESIZE;
        fd.dwFileAttributes = FILE_ATTRIBUTE_NORMAL;
        fd.nFileSizeHigh = static_cast<DWORD>(item.size >> 32);
        fd.nFileSizeLow = static_cast<DWORD>(item.size & 0xFFFFFFFFULL);
      }
      wcsncpy_s(fd.cFileName, MAX_PATH, item.name.c_str(), _TRUNCATE);
    }
    GlobalUnlock(hmem);
    pmed->tymed = TYMED_HGLOBAL;
    pmed->hGlobal = hmem;
    return S_OK;
  }

  static HRESULT CopyStgMedium(const STGMEDIUM& src, STGMEDIUM* dst) {
    ZeroMemory(dst, sizeof(STGMEDIUM));
    if (src.tymed == TYMED_HGLOBAL && src.hGlobal) {
      SIZE_T size = GlobalSize(src.hGlobal);
      HGLOBAL copy = GlobalAlloc(GMEM_MOVEABLE, size);
      if (!copy) return E_OUTOFMEMORY;
      void* src_ptr = GlobalLock(src.hGlobal);
      void* dst_ptr = GlobalLock(copy);
      if (src_ptr && dst_ptr) {
        std::memcpy(dst_ptr, src_ptr, size);
      }
      GlobalUnlock(copy);
      GlobalUnlock(src.hGlobal);
      dst->tymed = TYMED_HGLOBAL;
      dst->hGlobal = copy;
      return S_OK;
    }
    if (src.tymed == TYMED_ISTREAM && src.pstm) {
      dst->tymed = TYMED_ISTREAM;
      dst->pstm = src.pstm;
      dst->pstm->AddRef();
      return S_OK;
    }
    return DV_E_TYMED;
  }

  std::atomic<ULONG> ref_count_{1};
  std::vector<VirtualDragItem> items_;
  DWORD ui_thread_id_;
  CLIPFORMAT cf_descriptor_;
  CLIPFORMAT cf_contents_;
  CLIPFORMAT cf_preferred_effect_;
  std::atomic<BOOL> async_mode_{TRUE};
  std::atomic<BOOL> in_operation_{FALSE};
  std::mutex stored_mutex_;
  std::vector<StoredEntry> stored_;
};

class SimpleDropSource final : public IDropSource {
 public:
  STDMETHODIMP QueryInterface(REFIID riid, void** ppv) override {
    if (!ppv) return E_POINTER;
    if (riid == IID_IUnknown || riid == IID_IDropSource) {
      *ppv = static_cast<IDropSource*>(this);
      AddRef();
      return S_OK;
    }
    *ppv = nullptr;
    return E_NOINTERFACE;
  }

  STDMETHODIMP_(ULONG) AddRef() override { return ++ref_count_; }

  STDMETHODIMP_(ULONG) Release() override {
    ULONG count = --ref_count_;
    if (count == 0) delete this;
    return count;
  }

  STDMETHODIMP QueryContinueDrag(BOOL fEscapePressed,
                                 DWORD grfKeyState) override {
    if (fEscapePressed) return DRAGDROP_S_CANCEL;
    if ((grfKeyState & MK_LBUTTON) == 0) return DRAGDROP_S_DROP;
    return S_OK;
  }

  STDMETHODIMP GiveFeedback(DWORD) override {
    return DRAGDROP_S_USEDEFAULTCURSORS;
  }

 private:
  std::atomic<ULONG> ref_count_{1};
};

}  // namespace

std::string StartVirtualFileDrag(HWND /*hwnd*/,
                                 const std::vector<VirtualDragItem>& items) {
  if (items.empty()) return "cancelled";

  // Release any pointer capture Flutter holds so OLE DoDragDrop owns tracking.
  ReleaseCapture();

  auto* data_obj = new VirtualFileDataObject(items, GetCurrentThreadId());
  auto* drop_source = new SimpleDropSource();

  DWORD effect = DROPEFFECT_NONE;
  HRESULT hr = DoDragDrop(data_obj, drop_source, DROPEFFECT_COPY, &effect);

  drop_source->Release();
  data_obj->Release();

  if (hr == DRAGDROP_S_DROP && effect != DROPEFFECT_NONE) {
    return "copied";
  }
  if (hr == DRAGDROP_S_CANCEL || hr == DRAGDROP_S_DROP) {
    return "cancelled";
  }
  return "error";
}
