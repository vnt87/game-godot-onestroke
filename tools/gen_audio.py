"""Generates the game's music and sound effects with the ElevenLabs API.

Usage:
  python tools/gen_audio.py --dry-run          # list what would be generated, no API calls
  python tools/gen_audio.py                    # generate everything missing (skips existing files)
  python tools/gen_audio.py --only tick,invalid
  python tools/gen_audio.py --only music_gameplay --force   # regenerate one clip

Reads ELEVENLABS_API_KEY from the project's .env file (written by `elevenlabs onboard`)
or from the environment. The key is never printed.

Every generation is billed, so each asset gets exactly one request. A failed request is
reported and skipped; nothing is retried automatically. Run again to retry only what is missing.
"""

from __future__ import annotations

import argparse
import os
import sys
from pathlib import Path

import requests

ROOT = Path(__file__).resolve().parent.parent
AUDIO_DIR = ROOT / "assets" / "audio"
API = "https://api.elevenlabs.io"
OUTPUT_FORMAT = "mp3_44100_128"
SFX_MODEL = "eleven_text_to_sound_v3"
MUSIC_MODEL = "music_v2_5"

# kind: "sfx" (sound-generation, duration in seconds) or "music" (music compose, duration in ms).
# folder: subfolder of assets/audio where the file lands.
ASSETS: list[dict] = [
    # Music (cozy acoustic). Loops are handled by Godot, not by the model.
    {"name": "music_gameplay", "kind": "music", "folder": "music", "length_ms": 60000,
     "prompt": "Cozy acoustic instrumental: ukulele strumming, soft marimba melody, light hand "
               "percussion, warm and cheerful, relaxed tempo, gentle and loopable."},
    {"name": "music_win", "kind": "music", "folder": "music", "length_ms": 30000,
     "prompt": "Calm and happy acoustic instrumental: gentle ukulele and soft glockenspiel, "
               "peaceful and satisfying, loopable."},
    # Jingle and ambience.
    {"name": "sfx_win", "kind": "sfx", "folder": "sfx", "duration": 3.0, "influence": 0.6,
     "prompt": "Cheerful acoustic victory jingle, ukulele strum and glockenspiel flourish, joyful."},
    {"name": "amb_garden", "kind": "sfx", "folder": "ambience", "duration": 30.0, "influence": 0.5,
     "loop": True,
     "prompt": "Gentle garden ambience: birds chirping, soft breeze through leaves, distant wind "
               "chime, peaceful."},
    # Short gameplay sound effects (about 1 second each).
    {"name": "tick", "kind": "sfx", "folder": "sfx", "duration": 0.5, "influence": 0.7,
     "prompt": "Soft wooden pop, a short bright marimba-like tick, clean and pleasant."},
    {"name": "invalid", "kind": "sfx", "folder": "sfx", "duration": 0.6, "influence": 0.6,
     "prompt": "Gentle soft boop, a muted wooden knock, mildly negative, not harsh."},
    {"name": "undo", "kind": "sfx", "folder": "sfx", "duration": 0.6, "influence": 0.6,
     "prompt": "Quick soft whoosh backwards with a tiny pop, cute."},
    {"name": "hint", "kind": "sfx", "folder": "sfx", "duration": 1.2, "influence": 0.6,
     "prompt": "Warm sparkly twinkle chime, magical, short."},
    {"name": "restart", "kind": "sfx", "folder": "sfx", "duration": 0.8, "influence": 0.6,
     "prompt": "Gentle wooden swish and a soft ding, like turning a page back."},
    {"name": "click", "kind": "sfx", "folder": "sfx", "duration": 0.5, "influence": 0.7,
     "prompt": "Soft wooden button tap, very short and clean."},
    {"name": "star", "kind": "sfx", "folder": "sfx", "duration": 0.8, "influence": 0.6,
     "prompt": "Bright glockenspiel ding, cheerful, short."},
    {"name": "star_lost", "kind": "sfx", "folder": "sfx", "duration": 0.8, "influence": 0.6,
     "prompt": "Sad little descending xylophone slide, soft, cute."},
    {"name": "level_start", "kind": "sfx", "folder": "sfx", "duration": 1.5, "influence": 0.6,
     "prompt": "Cheerful little ukulele strum with a bright chime, short fanfare."},
]


