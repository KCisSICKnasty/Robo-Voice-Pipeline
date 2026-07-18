import csv
import re
import sys
from pathlib import Path

# Windows-illegal filename characters, replaced with nothing (or a safe substitute)
ILLEGAL_CHARS = r'[<>:"/\\|?*]'

MAX_FILENAME_LENGTH = 150  # keeps things well under Windows' 260-char path limit


def sanitize(text: str) -> str:
    name = re.sub(ILLEGAL_CHARS, "", text)
    name = name.strip().rstrip(".")  # trailing dots/spaces aren't allowed on Windows either
    name = re.sub(r"\s+", " ", name)
    if len(name) > MAX_FILENAME_LENGTH:
        name = name[:MAX_FILENAME_LENGTH].rstrip()
    return name


def main():
    if len(sys.argv) != 2:
        print("Usage:")
        print("    py -3.14 rename_wavs.py get_lines/metadata.csv")
        print("(metadata.csv and the wav files it references should be in the same folder)")
        return

    metadata_path = Path(sys.argv[1])
    if not metadata_path.exists():
        print(f"Error: '{metadata_path}' not found.")
        return

    wav_folder = metadata_path.parent

    renamed = 0
    skipped = 0
    used_names = set()

    with metadata_path.open("r", encoding="utf-8") as f:
        for line_num, line in enumerate(f, start=1):
            line = line.strip()
            if not line or "|" not in line:
                continue

            old_filename, transcript = line.split("|", 1)
            old_filename = old_filename.strip()
            transcript = transcript.strip()

            old_path = wav_folder / old_filename
            if not old_path.exists():
                print(f"Warning: '{old_path}' not found, skipping.")
                skipped += 1
                continue

            base_name = sanitize(transcript)
            if not base_name:
                print(f"Warning: transcript for '{old_filename}' is empty after sanitizing, skipping.")
                skipped += 1
                continue

            new_name = f"{base_name}.wav"

            # Avoid collisions if two lines have identical (or near-identical) text
            counter = 2
            while new_name.lower() in used_names or (wav_folder / new_name).exists() and (wav_folder / new_name) != old_path:
                new_name = f"{base_name} ({counter}).wav"
                counter += 1

            used_names.add(new_name.lower())
            new_path = wav_folder / new_name

            old_path.rename(new_path)
            print(f"{old_filename} -> {new_name}")
            renamed += 1

    print(f"\nDone. Renamed {renamed} file(s), skipped {skipped}.")


if __name__ == "__main__":
    main()
