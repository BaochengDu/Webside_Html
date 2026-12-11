"""Native Windows microphone and fully local Mandarin speech recognition."""
from __future__ import annotations

import ctypes as C
from array import array
import hashlib
import json
import os
from pathlib import Path
import threading
import time

from PySide6.QtCore import QObject, Signal, Slot, Qt

RATE = 16000
MAX_SECS = 60
RUNTIME = Path(__file__).resolve().parent / "speech_runtime"
MODEL = RUNTIME / "model.int8.onnx"
TOKENS = RUNTIME / "tokens.txt"
DLL = RUNTIME / ("sherpa-onnx-c-api.dll" if os.name == "nt" else "libsherpa-onnx-c-api.so")
_PSZ = C.c_size_t
_PVOID = C.c_void_p
_U32 = C.c_uint32
_model_lock = threading.Lock()
_model_state = None
_dll_directories = []


class _Format(C.Structure):
    _pack_ = 1
    _fields_ = [("tag", C.c_uint16), ("channels", C.c_uint16),
                ("rate", _U32), ("bytes_per_second", _U32),
                ("block_align", C.c_uint16), ("bits", C.c_uint16),
                ("extra", C.c_uint16)]


class _Header(C.Structure):
    pass


_Header._fields_ = [
    ("data", _PVOID), ("length", _U32), ("recorded", _U32),
    ("user", _PSZ), ("flags", _U32), ("loops", _U32),
    ("next", C.POINTER(_Header)), ("reserved", _PSZ),
]


class VoiceError(RuntimeError):
    pass


def _bind(lib, name, ret, *types):
    func = getattr(lib, name)
    func.argtypes = types
    func.restype = ret
    return func


