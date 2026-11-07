"""Records the voice of every line in ad_scripts.py with open neural voices whose licenses allow commercial use:
Kokoro-82M (Apache 2.0) in English, Chatterbox Multilingual (MIT) in German. Each take is checked by Whisper: a take
whose words don't match the script is recorded again. Writes <out>/<ad>-<language>-<n>.wav and timings.json, with each
word's time for the captions.

Needs: pip install kokoro chatterbox-tts openai-whisper soundfile "setuptools<80"
Run: python ad_voices.py /tmp/dwvid/voice [ad] [language]
"""

import difflib
import json
import re
import sys
from pathlib import Path

import numpy as np
import soundfile as sf
import torch
import torchaudio.functional as F
import whisper

from ad_scripts import ADS, line_text, shown, spoken

RATE = 44100
ENGLISH_VOICE = "af_heart"
# Three sentences by Thorsten Müller from Thorsten-Voice (TV-24kHz-Neutral, CC BY 4.0), so the German voice speaks with
# a native accent.
GERMAN_REFERENCE = Path(__file__).resolve().parent / "Voices" / "thorsten-reference.wav"


NUMBERS = re.compile(r"^(\d+|.*(hundert|zehn|zig|ßig|prozent|dollar|percent|hundred|thirty|fifteen|ten|one|three)\w*|a|m)$")


def words(text):
    """The words to compare, without numbers, which the voice says and Whisper writes as digits."""
    found = [w for w in re.findall(r"[\wäöüß']+", text.lower()) if not NUMBERS.match(w)]
    return ["dippy" if w.startswith("dipp") else w for w in found]


def match(a, b):
    return difflib.SequenceMatcher(None, words(a), words(b)).ratio()


def trimmed(audio, rate):
    """Without the silence around the words, and a short fade so takes don't click."""
    level = np.abs(audio)
    loud = np.where(level > level.max() * 0.03)[0]
    if len(loud):
        audio = audio[max(0, loud[0] - int(0.04 * rate)):loud[-1] + int(0.12 * rate)]
    fade = int(0.01 * rate)
    audio[:fade] *= np.linspace(0, 1, fade)
    audio[-fade:] *= np.linspace(1, 0, fade)
    return audio


def without_tail(text, audio, heard):
    """Chatterbox sometimes adds a syllable or two after the sentence. Cut the take right after the script's last
    word, as Whisper heard it."""
    said = [w for segment in heard["segments"] for w in segment.get("words", [])]
    script = re.findall(r"[\wäöüß']+", text.lower())
    if not said or not script:
        return audio, heard
    last = script[-1]
    ends = [i for i, w in enumerate(said)
            if difflib.SequenceMatcher(None, re.sub(r"[^\wäöüß']", "", w["word"].lower()), last).ratio() > 0.7]
    if not ends:
        return audio, heard
    # The match nearest to where the script ends, not a look-alike word in the tail.
    end = min(ends, key=lambda i: abs(i - (len(script) - 1)))
    if end == len(said) - 1:
        return audio, heard
    keep = said[:end + 1]
    cut = int(min(len(audio) / RATE, keep[-1]["end"] + 0.12) * RATE)
    audio = audio[:cut].copy()
    fade = int(0.03 * RATE)
    audio[-fade:] *= np.linspace(1, 0, fade)
    return audio, {"text": "".join(w["word"] for w in keep), "segments": [{"words": keep}]}


def tightened(audio, rate, longest=0.2):
    """Pauses inside a line no longer than a fifth of a second, so the ads keep their pace."""
    level = np.convolve(np.abs(audio), np.ones(int(0.01 * rate)) / int(0.01 * rate), mode="same")
    quiet = level < level.max() * 0.02
    keep = np.ones(len(audio), dtype=bool)
    start = None
    for i, q in enumerate(np.append(quiet, False)):
        if q and start is None:
            start = i
        elif not q and start is not None:
            if i - start > longest * rate:
                keep[start + int(longest * rate / 2):i - int(longest * rate / 2)] = False
            start = None
    return audio[keep]


class Voices:
    def __init__(self):
        self.kokoro = self.chatterbox = None
        self.listener = whisper.load_model("small")

    def english(self, text):
        if self.kokoro is None:
            from kokoro import KPipeline
            self.kokoro = KPipeline(lang_code="a", repo_id="hexgrad/Kokoro-82M")
        parts = [audio for _, _, audio in self.kokoro(text, voice=ENGLISH_VOICE, speed=1.0)]
        return np.concatenate([np.asarray(p) for p in parts]).astype(np.float32), 24000

    def german(self, text):
        if self.chatterbox is None:
            from chatterbox.mtl_tts import ChatterboxMultilingualTTS
            device = "mps" if torch.backends.mps.is_available() else "cpu"
            self.chatterbox = ChatterboxMultilingualTTS.from_pretrained(device=device)
        wav = self.chatterbox.generate(text, language_id="de", audio_prompt_path=str(GERMAN_REFERENCE), exaggeration=0.55,
                                       cfg_weight=0.3, temperature=0.7)
        return wav.squeeze().cpu().numpy().astype(np.float32), self.chatterbox.sr

    def record(self, text, language):
        best = None
        for attempt in range(3):
            audio, rate = self.english(text) if language == "en" else self.german(text)
            audio = F.resample(torch.from_numpy(audio), rate, RATE).numpy()
            audio = trimmed(audio, RATE)
            audio = tightened(audio, RATE)
            heard = self.listener.transcribe(F.resample(torch.from_numpy(audio), RATE, 16000).numpy(), language=language,
                                             word_timestamps=True)
            audio, heard = without_tail(text, audio, heard)
            score = match(text, heard["text"])
            take = (score, audio, heard)
            if best is None or score > best[0]:
                best = take
            if score >= 0.85 or language == "en":
                break
        return best


def main(out, only=None, only_language=None):
    out.mkdir(parents=True, exist_ok=True)
    timings_path = out / "timings.json"
    timings = json.loads(timings_path.read_text()) if timings_path.exists() else {}
    voices = Voices()
    for name, ad in ADS.items():
        if only and name != only:
            continue
        for language in ("en", "de"):
            if only_language and language != only_language:
                continue
            key = f"{name}-{language}"
            entries = []
            for n, line in enumerate(ad["lines"]):
                text = line_text(line, language)
                score, audio, heard = voices.record(spoken(text), language)
                peak = np.abs(audio).max() or 1
                audio = audio / peak * 0.89
                path = out / f"{key}-{n}.wav"
                sf.write(path, audio, RATE)
                said = [{"word": w["word"].strip(), "start": w["start"], "end": w["end"]}
                        for segment in heard["segments"] for w in segment.get("words", [])]
                entries.append({"file": path.name, "seconds": len(audio) / RATE, "caption": shown(text), "heard": said})
                print(f"{key} {n} {score:.2f} | {heard['text'].strip()}", flush=True)
            timings[key] = entries
            timings_path.write_text(json.dumps(timings, ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main(Path(sys.argv[1]), sys.argv[2] if len(sys.argv) > 2 else None, sys.argv[3] if len(sys.argv) > 3 else None)
