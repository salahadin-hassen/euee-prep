"""Index exam PDFs posted in public Telegram channels, using TeleGlance.

t.me previews expose a document's name and size but never its bytes, so this
produces a worklist (CSV with post links), not the files themselves.

    pip install teleglance
    python tools/content_sources/index_channels.py --out papers.csv CHANNEL...
"""

from __future__ import annotations

import argparse
import asyncio
import csv
import re
import sys

from teleglance import ChannelPrivate, TeleGlanceClient

SUBJECTS = {
    "english": r"english",
    "mathematics": r"math",
    "sat": r"\bsat\b|aptitude|scholastic",
    "physics": r"physics",
    "chemistry": r"chemistry",
    "biology": r"biology",
    "geography": r"geography",
    "history": r"history",
    "economics": r"economics",
}
QUERIES = ["entrance exam", *("sat" if s == "sat" else s for s in SUBJECTS)]
FIELDS = ["channel", "message_id", "link", "title", "size", "subject", "year",
          "looks_like_exam", "caption"]


def classify(title: str) -> tuple[str, str, bool]:
    text = re.sub(r"[_\-.]+", " ", title.lower())
    subject = next((s for s, p in SUBJECTS.items() if re.search(p, text)), "")
    year = re.search(r"(?<!\d)(20[01]\d)(?!\d)", text)
    exam = bool(re.search(r"entrance|euee|matric|\buee\b|esslce", text)) and not re.search(
        r"chapter|content|tricks|note|guide|tip|model|mock|worksheet|common", text
    )
    return subject, year.group(1) if year else "", exam


async def index_channel(client, channel: str, limit: int, rows: dict) -> None:
    for query in QUERIES:
        try:
            async for message in client.search(channel, query, limit=limit):
                for media in message.media:
                    if media.type != "document":
                        continue
                    subject, year, exam = classify(media.title)
                    rows[(channel, message.id, media.title)] = {
                        "channel": channel,
                        "message_id": message.id,
                        "link": f"https://t.me/{channel}/{message.id}",
                        "title": media.title,
                        "size": media.extra or "",
                        "subject": subject,
                        "year": year,
                        "looks_like_exam": "yes" if exam else "no",
                        "caption": " ".join((message.text or "").split())[:200],
                    }
        except ChannelPrivate as error:
            print(f"{channel}: skipped: {error}", file=sys.stderr)
            return
        except Exception as error:  # keep the other queries' results
            print(f"{channel} / {query}: {type(error).__name__}: {error}", file=sys.stderr)


async def run(channels: list[str], limit: int) -> list[dict]:
    rows: dict = {}
    async with TeleGlanceClient() as client:  # default limit: 1 request/second
        await asyncio.gather(*(index_channel(client, c, limit, rows) for c in channels))
    return sorted(
        rows.values(),
        key=lambda r: (r["looks_like_exam"] != "yes", r["subject"], r["year"], r["channel"]),
    )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("channels", nargs="+")
    parser.add_argument("--limit", type=int, default=40, help="posts per query")
    parser.add_argument("--out", required=True)
    args = parser.parse_args()
    rows = asyncio.run(run(args.channels, args.limit))
    with open(args.out, "w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, FIELDS)
        writer.writeheader()
        writer.writerows(rows)
    print(f"{len(rows)} documents, {sum(r['looks_like_exam'] == 'yes' for r in rows)} likely exam papers")


if __name__ == "__main__":
    main()