def _capture(stop, started):
    if os.name != "nt":
        raise VoiceError("此版本的麦克风录音只支持 Windows。")
    lib = C.WinDLL("winmm", use_last_error=True)
    H = C.POINTER(_Header)
    open_input = _bind(lib, "waveInOpen", _U32, C.POINTER(_PVOID), _U32, C.POINTER(_Format), _PSZ, _PSZ, _U32)
    prepare = _bind(lib, "waveInPrepareHeader", _U32, _PVOID, H, _U32)
    add = _bind(lib, "waveInAddBuffer", _U32, _PVOID, H, _U32)
    start = _bind(lib, "waveInStart", _U32, _PVOID)
    stop_input = _bind(lib, "waveInStop", _U32, _PVOID)
    reset = _bind(lib, "waveInReset", _U32, _PVOID)
    unprepare = _bind(lib, "waveInUnprepareHeader", _U32, _PVOID, H, _U32)
    close = _bind(lib, "waveInClose", _U32, _PVOID)

    def check(value):
        if value != 0:
            raise VoiceError(f"录音失败（{value}）。请检查 Windows 的麦克风权限和默认输入设备。")

    handle = _PVOID()
    for hz in (RATE, 48000, 44100):
        wf = _Format(1, 1, hz, hz * 2, 2, 16, 0)
        code = open_input(C.byref(handle), 0xFFFFFFFF, C.byref(wf), 0, 0, 0)
        if code == 0:
            break
        if code != 32:  # WAVERR_BADFORMAT; do not retry permission/device errors.
            check(code)
    check(code)
    bufs = []
    parts = []
    header_size = C.sizeof(_Header)

    def harvest(requeue):
        # Always drain in queue order, not by fixed buffer index; a delayed
        # scheduler tick may find wrapped buffers ready at once.
        for _ in range(len(bufs)):
            hdr, backing = bufs[0]
            if not hdr.flags & 1:  # WHDR_DONE
                break
            bufs.append(bufs.pop(0))
            if hdr.recorded:
                parts.append(backing.raw[:min(hdr.recorded, hdr.length)])
                hdr.recorded = 0
            if requeue:
                check(add(handle, C.byref(hdr), header_size))

    try:
        for _ in range(8):
            backing = C.create_string_buffer(hz // 5)
            hdr = _Header(C.addressof(backing), C.sizeof(backing))
            check(prepare(handle, C.byref(hdr), header_size))
            bufs.append((hdr, backing))
            check(add(handle, C.byref(hdr), header_size))
        check(start(handle))
        started()
        until = time.monotonic() + MAX_SECS
        while time.monotonic() < until and not stop.wait(0.02):
            harvest(True)
        check(stop_input(handle))
        check(reset(handle))
        harvest(False)
    finally:
        reset(handle)
        for hdr, _ in bufs:
            unprepare(handle, C.byref(hdr), header_size)
        close(handle)
    return _resample(b"".join(parts), hz)


def _resample(pcm, hz):
    if hz == RATE:
        return pcm
    samples = array("h", pcm[:len(pcm) // 2 * 2])
    out = array("h")
    for index in range(len(samples) * RATE // hz):
        a = index * hz // RATE
        b = (index + 1) * hz // RATE
        out.append(sum(samples[a:b]) // (b - a))
    return out.tobytes()


class _OnlineModel(C.Structure):
    _fields_ = [
        ("transducer", C.c_char_p * 3), ("paraformer", C.c_char_p * 2),
        ("zipformer2_ctc", C.c_char_p), ("tokens", C.c_char_p),
        ("num_threads", C.c_int32), ("provider", C.c_char_p), ("debug", C.c_int32),
        ("model_type", C.c_char_p), ("modeling_unit", C.c_char_p),
        ("bpe_vocab", C.c_char_p), ("tokens_buf", C.c_char_p),
        ("tokens_buf_size", C.c_int32), ("nemo_ctc", C.c_char_p),
        ("t_one_ctc", C.c_char_p), ("kaldi", C.c_char_p),
    ]


class _Fst(C.Structure):
    _fields_ = [("graph", C.c_char_p), ("max_active", C.c_int32)]


# Field layout matches the pinned Sherpa-ONNX 2.0.4 C ABI; version
# is checked before passing any structure into the DLL.
class _Config(C.Structure):
    _fields_ = [
        ("sample_rate", C.c_int32), ("feature_dim", C.c_int32),
        ("model", _OnlineModel), ("decoding_method", C.c_char_p),
        ("max_active_paths", C.c_int32), ("enable_endpoint", C.c_int32),
        ("rule1", C.c_float), ("rule2", C.c_float), ("rule3", C.c_float),
        ("hotwords_file", C.c_char_p), ("hotwords_score", C.c_float),
        ("fst", _Fst), ("rule_fsts", C.c_char_p), ("rule_fars", C.c_char_p),
        ("blank_penalty", C.c_float), ("hotwords_buf", C.c_char_p),
        ("hotwords_buf_size", C.c_int32), ("hr", C.c_char_p * 3),
    ]


def _bundled():
    return MODEL.is_file() and TOKENS.is_file() and DLL.is_file()


def _load_model():
    global _model_state
    with _model_lock:
        if _model_state:
            return _model_state
        if not _bundled():
            raise VoiceError("未找到内置语音模型。请完整解压测试包后重试。")
        for asset, expected in (
            (MODEL, "68c9c943840f7d9cf3e8a4970ba50f404feb5277f611fa82b7e72267786fa84a"),
            (TOKENS, "6fed8c6c248516f38e7faa19404b57413e8ce259f1cbc1fa4aebc86eac32fdfd"),
        ):
            try:
                with asset.open("rb") as payload:
                    good = hashlib.file_digest(payload, "sha256").hexdigest() == expected
            except OSError:
                good = False
            if not good:
                raise VoiceError("内置语音模型校验失败，请重新完整解压测试包。")
        try:
            if os.name == "nt":
                import PySide6
                _dll_directories.append(os.add_dll_directory(str(RUNTIME)))
                _dll_directories.append(os.add_dll_directory(str(Path(PySide6.__file__).parent)))
            lib = C.CDLL(str(DLL))
            if _bind(lib, "SherpaOnnxGetVersionStr", C.c_char_p)() != b"2.0.4":
                raise VoiceError("本机语音库与版本不匹配，请完整解压测试包。")
            cfg = _Config()
            cfg.sample_rate, cfg.feature_dim = RATE, 80
            cfg.model.zipformer2_ctc = os.fsencode(MODEL)
            cfg.model.tokens = os.fsencode(TOKENS)
            cfg.model.num_threads = 1
            cfg.model.provider = b"cpu"
            cfg.model.modeling_unit = b"cjkchar"
            cfg.decoding_method, cfg.max_active_paths = b"greedy_search", 4
            cfg.enable_endpoint = 1
            cfg.rule1, cfg.rule2, cfg.rule3 = 2.4, 0.75, 18.0
            cfg.hotwords_score, cfg.fst.max_active = 1.5, 3000
            model = _bind(lib, "SherpaOnnxCreateOnlineRecognizer", _PVOID, C.POINTER(_Config))(C.byref(cfg))
            for name, ret, args in (
                ("CreateOnlineStream", _PVOID, (_PVOID,)),
                ("DestroyOnlineStream", None, (_PVOID,)),
                ("OnlineStreamAcceptWaveform", None, (_PVOID, C.c_int32, C.POINTER(C.c_float), C.c_int32)),
                ("IsOnlineStreamReady", C.c_int32, (_PVOID, _PVOID)),
                ("DecodeOnlineStream", None, (_PVOID, _PVOID)),
                ("OnlineStreamIsEndpoint", C.c_int32, (_PVOID, _PVOID)),
                ("GetOnlineStreamResultAsJson", _PVOID, (_PVOID, _PVOID)),
                ("DestroyOnlineStreamResultJson", None, (_PVOID,)),
                ("OnlineStreamReset", None, (_PVOID, _PVOID)),
                ("OnlineStreamInputFinished", None, (_PVOID,)),
            ):
                _bind(lib, "SherpaOnnx" + name, ret, *args)
        except (OSError, AttributeError) as e:
            raise VoiceError("本机语音模块未能启动。请完整解压 Windows x64 测试包后重试。") from e
        if not model:
            raise VoiceError("无法读取内置语音模型，请完整解压到英文目录后重试。")
        _model_state = lib, model
        return _model_state


def _segment(raw, stop, prior):
    text = str(raw.get("text") or "").strip()
    if not text or stop <= prior:
        return []
    base = float(raw.get("start_time") or 0.0)
    timestamps = raw.get("timestamps") or []
    start = min(stop - min(0.02, stop - prior), max(prior, base + (timestamps[0] if timestamps else 0.0)))
    end = min(stop, max(start + 0.25, base + timestamps[-1] + 0.28 if timestamps else stop))
    if end <= start:
        return []
    chars = list(text)
    times = [base + t for token, t in zip(raw.get("tokens") or [], timestamps) if token.startswith("▁")]
    exact = len(times) == sum(not c.isspace() for c in chars)
    marks = []
    spoken = 0
    for i, c in enumerate(chars):
        if not c.isspace():
            spoken += 1
        marks.append(min(end, max(start, times[max(0, spoken - 1)])) if exact
                     else start + (end - start) * i / len(chars))
    cues = []
    i0, t0 = 0, start
    for i, c in enumerate(chars):
        final = i == len(chars) - 1
        next_mark = end if final else marks[i + 1]
        hard = i - i0 >= 19 or next_mark - t0 >= 5.75
        natural = i - i0 >= 5 and (c in "。！？；.!?;" or (exact and next_mark - marks[i] >= 0.58))
        if not final and ((not hard and not natural) or
                          (len(chars) - i <= 4 and i - i0 < 23 and next_mark - t0 < 6.2)):
            continue
        te = min(end, max(t0 + 0.12, end if final else next_mark - 0.04))
        if not final and te >= end:
            continue
        value = "".join(chars[i0:i + 1]).strip()
        if value and te > t0:
            cues.append({"start": round(t0, 3), "end": round(te, 3), "text": value})
        i0, t0 = i + 1, max(te, min(next_mark, end))
    return cues or [{"start": round(start, 3), "end": round(end, 3), "text": text}]


def recognize_pcm(pcm):
    """Offline ASR for mono 16-bit LE 16 kHz PCM. Return (text, timed cues)."""
    if len(pcm) < 8000 or len(pcm) % 2:
        raise VoiceError("没有可识别的音频，或音频太短。")
    lib, model = _load_model()
    stream = lib.SherpaOnnxCreateOnlineStream(model)
    if not stream:
        raise VoiceError("无法初始化本机语音识别。")
    cues = []
    results = []

    def decode():
        while lib.SherpaOnnxIsOnlineStreamReady(model, stream):
            lib.SherpaOnnxDecodeOnlineStream(model, stream)

    def collect(stop):
        ptr = lib.SherpaOnnxGetOnlineStreamResultAsJson(model, stream)
        try:
            raw = json.loads(C.string_at(ptr)) if ptr else {}
        finally:
            if ptr:
                lib.SherpaOnnxDestroyOnlineStreamResultJson(ptr)
        items = _segment(raw, stop, cues[-1]["end"] if cues else 0)
        if items:
            results.append(str(raw["text"]).strip())
            cues.extend(items)

    try:
        for off in range(0, len(pcm), 3200):
            samples = array("h", pcm[off:off + 3200])
            buffer = (C.c_float * len(samples))(*(sample / 32768.0 for sample in samples))
            lib.SherpaOnnxOnlineStreamAcceptWaveform(stream, RATE, buffer, len(buffer))
            decode()
            if lib.SherpaOnnxOnlineStreamIsEndpoint(model, stream):
                collect((off + 2 * len(samples)) / (2 * RATE))
                lib.SherpaOnnxOnlineStreamReset(model, stream)
        pad = (C.c_float * 9600)()
        lib.SherpaOnnxOnlineStreamAcceptWaveform(stream, RATE, pad, len(pad))
        lib.SherpaOnnxOnlineStreamInputFinished(stream)
        decode()
        collect(len(pcm) / (2 * RATE))
    finally:
        lib.SherpaOnnxDestroyOnlineStream(stream)
    return "，".join(results), cues


class LocalVoiceRecorder(QObject):
    """Click to start, click to stop. Text/error callbacks run in the GUI thread."""
    state_changed = Signal(str)
    _finished = Signal(str, str)
    _worker_state = Signal(str)

    def __init__(self, parent, on_text, on_error):
        super().__init__(parent)
        self._stop = None
        self.active = False
        self.busy = False
        self._cancelled = False
        self._on_text = on_text
        self._on_error = on_error
        self._finished.connect(self._deliver, Qt.ConnectionType.QueuedConnection)
        self._worker_state.connect(self._relay_state, Qt.ConnectionType.QueuedConnection)

    def start(self):
        if self.busy:
            return False
        if not _bundled():
            self._on_error("未找到内置语音模型。请完整解压测试包后重试。")
            return False
        stop = self._stop = threading.Event()
        self.active = self.busy = True
        self._cancelled = False
        self.state_changed.emit("starting")
        threading.Thread(target=self._run, args=(stop,), name="tongchat-local-voice", daemon=True).start()
        return True

    def stop(self):
        if self.active and self._stop:
            self.active = False
            self._stop.set()
            self.state_changed.emit("recognizing")

    def cancel(self):
        self._cancelled = True
        if self._stop:
            self._stop.set()
        self.active = False

    def _run(self, stop):
        def emit_state(status):
            try:
                self._worker_state.emit(status)
            except RuntimeError:
                pass  # The application may have exited during local processing.
        value = ""
        error = ""
        try:
            pcm = _capture(stop, lambda: emit_state("recording") if not stop.is_set() else None)
            if not self._cancelled:
                if not stop.is_set():
                    emit_state("recognizing")
                value, _ = recognize_pcm(pcm)
                if not value:
                    error = "没有识别出普通话，请靠近麦克风再试一次。"
        except VoiceError as e:
            error = str(e)
        except Exception:
            error = "本机语音识别失败。请检查麦克风后重试。"
        try:
            self._finished.emit(value, error)
        except RuntimeError:
            pass

    @Slot(str)
    def _relay_state(self, status):
        if not self._cancelled:
            self.state_changed.emit(status)

    @Slot(str, str)
    def _deliver(self, value, error):
        self._stop = None
        self.active = self.busy = False
        cancelled = self._cancelled
        self.state_changed.emit("idle")
        if not cancelled:
            (self._on_error if error else self._on_text)(error or value)

