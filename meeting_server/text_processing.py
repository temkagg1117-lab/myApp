"""Offline, conservative transcript formatting and extractive meeting notes.

No text is sent to a cloud service. Rules only format text and copy supporting
sentences into meeting minutes; they do not invent speakers or decisions.
"""
from __future__ import annotations

import json
import os
import re
from urllib import request as urllib_request

_SPACE = re.compile(r"\s+")
_SENTENCES = re.compile(r"(?<=[.!?。！？])\s+")
_DECISION = re.compile(r"батал|шийд|шийдвэр|зөвшөөр|тогтоол|agreed|approved|decid", re.I)
_ACTION = re.compile(r"хийх|бэлтг|хариуц|гүйцэтг|илгээ|явуул|танилцуул|боловсруул|даалгавар|action item|will prepare|follow up", re.I)
_QUESTION = re.compile(r"\?|тодруул|асуулт|эргэлз|нээлттэй асуудал|clarif|question", re.I)


def _clean_whitespace(text: str) -> str:
    text = _SPACE.sub(" ", text).strip()
    return re.sub(r"\s+([,.;!?])", r"\1", text)


def format_segments(segments: list[dict]) -> tuple[str, str]:
    """Return raw transcript and paragraph-formatted transcript."""
    valid = []
    for segment in segments:
        s = _clean_whitespace(str(segment.get("text", "")))
        if s:
            valid.append((float(segment.get("start", 0)), float(segment.get("end", 0)), s))
    raw = " ".join(x[2] for x in valid)
    if not raw:
        return "", ""
    paragraphs = []
    paragraph = []
    length = 0
    previous_end = None
    for start, end, text in valid:
        if paragraph and (start - (previous_end or 0) >= 3 or length + len(text) > 420):
            paragraphs.append(" ".join(paragraph))
            paragraph, length = [], 0
        paragraph.append(text)
        length += len(text) + 1
        previous_end = end
    if paragraph:
        paragraphs.append(" ".join(paragraph))
    # Split unusually long segments on existing punctuation, without rewriting facts.
    result = []
    for p in paragraphs:
        if len(p) < 500:
            result.append(p)
            continue
        pieces = _SENTENCES.split(p)
        current = ""
        for piece in pieces:
            if current and len(current) + len(piece) > 350:
                result.append(current)
                current = ""
            current = (current + " " + piece).strip()
        if current:
            result.append(current)
    return raw, "\n\n".join(result)


def extract_minutes(clean_text: str) -> str:
    sentences = [_clean_whitespace(s) for s in _SENTENCES.split(clean_text.replace("\n", " "))]
    sentences = [s for s in sentences if len(s) > 5]

    def selected(pattern: re.Pattern, max_items: int = 6) -> list[str]:
        return list(dict.fromkeys(s for s in sentences if pattern.search(s)))[:max_items]

    def section(title: str, items: list[str]) -> str:
        return title + "\n" + ("\n".join("• " + s for s in items) if items else "Дурдаагүй")

    topics = [s for s in sentences if len(s) >= 18][:5]
    return "\n\n".join([
        "ХУРЛЫН ТЭМДЭГЛЭЛ (автомат, заавал нягтална)",
        section("Гол асуудлууд (эх бичвэрээс)", topics),
        section("Гарсан шийдвэр (болзошгүй, шалгана)", selected(_DECISION)),
        section("Хийх ажил (болзошгүй, шалгана)", selected(_ACTION)),
        section("Тодруулах зүйл", selected(_QUESTION)),
    ])


def rule_cleanup(segments: list[dict]) -> tuple[str, str, str | None]:
    raw, clean = format_segments(segments)
    if not raw:
        return "", "", None
    minutes = extract_minutes(clean)
    return clean, minutes, (
        "Цэгцлэлт локал дүрмээр хийгдсэн. Хурлын шийдвэр, хийх ажил, нэр, огноог "
        "эх бичлэгтэй заавал тулгаж шалгана уу."
    )


def optional_ollama(raw: str) -> tuple[str, str]:
    """Optional local-only LLM. Fails closed; callers fall back to rule cleanup."""
    if len(raw) > 12000:
        raise ValueError("Орон нутгийн AI-д текст хэт урт (12,000 тэмдэгтээс их).")
    model = os.getenv("OLLAMA_MODEL", "qwen2.5:3b")
    prompt = (
        'Монгол хурлын ярианы текстийг цэгцэл. ЗӨВХӨН JSON объект буцаа: '
        '{"cleanText":"...", "minutesText":"..."}. '
        'cleanText: цэг тэмдэг, догол мөрийг зас, нэр, тоо, огноо, утгыг өөрчилж БОЛОХГҮЙ. '
        'minutesText: "ХУРЛЫН ТЭМДЭГЛЭЛ", "Гол асуудлууд", "Гарсан шийдвэр", '
        '"Хийх ажил", "Тодруулах зүйл" гарчигтай. Эхэд байхгүй шийдвэр, хүн, хугацааг зохиохгүй; '
        'байхгүй бол "Дурдаагүй" гэж бич. Баталгаагүй зүйлийг баталгаа мэт бүү илэрхийл. '
        'Яригчийн нэрийг таамаглахгүй.\n\nЭХ БИЧВЭР:\n' + raw
    )
    payload = json.dumps({"model": model, "prompt": prompt, "stream": False, "format": "json"}).encode("utf-8")
    req = urllib_request.Request("http://127.0.0.1:11434/api/generate", data=payload,
                                 headers={"Content-Type": "application/json"}, method="POST")
    with urllib_request.urlopen(req, timeout=180) as response:
        answer = json.loads(response.read(1_000_000).decode("utf-8"))
    result = json.loads(answer.get("response", "{}"))
    clean = result.get("cleanText")
    minutes = result.get("minutesText")
    if not isinstance(clean, str) or not clean.strip() or not isinstance(minutes, str) or not minutes.strip():
        raise ValueError("Ollama JSON хариу дутуу")
    return clean.strip(), minutes.strip()
