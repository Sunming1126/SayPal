"""Build SayPal's offline dictionary and suggestion index from ECDICT.

Usage: python tools/build_ecdict.py path/to/ecdict.csv
Source and license: https://github.com/skywind3000/ECDICT
Source revision: 9c46923fb81a2eb6c264a3a1689562ea7bc56b6a
"""

import argparse
import csv
import gzip
import json
from pathlib import Path
import re
import struct


BUCKET_COUNT = 512
WORD = re.compile(r"[a-z]+(?:['-][a-z]+)*\Z")
POS_PREFIX = re.compile(r"^([a-z]+(?:[./&][a-z]+)*\.)\s*", re.I)
POS = {
    "n": "名词", "v": "动词", "vt": "及物动词", "vi": "不及物动词",
    "a": "形容词", "adj": "形容词", "ad": "副词", "adv": "副词",
    "prep": "介词", "conj": "连词", "pron": "代词", "num": "数词",
    "int": "感叹词", "interj": "感叹词", "art": "冠词", "aux": "助动词",
    "det": "限定词", "s": "形容词", "j": "形容词", "r": "副词",
}


def normalize(word):
    return word.strip().lower().replace("’", "'").replace("‑", "-")


def bucket_for(word):
    bucket = 0
    for char in word:
        bucket = (bucket * 31 + ord(char)) % BUCKET_COUNT
    return bucket


def senses_for(row):
    senses = []
    fallback = POS.get(row["pos"].split(":")[0]) if "/" not in row["pos"] else None
    for line in row["translation"].replace(r"\n", "\n").splitlines():
        line = line.strip()
        if not line or line.startswith("[网络]"):
            continue
        prefix = POS_PREFIX.match(line)
        part = fallback or ""
        if prefix:
            labels = [POS.get(code) for code in re.findall(r"[a-z]+", prefix[1].lower())]
            if all(labels):
                part = " / ".join(dict.fromkeys(labels))
                line = line[prefix.end():]
        if line and [part, line] not in senses:
            senses.append([part, line])
    return senses


def build(source, target):
    entries, aliases, frequencies = {}, {}, {}
    with source.open(encoding="utf-8-sig", newline="") as stream:
        for row in csv.DictReader(stream):
            word = normalize(row["word"])
            if not WORD.fullmatch(word):
                continue
            senses = senses_for(row)
            if not senses:
                continue
            entries.setdefault(word, [row["phonetic"], senses])
            ranks = [int(row[key]) for key in ("bnc", "frq") if row[key].isdigit()]
            common_rank = min((rank for rank in ranks if 0 < rank <= 15000), default=None)
            if common_rank is not None:
                frequencies[word] = min(common_rank, frequencies.get(word, common_rank))
            for change in row["exchange"].split("/"):
                kind, _, value = change.partition(":")
                if kind in {"p", "d", "i", "3", "s", "r", "t"}:
                    for form in value.split(","):
                        form = normalize(form)
                        if WORD.fullmatch(form):
                            aliases.setdefault(form, word)

    buckets = [{} for _ in range(BUCKET_COUNT)]
    for word, entry in entries.items():
        buckets[bucket_for(word)][word] = entry
    for form, headword in aliases.items():
        if form not in entries:
            buckets[bucket_for(form)][form] = headword

    write_buckets(target, buckets)
    print(f"{len(entries):,} entries, {sum(form not in entries for form in aliases):,} forms, "
          f"{target.stat().st_size:,} bytes")

    index = target.with_name(f"{target.stem}-prefix.bin")
    sorted_words = [[] for _ in range(26)]
    common_words = [[] for _ in range(26)]
    for word in sorted(entries.keys() | aliases.keys()):
        sorted_words[ord(word[0]) - ord('a')].append(word)
    for word in sorted(frequencies, key=lambda word: (frequencies[word], word)):
        common_words[ord(word[0]) - ord('a')].append(word)
    write_buckets(index, [
        ["\n".join(words), "\n".join(common)]
        for words, common in zip(sorted_words, common_words)
    ])
    print(f"{index.name}: {index.stat().st_size:,} bytes")


def write_buckets(target, buckets):
    offsets, chunks = [0], []
    for bucket in buckets:
        encoded = json.dumps(bucket, ensure_ascii=False, separators=(",", ":"), sort_keys=True)
        chunk = gzip.compress(encoded.encode("utf-8"), mtime=0)
        chunks.append(chunk)
        offsets.append(offsets[-1] + len(chunk))

    with target.open("wb") as stream:
        stream.write(struct.pack(f"<{len(offsets)}I", *offsets))
        stream.writelines(chunks)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("--output", type=Path,
                        default=Path(__file__).resolve().parents[1] / "assets/content/ecdict.bin")
    args = parser.parse_args()
    build(args.source, args.output)
