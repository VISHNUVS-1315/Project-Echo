"""Hybrid passage retrieval and forgotten knowledge discovery for Recall."""

import math
import re
from collections import Counter
from typing import Any, Dict, List, Optional, Sequence, Tuple

STOPWORDS = {
    "a", "an", "and", "are", "as", "at", "be", "been", "being", "but", "by",
    "can", "could", "did", "do", "does", "for", "from", "had", "has", "have",
    "he", "her", "here", "him", "his", "how", "i", "if", "in", "into", "is",
    "it", "its", "me", "my", "no", "not", "of", "on", "or", "our", "out",
    "she", "should", "so", "some", "than", "that", "the", "their", "them",
    "then", "there", "these", "they", "this", "to", "us", "was", "we", "were",
    "what", "when", "where", "which", "who", "why", "will", "with", "would",
    "you", "your",
}


def normalize_text(text: str) -> str:
    """Collapse whitespace and lowercase text."""
    return re.sub(r"\s+", " ", (text or "").lower().strip())


def tokenize(text: str) -> List[str]:
    """Tokenize text into meaningful lowercase terms."""
    words = re.findall(r"[a-z0-9]+", (text or "").lower())
    return [w for w in words if len(w) > 1 and w not in STOPWORDS]


def stem_token(token: str) -> str:
    """Lightweight suffix normalization for English technical terms."""
    for suffix in ("ings", "ing", "ed", "ies", "es", "s", "tion", "ment", "ly"):
        if len(token) > len(suffix) + 2 and token.endswith(suffix):
            if suffix == "ies":
                return token[:-3] + "y"
            return token[: -len(suffix)]
    return token


def stemmed_tokens(text: str) -> List[str]:
    """Return stemmed meaningful tokens."""
    return [stem_token(t) for t in tokenize(text)]


def chunk_text(text: str, max_chars: int = 480, overlap: int = 80) -> List[str]:
    """Split document text into overlapping passages on sentence boundaries."""
    cleaned = re.sub(r"\s+", " ", (text or "").strip())
    if not cleaned:
        return []
    if len(cleaned) <= max_chars:
        return [cleaned]

    sentences = re.split(r"(?<=[.!?])\s+", cleaned)
    chunks: List[str] = []
    current = ""
    for sentence in sentences:
        if not sentence:
            continue
        if len(current) + len(sentence) + 1 <= max_chars:
            current = f"{current} {sentence}".strip()
        else:
            if current:
                chunks.append(current)
            if len(sentence) > max_chars:
                # Hard-split overly long sentence
                start = 0
                while start < len(sentence):
                    chunks.append(sentence[start : start + max_chars])
                    start += max_chars - overlap
                current = ""
            else:
                tail = current[-overlap:] if current and overlap > 0 else ""
                current = f"{tail} {sentence}".strip() if tail else sentence
    if current:
        chunks.append(current)
    return chunks


def build_contextual_query(
    question: str, history: Optional[Sequence[Dict[str, str]]] = None
) -> Tuple[str, List[str]]:
    """Combine current question with recent conversation context for follow-ups."""
    q_tokens = stemmed_tokens(question)
    context_tokens: List[str] = []
    if history:
        # Include recent user/assistant turns to resolve follow-ups like "What happened after that?"
        recent = list(history)[-4:]
        for msg in recent:
            content = msg.get("content") or ""
            context_tokens.extend(stemmed_tokens(content)[:12])

    # Weight current question terms higher than history terms
    combined = q_tokens * 2 + context_tokens
    return question.strip(), combined


def _extract_location(passage: str) -> Optional[str]:
    """Extract page, slide, sheet, or timestamp marker from a passage."""
    m = re.search(r"\[(Page \d+|Slide \d+|Sheet: [^\]]+|\d{1,2}:\d{2}(?::\d{2})?)\]", passage)
    return m.group(1) if m else None


