"""Locate and (with the app closed) copy TongChat's offline, account-scoped cache."""

import argparse
from contextlib import contextmanager
import json
import ntpath
import os
from pathlib import Path
import shutil
import stat
import sys
import tempfile

# Login/session credentials and all other app settings stay in the original profile.
_CONFIG = "chat-data-v1.json"
_REPARSE_POINT = 0x400


def state_dir():
    return Path(os.environ.get("LOCALAPPDATA") or Path.home()) / "TongChatNative"


def _related(a, b):
    return a == b or a in b.parents or b in a.parents


def _inspect(path):
    try:
        info = path.lstat()
    except FileNotFoundError:
        return None
    if stat.S_ISLNK(info.st_mode) or getattr(info, "st_file_attributes", 0) & _REPARSE_POINT:
        raise ValueError(f"Links, junctions and reparse points are not supported: {path}")
    return info


def _path(value):
    path = Path(value)
    if not path.is_absolute() or path == Path(path.anchor) or ".." in path.parts:
        raise ValueError("Choose an absolute local folder below the drive root.")
    if os.name == "nt":
        if not (len(path.drive) == 2 and path.drive[0].isascii() and path.drive[0].isalpha() and path.drive[1] == ":"):
            raise ValueError("Choose a folder on a local Windows drive.")
        import ctypes
        if ctypes.windll.kernel32.GetDriveTypeW(str(path.anchor)) not in {2, 3}:
            raise ValueError("Choose a folder on a local Windows drive.")
        for segment in path.parts[1:]:
            if segment != segment.rstrip(" .") or any(ord(c) < 32 or c in ':*?"<>|' for c in segment):
                raise ValueError("The selected folder has an unsupported Windows path.")
            if getattr(ntpath, "isreserved", lambda name: False)(segment) or segment.split(".")[0].upper() in {"CON", "PRN", "AUX", "NUL", *(f"COM{i}" for i in "123456789¹²³"), *(f"LPT{i}" for i in "123456789¹²³")}:
                raise ValueError("The selected path contains a reserved Windows file name.")
    for ancestor in [*reversed(path.parents), path]:
        info = _inspect(ancestor)
        if info is not None and not stat.S_ISDIR(info.st_mode):
            raise ValueError(f"Not a folder: {ancestor}")
    return path.resolve()


def _cache_root(state):
    conf = state / _CONFIG
    info = _inspect(conf)
    if info is None:
        return state
    if not stat.S_ISREG(info.st_mode) or info.st_nlink != 1 or info.st_size > 16384:
        raise ValueError("Chat data settings could not be read.")
    data = json.loads(conf.read_text(encoding="utf-8"))
    if not isinstance(data, dict) or data.get("schema") != 1 or not isinstance(data.get("directory"), str):
        raise ValueError("Chat data settings are not recognized.")
    return _path(data["directory"])


def offline_dir(state):
    """Return the selected cache path; surface errors instead of silently losing history."""
    state = _path(state)
    root = _cache_root(state)
    if root != state and _related(root, state):
        raise ValueError("Chat data folder cannot contain or be inside the credential profile.")
    cache = root / "offline"
    info = _inspect(cache)
    if root != state and info is None:
        raise ValueError(f"The configured chat data folder is unavailable: {cache}")
    if info is not None and not stat.S_ISDIR(info.st_mode):
        raise ValueError(f"Not a cache folder: {cache}")
    return cache


def account_cache_file(state, account_hash, item_hash):
    cache = offline_dir(state)
    pocket = cache / account_hash
    info = _inspect(pocket)
    if info is not None and not stat.S_ISDIR(info.st_mode):
        raise ValueError("Unexpected cache account folder.")
    file = pocket / (item_hash + ".bin")
    info = _inspect(file)
    if info is not None and (not stat.S_ISREG(info.st_mode) or info.st_nlink != 1):
        raise ValueError("Unexpected cache file.")
    return file


