import json
import os
from pathlib import Path
import tempfile
from unittest import TestCase, mock, main

import chat_data as d


class DataTests(TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.state = self.root / "AppData" / "Local" / "TongChatNative"
        self.target = self.root / "my documents" / "潼Chat"
        self.install = self.root / "AppData" / "Local" / "Programs" / "TongChat"
        self.relative = Path("fake-account") / "recent.bin"
        self.source = self.state / "offline"
        (self.source / self.relative).parent.mkdir(parents=True)
        (self.source / self.relative).write_bytes(b"chat cache and indexes")
        (self.state / "session.dat").write_bytes(b"fake signed-in token")
        (self.state / "last-account.dat").write_bytes(b"fake account record")

    def test_select_then_normal_upgrade(self):
        d.configure(self.target, self.install, self.state)
        self.assertEqual(d.offline_dir(self.state), self.target / "offline")
        self.assertEqual((self.target / "offline" / self.relative).read_bytes(), (self.source / self.relative).read_bytes())
        self.assertEqual(set(self.target.iterdir()), {self.target / "offline"})
        d.configure(state=self.state)
        self.assertEqual(d.offline_dir(self.state), self.target / "offline")
        self.assertEqual((self.state / "session.dat").read_bytes(), b"fake signed-in token")
        self.assertTrue((self.state / "last-account.dat").exists())

    def test_first_install_default_no_writes(self):
        empty_state = self.root / "new state"
        d.configure(state=empty_state)
        self.assertFalse(empty_state.exists())
        self.assertEqual(d.offline_dir(empty_state), empty_state / "offline")

    def test_first_install_custom(self):
        empty_state = self.root / "new state"
        d.configure(self.target, self.install, empty_state)
        self.assertEqual(d.offline_dir(empty_state), self.target / "offline")
        self.assertFalse(list((self.target / "offline").iterdir()))

    def test_default_with_cache_no_move(self):
        d.configure(self.state, self.install, self.state)
        self.assertFalse((self.state / "chat-data-v1.json").exists())
        self.assertEqual(d.offline_dir(self.state), self.source)

    def test_refuse_conflicting_folders(self):
        for invalid in (self.install, self.install / "Chats", self.install.parent,
                        self.state.parent, self.source, self.source / "nested",
                        self.root, "relative/directory", Path(self.root.anchor)):
            with self.subTest(target=invalid), self.assertRaises(ValueError):
                d.configure(invalid, self.install, self.state)
        self.assertEqual(d.offline_dir(self.state), self.source)

    def test_target_already_occupied(self):
        (self.target / "offline").mkdir(parents=True)
        target = self.target / "offline" / "other-account.bin"
        target.write_bytes(b"existing history")
        with self.assertRaises(ValueError):
            d.configure(self.target, self.install, self.state)
        self.assertEqual(d.offline_dir(self.state), self.source)
        self.assertEqual(target.read_bytes(), b"existing history")

    def test_links(self):
        outside = self.root / "outside"
        outside.mkdir()
        link = self.root / "link"
        link.symlink_to(outside, target_is_directory=True)
        with self.assertRaises(ValueError):
            d.configure(link / "new", self.install, self.state)
        source_link = self.source / "fake-link"
        source_link.symlink_to(outside, target_is_directory=True)
        with self.assertRaises(ValueError):
            d.configure(self.target, self.install, self.state)
        source_link.unlink()
        os.link(self.state / "session.dat", self.source / "not-a-cache")
        with self.assertRaises(ValueError):
            d.configure(self.target, self.install, self.state)
        self.assertFalse(list(outside.iterdir()))

    def test_interrupted_copy_preserves_data(self):
        with mock.patch.object(d.shutil, "copyfileobj", side_effect=OSError("disk full")):
            with self.assertRaises(OSError):
                d.configure(self.target, self.install, self.state)
        self.assertTrue((self.source / self.relative).exists())
        self.assertFalse(list(self.target.iterdir()))
        self.assertEqual(d.offline_dir(self.state), self.source)

    def test_existing_config_not_changed_on_config_failure(self):
        d.configure(self.target, self.install, self.state)
        next_target = self.root / "Another drive"
        with mock.patch.object(d, "_write_settings", side_effect=OSError("disk full")):
            with self.assertRaises(OSError):
                d.configure(next_target, self.install, self.state)
        self.assertTrue((next_target / "offline" / self.relative).exists())
        self.assertEqual(d.offline_dir(self.state), self.target / "offline")


if __name__ == "__main__":
    main()
