import csv
import sys
from pathlib import Path

# Produces 'dialogue_readable.txt', grouped by VOICE TYPE, for you to review/edit.
def main():
    if len(sys.argv) < 2:
        print("Usage:")
        print("    py -3.14 cleanup_export.py dialogueExport1.txt [dialogueExport2.txt ...]")
        print("Each argument is a raw CK dialogue export (tab-separated).")
        print("Produces 'dialogue_readable.txt', grouped by VOICE TYPE, for you to review/edit.")
        return

    input_files = [Path(arg) for arg in sys.argv[1:]]
    for f in input_files:
        if not f.exists():
            print(f"Error: '{f}' not found.")
            return

    output_file = Path("dialogue_readable.txt")

    # voice_type -> list of (filename, text), keeping original row order
    groups: dict[str, list[tuple[str, str]]] = {}
    seen = set()  # (filename, voice_type) guards against dupes across files
    count = 0

    for input_file in input_files:
        with input_file.open("r", encoding="utf-8-sig", newline="") as infile:
            reader = csv.DictReader(infile, delimiter="\t")

            for row in reader:
                filename = row["FILENAME"].strip()
                dialogue = row["RESPONSE TEXT"].strip()
                voice_type = row["VOICE TYPE"].strip()

                if not filename or not dialogue:
                    continue

                key = (filename, voice_type)
                if key in seen:
                    continue
                seen.add(key)

                groups.setdefault(voice_type, []).append((filename, dialogue))
                count += 1

    with output_file.open("w", encoding="utf-8") as outfile:
        for voice_type, rows in groups.items():
            outfile.write(f"# {voice_type}\n")
            for filename, dialogue in rows:
                outfile.write(f"{filename}: {dialogue}\n")
            outfile.write("\n")

    print(f"Extracted {count} lines across {len(groups)} voice type(s) from {len(input_files)} file(s).")
    print(f"Saved readable file to '{output_file}'. Review/edit it, then run extract_dialogue.py on it.")


if __name__ == "__main__":
    main()