def _scan(root):
    info = _inspect(root)
    if info is None:
        return {}
    if not stat.S_ISDIR(info.st_mode):
        raise ValueError(f"Not a cache folder: {root}")
    result = {}
    stack = [root]
    while stack:
        for entry in stack.pop().iterdir():
            info = _inspect(entry)
            if info is None:
                raise OSError(f"Cache changed during migration: {entry}")
            rel = entry.relative_to(root)
            if stat.S_ISDIR(info.st_mode):
                result[rel] = None
                stack.append(entry)
            elif stat.S_ISREG(info.st_mode) and info.st_nlink == 1:
                result[rel] = (info.st_size, info.st_mtime_ns)
            else:
                raise ValueError(f"Unsupported cache entry: {entry}")
    return result


@contextmanager
def _locked(state):
    # Advisory Windows file lock (rather than a stale lockfile after a crash).
    target = state / "chat-data.lock"
    info = _inspect(target)
    if info is not None and (not stat.S_ISREG(info.st_mode) or info.st_nlink != 1):
        raise ValueError("Unsupported chat data lock file.")
    with target.open("a+b") as handle:
        if os.name == "nt":
            import msvcrt
            handle.seek(0)
            msvcrt.locking(handle.fileno(), msvcrt.LK_NBLCK, 1)
        else:
            import fcntl
            fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
        yield


def _write_settings(state, directory):
    fd, temp = tempfile.mkstemp(prefix="chat-data-settings-", dir=state)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            json.dump({"schema": 1, "directory": str(directory)}, handle, ensure_ascii=False)
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(temp, state / _CONFIG)
    finally:
        Path(temp).unlink(missing_ok=True)


def configure(directory=None, install_dir=None, state=None):
    if directory is None:  # An ordinary upgrade must not reset a prior user choice.
        return
    state = _path(state or state_dir())
    target = _path(directory)
    if install_dir is not None and _related(target, _path(install_dir)):
        raise ValueError("Choose a chat data folder separate from the application install folder.")
    if target != state and _related(target, state):
        raise ValueError("Choose a chat data folder separate from the credential profile.")
    state.mkdir(parents=True, exist_ok=True)
    with _locked(state):
        source = offline_dir(state)
        dest = target / "offline"
        if dest == source:
            return
        if _related(source.parent, target):
            raise ValueError("The old and new chat data folders must not contain one another.")
        if _inspect(dest) is not None:
            raise ValueError(f"Select a folder without an existing offline cache: {dest}")
        snapshot = _scan(source)
        target.mkdir(parents=True, exist_ok=True)
        staging = Path(tempfile.mkdtemp(prefix=".tongchat-data-copy-", dir=target))
        try:
            for rel, info in sorted(snapshot.items(), key=lambda item: len(item[0].parts)):
                if info is None:
                    (staging / rel).mkdir()
                else:
                    file = source / rel
                    checked = _inspect(file)
                    if checked is None or not stat.S_ISREG(checked.st_mode) or checked.st_nlink != 1:
                        raise OSError(f"Cache changed during migration: {file}")
                    with file.open("rb") as src, (staging / rel).open("xb") as out:
                        shutil.copyfileobj(src, out, 1024 * 1024)
                        out.flush()
                        os.fsync(out.fileno())
                    if (staging / rel).stat().st_size != info[0]:
                        raise OSError(f"Cache copy size mismatch: {file}")
            if _scan(source) != snapshot:
                raise OSError("Cache changed during migration; exit TongChat and retry.")
            if _inspect(dest) is not None:
                raise ValueError(f"Destination changed during migration: {dest}")
            # Windows os.rename never overwrites an existing directory. Only this complete
            # copy can become active; the source is never renamed or deleted.
            os.rename(staging, dest)
            _write_settings(state, target)
        finally:
            if staging.exists():
                shutil.rmtree(staging)


def main():
    parser = argparse.ArgumentParser()
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--configure", action="store_true")
    mode.add_argument("--print-dir", action="store_true")
    parser.add_argument("--data-dir")
    parser.add_argument("--install-dir")
    args = parser.parse_args()
    try:
        if args.print_dir:
            print(_cache_root(_path(state_dir())))
        else:
            configure(args.data_dir, args.install_dir)
    except (OSError, RuntimeError, ValueError, TypeError) as exc:
        print(f"Could not configure TongChat chat data (existing settings preserved): {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
