import os
import whisper
import csv

# Load the Whisper model once (choose "small", "medium", or "large")
model = whisper.load_model("small")

# Folder containing .wav files
input_folder = "get_lines"

# Output CSV file
csv_path = os.path.join(input_folder, "metadata.csv")

# Collect and sort all .wav files
wav_files = [f for f in os.listdir(input_folder) if f.lower().endswith(".wav")]
wav_files.sort()

# Counters for tracking samples processed
processed_count = 0
error_count = 0

# Prepare CSV
with open(csv_path, "w", encoding="utf-8", newline="") as csvfile:
    writer = csv.writer(csvfile, delimiter='|', quoting=csv.QUOTE_MINIMAL)

    for filename in wav_files:
        wav_path = os.path.join(input_folder, filename)
        print(f"Processing: {filename}")

        try:
            # Transcribe
            result = model.transcribe(wav_path, fp16=False, verbose=False, language="en")
            text = result["text"].strip().replace("\n", " ")

            # Write to CSV as: filename|text
            writer.writerow([filename, text])
            processed_count += 1
            print(f"Added to CSV: {filename}")

        except Exception as e:
            error_count += 1
            print(f"Error with {filename}: {e}")

print(f"\nAll transcripts saved to {csv_path}")
print(f"Total samples found: {len(wav_files)}")
print(f"Successfully transcribed: {processed_count}")
print(f"Errors: {error_count}")