def load_api_key() -> str:
    key = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    if key:
        return key
    env_file = ROOT / ".env"
    if env_file.exists():
        for line in env_file.read_text(encoding="utf-8").splitlines():
            if line.startswith("ELEVENLABS_API_KEY="):
                return line.split("=", 1)[1].strip().strip('"').strip("'")
    sys.exit("ELEVENLABS_API_KEY not found in the environment or .env")


def output_path(asset: dict) -> Path:
    return AUDIO_DIR / asset["folder"] / f"{asset['name']}.mp3"


def generate(asset: dict, key: str) -> bytes:
    headers = {"xi-api-key": key, "Content-Type": "application/json"}
    if asset["kind"] == "sfx":
        body = {
            "text": asset["prompt"],
            "model_id": SFX_MODEL,
            "duration_seconds": asset["duration"],
            "prompt_influence": asset["influence"],
            "loop": asset.get("loop", False),
        }
        url = f"{API}/v1/sound-generation?output_format={OUTPUT_FORMAT}"
    else:
        body = {
            "prompt": asset["prompt"],
            "music_length_ms": asset["length_ms"],
            "model_id": MUSIC_MODEL,
            "force_instrumental": True,
        }
        url = f"{API}/v1/music?output_format={OUTPUT_FORMAT}"
    resp = requests.post(url, headers=headers, json=body, timeout=600)
    if resp.status_code != 200:
        # Print the status and the API's message, never the request headers.
        raise RuntimeError(f"HTTP {resp.status_code}: {resp.text[:300]}")
    return resp.content


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--only", help="comma-separated asset names")
    parser.add_argument("--force", action="store_true", help="regenerate files that already exist")
    parser.add_argument("--dry-run", action="store_true", help="list the plan, make no API calls")
    args = parser.parse_args()

    wanted = {n.strip() for n in args.only.split(",")} if args.only else None
    known = {a["name"] for a in ASSETS}
    if wanted and not wanted <= known:
        sys.exit(f"unknown asset(s): {', '.join(sorted(wanted - known))}")

    todo = [a for a in ASSETS if wanted is None or a["name"] in wanted]
    sfx_seconds = sum(a["duration"] for a in todo if a["kind"] == "sfx")
    music_seconds = sum(a["length_ms"] for a in todo if a["kind"] == "music") / 1000.0

    if args.dry_run:
        for a in todo:
            target = output_path(a)
            state = "exists" if target.exists() else "missing"
            length = f"{a['duration']}s" if a["kind"] == "sfx" else f"{a['length_ms'] / 1000:.0f}s"
            print(f"{a['kind']:5} {a['name']:14} {length:>5}  {state:8} -> {target.relative_to(ROOT)}")
        print(f"\n{len(todo)} assets: {sfx_seconds:.1f}s of sound effects, {music_seconds:.0f}s of music.")
        return

    key = load_api_key()
    failures: list[str] = []
    for a in todo:
        target = output_path(a)
        if target.exists() and not args.force:
            print(f"skip   {a['name']} (exists; use --force to regenerate)")
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        print(f"make   {a['name']} ...", flush=True)
        try:
            data = generate(a, key)
        except (requests.RequestException, RuntimeError) as err:
            print(f"FAILED {a['name']}: {err}")
            failures.append(a["name"])
            if str(err).startswith(("HTTP 402", "HTTP 403")):
                # The account lacks access to this API, so every remaining request would fail too.
                print("Stopping: the account does not have access to this API.")
                break
            continue
        tmp = target.with_suffix(".mp3.tmp")
        tmp.write_bytes(data)
        tmp.replace(target)
        print(f"wrote  {target.relative_to(ROOT)} ({len(data) // 1024} KB)")

    if failures:
        print(f"\n{len(failures)} failed: {', '.join(failures)}. Nothing was retried.")
        sys.exit(1)


if __name__ == "__main__":
    main()
