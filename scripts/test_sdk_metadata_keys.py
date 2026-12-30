#!/usr/bin/env python3
"""Unit tests of scripts/sdk_metadata_keys.py. Standard library only."""
import importlib.util
import io
import pathlib
import tempfile
import unittest
from unittest import mock

ROOT = pathlib.Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("sdk_metadata_keys", ROOT / "scripts" / "sdk_metadata_keys.py")
keys = importlib.util.module_from_spec(spec)
spec.loader.exec_module(keys)

IMAGE = "IMAGEIO_EXTERN const CFStringRef kCGImagePropertyExifUserComment;\n// kCGImagePropertyGPSLatitude is old\nint other;\n"
FORMAT = "AVF_EXPORT AVMetadataKey const AVMetadataQuickTimeMetadataKeyMake;\nAVMetadataKeySpace const AVMetadataKeySpaceCommon;\n"
IDENTIFIERS = "AVMetadataIdentifier const AVMetadataIdentifierQuickTimeMetadataLocationISO6709;\nAVMetadataObject *object;\n"
ALL = {"kCGImagePropertyExifUserComment", "kCGImagePropertyGPSLatitude", "AVMetadataKeySpaceCommon", "AVMetadataQuickTimeMetadataKeyMake",
       "AVMetadataIdentifierQuickTimeMetadataLocationISO6709"}


class Case(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = pathlib.Path(self.tmp.name)
        self.sdk = self.root / "iPhoneOS27.3.sdk"
        for header, text in zip(keys.HEADERS, (IMAGE, FORMAT, IDENTIFIERS)):
            path = self.sdk / "System/Library/Frameworks" / header
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text, encoding="utf-8")
        self.list = self.root / "keys.txt"
        self.out = io.StringIO()

    def run_main(self, *arguments, find_sdk=lambda: None):
        status = keys.main(["--list", str(self.list), *arguments], out=self.out, find_sdk=find_sdk)
        return status, self.out.getvalue()


class Reading(Case):
    def test_only_metadata_names_are_read(self):
        self.assertEqual(keys.names_in(IMAGE), {"kCGImagePropertyExifUserComment", "kCGImagePropertyGPSLatitude"})
        self.assertEqual(keys.names_in(FORMAT), {"AVMetadataKeySpaceCommon", "AVMetadataQuickTimeMetadataKeyMake"})
        self.assertEqual(keys.sdk_names(self.sdk), ALL)

    def test_the_version_is_the_folders(self):
        self.assertEqual(keys.sdk_version(self.sdk), "27.3")
        self.assertEqual(keys.sdk_version(self.root), "")

    def test_the_list_is_names_in_order_under_a_comment(self):
        text = keys.list_text({"b", "a"}, "27.3")
        self.assertTrue(text.endswith("# SDK: iPhoneOS 27.3\na\nb\n"))
        self.assertIn("# SDK: unknown version\n", keys.list_text(set(), ""))
        self.list.write_text(text + "\n  c  \n", encoding="utf-8")
        self.assertEqual(keys.read_list(self.list), {"a", "b", "c"})


class Running(Case):
    def test_write_then_compare_finds_nothing_new(self):
        self.assertEqual(self.run_main("--sdk", str(self.sdk), "--write")[0], 0)
        self.assertEqual(keys.read_list(self.list), ALL)
        status, text = self.run_main(find_sdk=lambda: str(self.sdk))
        self.assertEqual(status, 0)
        self.assertIn("no new names in iPhoneOS 27.3 (5 names)", text)

    def test_a_new_name_fails_and_a_removed_one_is_only_said(self):
        self.list.write_text("kCGImagePropertyExifUserComment\nkCGImagePropertyGone\n" + "\n".join(sorted(ALL - {"kCGImagePropertyGPSLatitude", "kCGImagePropertyExifUserComment"})) + "\n", encoding="utf-8")
        status, text = self.run_main("--sdk", str(self.sdk))
        self.assertEqual(status, 1)
        self.assertIn("new in iPhoneOS 27.3: kCGImagePropertyGPSLatitude", text)
        self.assertIn("no longer in the SDK: kCGImagePropertyGone", text)
        self.assertIn("1 new name(s)", text)

    def test_only_removed_names_pass(self):
        self.list.write_text("\n".join(sorted(ALL | {"kCGImagePropertyGone"})) + "\n", encoding="utf-8")
        self.assertEqual(self.run_main("--sdk", str(self.sdk))[0], 0)

    def test_no_sdk_no_header_and_no_list_are_said(self):
        self.assertEqual(self.run_main(), (2, "sdk-metadata-keys: no iPhoneOS SDK found (needs Xcode, or --sdk DIR)\n"))
        status, text = self.run_main("--sdk", str(self.sdk))
        self.assertEqual(status, 2)
        self.assertIn("can't be read: write it with --write", text)
        (self.sdk / "System/Library/Frameworks" / keys.HEADERS[0]).unlink()
        status, text = self.run_main("--sdk", str(self.sdk))
        self.assertEqual(status, 2)
        self.assertIn("a header can't be read", text)

    def test_an_sdk_without_a_version_is_named_plainly(self):
        plain = self.root / "sdk"
        self.sdk.rename(plain)
        status, text = self.run_main("--sdk", str(plain), "--write")
        self.assertIn("names of iPhoneOS SDK", text)
        self.list.write_text("", encoding="utf-8")
        status, text = self.run_main("--sdk", str(plain))
        self.assertEqual(status, 1)
        self.assertIn("new in iPhoneOS SDK:", text)
        self.list.write_text(keys.list_text(ALL, ""), encoding="utf-8")
        self.assertIn("no new names in iPhoneOS SDK", self.run_main("--sdk", str(plain))[1])


class FindingTheSDK(unittest.TestCase):
    def test_xcrun_names_the_sdk_or_there_is_none(self):
        done = mock.Mock(returncode=0, stdout="/x/iPhoneOS27.3.sdk\n")
        with mock.patch.object(keys.subprocess, "run", return_value=done):
            self.assertEqual(keys.default_sdk(), "/x/iPhoneOS27.3.sdk")
        with mock.patch.object(keys.subprocess, "run", return_value=mock.Mock(returncode=1, stdout="")):
            self.assertIsNone(keys.default_sdk())
        with mock.patch.object(keys.subprocess, "run", return_value=mock.Mock(returncode=0, stdout="\n")):
            self.assertIsNone(keys.default_sdk())
        with mock.patch.object(keys.subprocess, "run", side_effect=FileNotFoundError):
            self.assertIsNone(keys.default_sdk())


if __name__ == "__main__":
    unittest.main()
