"""Builds the two tables of Viewfinder Look's Normal Contrast from release files of luts-from-aces.

Usage: build_log_preview_tables.py <folder with the two .cube files> <output folder>

The .cube files are those of https://github.com/Photivra/luts-from-aces, release v1.0.0, folders
aces-2.1/apple-log and aces-2.1/apple-log-2, checked here against that release's SHA256SUMS. Each
65-point file is 7.4 MB of text. The app carries the same numbers in about 1 MB, and nothing is
rounded: the files have six decimals, so each value is a whole number of millionths.

The .previewtable format, read by App/NopeUI/Logic/PreviewTableFile.swift:
  1. the values in millionths, all red ones, then all green, then all blue, in the file's order;
  2. each as its difference from the one before in its channel, 32 bits, wrapping;
  3. the lowest byte of every difference, then the second byte of every one, and so on;
  4. compressed as raw DEFLATE (RFC 1951).

After a rebuild, put the SHA-256 it prints in security/allowed-preview-tables.txt, which
scripts/check-security.sh reads. Makes no network request. Run with python3 -I.
"""
import hashlib
import os
import struct
import sys
import zlib

SIZE = 65
MILLION = 1_000_000
SOURCES = {
    "apple-log_to_srgb_aces2-sdr-100nit-rec709_65.cube": (
        "44e60ad6dba65a72de83265075d3260c415e5fd874725fa5d2f868b013707b8a", "AppleLog.previewtable"),
    "apple-log-2_to_srgb_aces2-sdr-100nit-rec709_65.cube": (
        "eea5cb5b12a9d7d7cbb9ac3e913ebbac0fb791a827400ed59c8ff0ad3ee8fba9", "AppleLog2.previewtable"),
}


def millionths(text):
    """The entries of a .cube file as whole millionths, one list for each channel."""
    channels = ([], [], [])
    for line in text.splitlines():
        if line[:1].isdigit():
            for channel, field in zip(channels, line.split(), strict=True):
                whole, decimals = field.split(".")
                if len(decimals) != 6:
                    raise ValueError(f"not six decimals: {line}")
                channel.append(int(whole) * MILLION + int(decimals))
    if any(len(channel) != SIZE**3 for channel in channels):
        raise ValueError(f"not {SIZE} points along each axis")
    return channels


def packed(channels):
    """Steps 2 to 4 of the format."""
    differences = [
        (value - before) & 0xFFFFFFFF for channel in channels for before, value in zip([0, *channel], channel)]
    words = struct.pack(f"<{len(differences)}I", *differences)
    planes = b"".join(words[index::4] for index in range(4))
    compressor = zlib.compressobj(9, zlib.DEFLATED, -15)
    return compressor.compress(planes) + compressor.flush()


def main(source, output):
    for name, (checksum, result) in SOURCES.items():
        with open(os.path.join(source, name), "rb") as handle:
            data = handle.read()
        if hashlib.sha256(data).hexdigest() != checksum:
            sys.exit(f"{name} is not the file of luts-from-aces v1.0.0")
        table = packed(millionths(data.decode("ascii")))
        with open(os.path.join(output, result), "wb") as handle:
            handle.write(table)
        print(f"{hashlib.sha256(table).hexdigest()}  {result}  ({len(table)} bytes)")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
