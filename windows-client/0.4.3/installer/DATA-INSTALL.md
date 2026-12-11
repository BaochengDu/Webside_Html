# TongChat Windows installer: independent chat data directory

Invoke with the bundled console Python once the original application is closed:
```
runtime\python.exe app\chat_data.py --configure --data-dir "D:\TongChat Data" --install-dir "C:\Users\Someone\AppData\Local\Programs\TongChat"
```
Omit `--data-dir` when users have not chosen a new folder. Retain the existing choice across installer upgrades. `--print-dir` gives the configured parent folder or the original default; do not use a subprocess's locale-dependent output as a path on the NSIS options page without an explicit matching Unicode conversion.

- Default cache location remains `%LOCALAPPDATA%\TongChatNative\offline`; custom location is `<selected>\offline`.
- Application binaries, startup behavior, login cookies, account identity/session, and updater are not moved. Cache bytes are copied as already-encrypted DPAPI files, not decrypted or transformed.
- A migrated cache is copied into a sibling staging folder, renamed in place, and only then selected by an atomic settings replacement. Source files remain untouched even after successful migration.
- Existing destination cache trees, unsafe path nesting, remote paths, roots, links, junctions, and other reparse points are rejected. Choose another local directory if the installer reports a collision. Moving profile and application binaries into one another is not supported.
- If publication of the settings fails after the copy completed, the copy remains unselected and the old live path is preserved. Use another destination or manually relocate the unselected copy as appropriate before retrying. Never delete the old cache during installation or uninstallation.
- Later official Windows payloads must retain the service integration and helper, so an application-internal update continues to use the existing settings file.
- These tests use checkout-free synthetic directories on Linux; do not call this a Windows smoke test. The Windows installer and DPAPI session continuity should be smoke tested on clean native Windows.
