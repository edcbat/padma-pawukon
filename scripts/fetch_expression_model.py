#!/usr/bin/env python3
"""Fetch the pinned public expression model during CI builds."""
from pathlib import Path
from urllib.request import Request, urlopen

MODEL_URL = (
    "https://raw.githubusercontent.com/Salman-Arabi/"
    "facial-expression-recognition/main/models/"
    "emotiefflib_mobilenet_7.tflite"
)
EXPECTED_SIZE = 13_863_204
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

    OUTPUT.write_bytes(data)
    print(f"Expression model ready: {OUTPUT} ({len(data)} bytes)")


if __name__ == "__main__":
    main()
