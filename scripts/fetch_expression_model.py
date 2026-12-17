#!/usr/bin/env python3
"""Fetch the pinned public expression model during CI builds."""
from pathlib import Path
from urllib.request import Request, urlopen
import hashlib

MODEL_URL = (
    "https://raw.githubusercontent.com/Salman-Arabi/"
    "facial-expression-recognition/46f5e5e7a7bd77c1d57e283ad5af64679237c5b1/models/"
    "emotiefflib_mobilenet_7.tflite"
)
EXPECTED_SIZE = 13_863_204
EXPECTED_GIT_BLOB_SHA1 = "20fa997399b83a4ee4d51ff15f3de438ec228304"
OUTPUT = Path("assets/models/emotiefflib_mobilenet_7.tflite")


def main() -> None:
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    request = Request(MODEL_URL, headers={"User-Agent": "PADMA-PAWUKON-build"})
    with urlopen(request, timeout=120) as response:
        data = response.read()

    if len(data) != EXPECTED_SIZE:
        raise RuntimeError(
            f"Unexpected model size: {len(data)} bytes "
            f"(expected {EXPECTED_SIZE})."
        )
    if len(data) < 8 or data[4:8] != b"TFL3":
        raise RuntimeError("Downloaded file is not a valid TensorFlow Lite model.")

    git_blob = b"blob " + str(len(data)).encode("ascii") + b"\\0" + data
    actual_sha = hashlib.sha1(git_blob).hexdigest()
    if actual_sha != EXPECTED_GIT_BLOB_SHA1:
        raise RuntimeError(
            f"Model checksum mismatch: {actual_sha} "
            f"(expected {EXPECTED_GIT_BLOB_SHA1})."
        )

    OUTPUT.write_bytes(data)
    print(f"Expression model ready: {OUTPUT} ({len(data)} bytes)")


if __name__ == "__main__":
    main()
