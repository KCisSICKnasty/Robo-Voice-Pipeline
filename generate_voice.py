import os
import sys
import subprocess
from pathlib import Path

VOICE_MAP = {
    "chet": "Microsoft David Desktop",
    "playervoicemale": "Microsoft David Desktop",
    "playervoicefemale": "Microsoft Zira Desktop",
}

DEFAULT_VOICE = os.environ.get("ROBO_DEFAULT_VOICE", "Microsoft David Desktop").strip() or "Microsoft David Desktop"


def resolve_voice(voice_type: str) -> str:
    key = voice_type.lower()
    for match, voice in VOICE_MAP.items():
        if match in key:
            return voice
    return DEFAULT_VOICE


def resolve_output_dir() -> Path:
    explicit = os.environ.get("ROBO_VOICE_OUT", "").strip()
    if explicit:
        return Path(explicit)
    outputs_root = os.environ.get("LIBNASTY_OUTPUTS_ROOT", "").strip()
    if outputs_root:
        return Path(outputs_root) / "Radhorses" / "voice_staging"
    return Path("output")


def main():
    if len(sys.argv) != 2:
        print("Usage:")
        print("py -3 generate_voice.py dialogue.txt")
        return

    dialogue_file = Path(sys.argv[1])

    if not dialogue_file.exists():
        print(f"Error: '{dialogue_file}' not found.")
        return

    output_dir = resolve_output_dir()
    output_dir.mkdir(parents=True, exist_ok=True)

    entries = []

    for line in dialogue_file.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line:
            continue
        parts = line.split("|", 2)
        if len(parts) != 3:
            print(f"Skipping invalid line: {line}")
            continue
        filename, voice_type, dialogue = parts
        entries.append((filename.strip(), voice_type.strip(), dialogue.strip()))

    if not entries:
        print("Dialogue file is empty.")
        return

    by_voice: dict[str, list[tuple[str, str, str]]] = {}
    for filename, voice_type, dialogue in entries:
        sapi_voice = resolve_voice(voice_type)
        by_voice.setdefault(sapi_voice, []).append((filename, voice_type, dialogue))

    ps_script = [
        "Add-Type -AssemblyName System.Speech",
        "",
        "$speak = New-Object System.Speech.Synthesis.SpeechSynthesizer",
        "$speak.Rate = 0",
        "$speak.Volume = 100",
        "",
    ]

    total = len(entries)
    index = 0

    for sapi_voice, group in by_voice.items():
        ps_script.append(f'$speak.SelectVoice("{sapi_voice}")')
        ps_script.append("")
        for filename, voice_type, dialogue in group:
            index += 1
            voice_out_dir = output_dir / voice_type
            wav_file = voice_out_dir / f"{filename}.wav"
            escaped_dialogue = dialogue.replace('"', '`"')
            ps_script.append(f'New-Item -ItemType Directory -Force -Path "{voice_out_dir.resolve()}" | Out-Null')
            ps_script.append(f'Write-Host "[{index}/{total}] ({voice_type}) {wav_file.name}"')
            ps_script.append(f'$speak.SetOutputToWaveFile("{wav_file.resolve()}")')
            ps_script.append(f'$speak.Speak("{escaped_dialogue}")')
            ps_script.append("$speak.SetOutputToDefaultAudioDevice()")
            ps_script.append("")

    ps_script.append("$speak.Dispose()")

    ps_file = output_dir / "generate_voice.ps1"
    ps_file.write_text("\n".join(ps_script), encoding="utf-8")

    print(f"Generating {total} voice files into {output_dir}...\n")

    subprocess.run(
        [
            "powershell",
            "-ExecutionPolicy",
            "Bypass",
            "-File",
            str(ps_file),
        ],
        check=True,
    )

    ps_file.unlink(missing_ok=True)
    print("\nDone!")


if __name__ == "__main__":
    main()
