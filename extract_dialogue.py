import re
import sys
from pathlib import Path

# Matches "# VoiceType" section headers
HEADER_RE = re.compile(r"^#\s*(.+?)\s*$")

# Matches "FormID: Text" lines, e.g. "00007AA8_1: Right behind you, sir."
LINE_RE = re.compile(r"^([A-Za-z0-9]+_\d+):\s*(.+)$")


def main():
    if len(sys.argv) != 2:
        print("Usage:")
        print("    py -3.14 extract_dialogue.py dialogue_readable.txt")
        return

    input_file = Path(sys.argv[1])
    if not input_file.exists():
        print(f"Error: '{input_file}' not found.")
        return

    output_file = Path("dialogue.txt")

    current_voice_type = None
    count = 0
    skipped = 0

    with input_file.open("r", encoding="utf-8") as infile, \
         output_file.open("w", encoding="utf-8") as outfile:

        for raw_line in infile:
            line = raw_line.strip()

            if not line:
                continue

            header_match = HEADER_RE.match(line)
            if header_match:
                current_voice_type = header_match.group(1)
                continue

            line_match = LINE_RE.match(line)
            if line_match:
                if current_voice_type is None:
                    print(f"Warning: skipping line with no voice type set: {line}")
                    skipped += 1
                    continue

                filename, dialogue = line_match.group(1), line_match.group(2)
                # Format: FormID|VoiceType|Text
                outfile.write(f"{filename}|{current_voice_type}|{dialogue}\n")
                count += 1
            else:
                print(f"Warning: unrecognized line, skipping: {line}")
                skipped += 1

    print(f"Wrote {count} dialogue lines to '{output_file}'.")
    if skipped:
        print(f"Skipped {skipped} unrecognized/malformed line(s) - check warnings above.")


if __name__ == "__main__":
    main()
