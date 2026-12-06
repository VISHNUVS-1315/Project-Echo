"""Bounded, source-preserving context for detailed project answers."""

import re
from typing import Any, Dict, List, Optional, Sequence, Tuple

from retrieval import chunk_text, retrieve_passages

DETAIL = re.compile(
    r"\b(summary|summarize|summarise|overview|full details|everything|complete report|status report|handover|compare)\b|summar|full.?details|முழு|சுருக்க",
    re.I,
)
FOLLOWUP = re.compile(
    r"^(and |also |then |why\b|who\b|what about |what problems|what issues|what is still pending|pending|explain that|next actions|owners|summari|full details|athu|atha|ithu|itha)",
    re.I,
)
MAX_PASSAGES = 24
MAX_CONTEXT_CHARS = 24000


def _extract_location(passage: str) -> Optional[str]:
    matches = re.findall(r"\[(Page \d+|Slide \d+|Sheet: [^\]]+|\d{1,2}:\d{2}(?::\d{2})?)\]", passage or "")
    if not matches:
        return None
    if len(matches) == 1 or matches[0] == matches[-1]:
        return matches[0]
    return f"{matches[0]}–{matches[-1]}"


def prepare_evidence(
    question: str,
    records: Sequence[Dict[str, Any]],
    history: Optional[Sequence[Dict[str, str]]] = None,
    project: Optional[str] = None,
    scoped_to_records: bool = False,
) -> Tuple[List[Dict[str, Any]], Dict[str, Any]]:
    """Return bounded evidence plus explicit coverage; never broaden to another project."""
    detailed = bool(DETAIL.search(question))
    selected = bool(project and project.strip().lower() != "all projects")
    query = question
    if history and FOLLOWUP.search(question.strip()):
        prior = next((m.get("content", "") for m in reversed(history) if m.get("role") == "user"), "")
        query = f"{prior} {question}"

    search_query = re.sub(
        r"\b(give|please|tell|show|full|details|detailed|everything|complete|report|summary|summarize|summarise|overview|about|update|should|it|all|me|a|an|the|of|my|our)\b",
        " ",
        query,
        flags=re.I,
    )
    hits = retrieve_passages(search_query, records, history=history, top_k=12 if detailed else 8)

    if detailed and (selected or scoped_to_records or not search_query.strip()):
        chosen = sorted(records, key=lambda r: str(r.get("date_recorded") or r.get("date_added") or ""), reverse=True)
    elif scoped_to_records and not hits and records:
        chosen = sorted(records, key=lambda r: str(r.get("date_recorded") or r.get("date_added") or ""), reverse=True)
    else:
        ids = {h["record_id"] for h in hits}
        chosen = [r for r in records if r["id"] in ids]
        chosen.sort(key=lambda r: next((i for i, h in enumerate(hits) if h["record_id"] == r["id"]), len(hits)))

    hit_by_record = {h["record_id"]: h for h in hits}
    passages: List[Dict[str, Any]] = []
    seen_texts = set()
    used = 0

    def _add_passage(rec: Dict[str, Any], text: str, score: float) -> None:
        nonlocal used
        key = (rec["id"], text)
        if key in seen_texts:
            return
        if len(passages) >= MAX_PASSAGES or used + len(text) > MAX_CONTEXT_CHARS:
            return
        seen_texts.add(key)
        used += len(text)
        meta = rec.get("metadata") if isinstance(rec.get("metadata"), dict) else {}
        filename = rec.get("filename") or meta.get("original_filename")
        passages.append(
            {
                "record_id": rec["id"],
                "title": rec.get("title") or "Untitled record",
                "filename": filename,
                "location": _extract_location(text),
                "source_type": rec.get("source_type") or "note",
                "source_path": rec.get("source_path"),
                "project": rec.get("project"),
                "date_recorded": rec.get("date_recorded"),
                "date_added": rec.get("date_added"),
                "passage": text,
                "snippet": text[:240],
                "score": score,
            }
        )

    # First prioritize the highest-scoring retrieved passage per matched record
    # so late-page/late-slide details in long documents are never crowded out.
    for rec in chosen:
        hit = hit_by_record.get(rec["id"])
        if hit and hit.get("passage"):
            _add_passage(rec, hit["passage"], hit.get("score", 0))

    # Then round-robin remaining chunks across chosen records within budget
    queues = [(r, chunk_text(r.get("content") or r.get("title") or "", max_chars=1200, overlap=100)) for r in chosen]
    chunk_count = sum(len(chunks) for _, chunks in queues)
    for index in range(max((len(c) for _, c in queues), default=0)):
        for rec, chunks in queues:
            if index >= len(chunks):
                continue
            score = hit_by_record.get(rec["id"], {}).get("score", 0)
            _add_passage(rec, chunks[index], score)

    coverage = {
        "records_in_scope": len(records),
        "records_matched": len(chosen),
        "records_reviewed": len({p["record_id"] for p in passages}),
        "passages_reviewed": len(passages),
        "partial": len(passages) < chunk_count,
        "scope": "selected_project" if selected and detailed else "matching_records",
    }
    return passages, coverage


def extractive_report(passages: Sequence[Dict[str, Any]], coverage: Dict[str, Any]) -> str:
    """Transparent evidence excerpts when a generative provider is unavailable."""
    def entries(pattern: str) -> str:
        found: List[str] = []
        for p in passages:
            for sentence in re.split(r"(?<=[.!?])\s+|\n+", p["passage"]):
                if re.search(pattern, sentence, re.I):
                    value = f"- {sentence.strip()} [{p['title']}]"
                    if value not in found:
                        found.append(value)
        return "\n".join(found[:8])

    summary = "\n".join(f"- {p['passage'][:500]} [{p['title']}]" for p in passages[:4])
    problems = entries(r"\b(problem|issue|risk|blocked|blocker|fail\w*|concern|pending|delay\w*|unresolved)\b")
    owners = entries(r"\b(owner|assigned|responsible|assignee)\b|\bwill update\b")
    actions = entries(r"\b(action|next step|must|needs? to|will update|to update|deadline|due)\b")
    return (
        "Search-only evidence report — live AI is unavailable. These are record excerpts, not a generated analysis.\n\n"
        "Summary / details\n"
        + summary
        + "\n\nRecorded problems / risks\n"
        + (problems or "No explicit problem statement identified in the retrieved excerpts; this does not confirm there are no problems.")
        + "\n\nRecorded owners\n"
        + (owners or "Owner not assigned in the available records.")
        + "\n\nRecorded updates / next actions\n"
        + (actions or "No explicit next action identified in the retrieved excerpts. Suggested follow-up: ask the project lead to record the responsible person, action and due date.")
        + "\n\nCoverage\n"
        + f"Reviewed {coverage['records_reviewed']} of {coverage['records_in_scope']} records in scope. "
        + ("Context limit reached; open source records for remaining details." if coverage["partial"] else "Only the selected project or matching records were reviewed.")
        + "\nMissing names, dates, completion status and causes must be confirmed from source records."
    )