def retrieve_passages(
    question: str,
    records: Sequence[Dict[str, Any]],
    history: Optional[Sequence[Dict[str, str]]] = None,
    top_k: int = 5,
) -> List[Dict[str, Any]]:
    """Rank record passages using BM25-inspired TF-IDF + title boost."""
    _, query_terms = build_contextual_query(question, history)
    q_direct = set(stemmed_tokens(question))
    if not query_terms:
        return []

    passages: List[Dict[str, Any]] = []
    for rec in records:
        title = rec.get("title") or ""
        content = rec.get("content") or ""
        chunks = chunk_text(content) or [title]
        for idx, chunk in enumerate(chunks):
            passages.append(
                {
                    "record_id": rec["id"],
                    "title": title,
                    "filename": rec.get("filename") or (rec.get("metadata") or {}).get("original_filename"),
                    "source_type": rec.get("source_type", "note"),
                    "source_path": rec.get("source_path"),
                    "project": rec.get("project"),
                    "date_recorded": rec.get("date_recorded"),
                    "date_added": rec.get("date_added"),
                    "chunk_index": idx,
                    "location": _extract_location(chunk),
                    "passage": chunk,
                    "tokens": stemmed_tokens(f"{title} {chunk}"),
                    "title_tokens": set(stemmed_tokens(title)),
                }
            )

    if not passages:
        return []

    n_docs = len(passages)
    avg_len = sum(len(p["tokens"]) for p in passages) / max(n_docs, 1)
    df: Counter = Counter()
    for p in passages:
        for t in set(p["tokens"]):
            df[t] += 1

    query_weights = Counter(query_terms)
    k1 = 1.5
    b = 0.75

    scored: List[Tuple[float, Dict[str, Any]]] = []
    for p in passages:
        tf = Counter(p["tokens"])
        doc_len = max(len(p["tokens"]), 1)
        score = 0.0
        matched_direct = 0
        for term, q_wt in query_weights.items():
            if term not in tf:
                continue
            idf = math.log((n_docs - df[term] + 0.5) / (df[term] + 0.5) + 1.0)
            freq = tf[term]
            bm25 = idf * (freq * (k1 + 1)) / (freq + k1 * (1 - b + b * (doc_len / max(avg_len, 1.0))))
            if term in p["title_tokens"]:
                bm25 *= 1.35
            if term in q_direct:
                matched_direct += 1
                bm25 *= 1.25
            score += bm25 * q_wt

        # Require meaningful direct overlap so a single incidental year/word doesn't falsely match
        min_required = 2 if len(q_direct) >= 3 else 1
        if score > 0 and (matched_direct >= min_required or (not q_direct and len(query_terms) > 0)):
            scored.append((score, p))

    scored.sort(key=lambda item: item[0], reverse=True)

    # Deduplicate by record_id while keeping best passage per record
    seen_records = set()
    results: List[Dict[str, Any]] = []
    for score, p in scored:
        if p["record_id"] in seen_records:
            continue
        seen_records.add(p["record_id"])
        results.append(
            {
                "record_id": p["record_id"],
                "title": p["title"],
                "filename": p.get("filename"),
                "location": p.get("location"),
                "source_type": p["source_type"],
                "source_path": p["source_path"],
                "project": p["project"],
                "date_recorded": p["date_recorded"],
                "date_added": p["date_added"],
                "snippet": p["passage"][:240] + ("..." if len(p["passage"]) > 240 else ""),
                "passage": p["passage"],
                "score": round(score, 4),
            }
        )
        if len(results) >= top_k:
            break

    return results


def find_forgotten_knowledge(
    new_title: str,
    new_content: str,
    existing_records: Sequence[Dict[str, Any]],
    exclude_id: Optional[str] = None,
    max_suggestions: int = 2,
) -> List[Dict[str, Any]]:
    """Surface relevant historical records when a new record/update is added."""
    candidates = [r for r in existing_records if r.get("id") != exclude_id]
    if not candidates:
        return []

    query = f"{new_title}. {new_content[:400]}"
    new_terms = set(stemmed_tokens(query))
    if len(new_terms) < 2:
        return []

    hits = retrieve_passages(query, candidates, top_k=max_suggestions)
    suggestions: List[Dict[str, Any]] = []
    for hit in hits:
        hit_terms = set(stemmed_tokens(f"{hit['title']} {hit['passage']}"))
        shared = sorted(new_terms.intersection(hit_terms))
        if len(shared) >= 2 and hit["score"] >= 0.8:
            suggestions.append(
                {
                    "record_id": hit["record_id"],
                    "title": hit["title"],
                    "project": hit["project"],
                    "date_recorded": hit["date_recorded"] or hit["date_added"],
                    "source_type": hit["source_type"],
                    "snippet": hit["snippet"],
                    "relevance_reason": (
                        f"Shares key context ({', '.join(shared[:4])}) with your newly added record."
                    ),
                }
            )
    return suggestions
