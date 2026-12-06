"""Bounded, source-preserving context for detailed project answers."""
import re
from retrieval import chunk_text, retrieve_passages

DETAIL = re.compile(r'\b(summary|summarize|summarise|overview|full details|everything|complete report|status report)\b|summar|full.?details|முழு|சுருக்க', re.I)
FOLLOWUP = re.compile(r'^(and |also |then |what about |what problems|what issues|pending updates|next actions|owners|who |summari|full details|athu|atha|ithu|itha)', re.I)
MAX_PASSAGES = 24
MAX_CONTEXT_CHARS = 24000


def prepare_evidence(question, records, history=None, project=None):
    """Return bounded evidence plus explicit coverage; never broaden to another project."""
    detailed = bool(DETAIL.search(question))
    selected = bool(project and project.strip().lower() != 'all projects')
    query = question
    if history and FOLLOWUP.search(question):
        prior = next((m.get('content', '') for m in reversed(history) if m.get('role') == 'user'), '')
        query = f'{prior} {question}'
    # Remove request-format words so 'full details about frame' can match a
    # frame record without requiring the document to contain 'full details'.
    search_query = re.sub(r'\b(give|please|tell|show|full|details|detailed|everything|complete|report|summary|summarize|summarise|overview|about|update|should|it)\b', ' ', query, flags=re.I)
    hits = retrieve_passages(search_query, records, top_k=12 if detailed else 8)
    # A broad project summary can use the selected project's records even when
    # its wording has no lexical overlap with the saved content.
    if detailed and selected:
        chosen = sorted(records, key=lambda r: str(r.get('date_recorded') or r.get('date_added') or ''), reverse=True)
    else:
        ids = {h['record_id'] for h in hits}
        chosen = [r for r in records if r['id'] in ids]
        chosen.sort(key=lambda r: next((i for i,h in enumerate(hits) if h['record_id']==r['id']), len(hits)))
    passages, used = [], 0
    # Round-robin chunks gives each matching record a chance before expanding
    # long documents; unlike the old one-passage-per-record policy, late actions
    # and owners in a document can be included.
    queues = [(r, chunk_text(r.get('content') or r.get('title') or '', max_chars=1200, overlap=100)) for r in chosen]
    chunk_count = sum(len(chunks) for _, chunks in queues)
    for index in range(max((len(c) for _,c in queues), default=0)):
        for rec,chunks in queues:
            if index >= len(chunks):
                continue
            text = chunks[index]
            if len(passages) >= MAX_PASSAGES or used + len(text) > MAX_CONTEXT_CHARS:
                continue
            used += len(text)
            passages.append({
                'record_id': rec['id'], 'title': rec.get('title') or 'Untitled record',
                'source_type': rec.get('source_type') or 'note',
                'source_path': rec.get('source_path'), 'project': rec.get('project'),
                'date_recorded': rec.get('date_recorded'), 'date_added': rec.get('date_added'),
                'passage': text, 'snippet': text[:240], 'score': next((h['score'] for h in hits if h['record_id']==rec['id']),0),
            })
    coverage = {'records_in_scope': len(records), 'records_matched': len(chosen),
                'records_reviewed': len({p['record_id'] for p in passages}),
                'passages_reviewed': len(passages), 'partial': len(passages)<chunk_count,
                'scope': 'selected_project' if selected and detailed else 'matching_records'}
    return passages, coverage


def extractive_report(passages, coverage):
    """Transparent evidence excerpts when a generative provider is unavailable."""
    def entries(pattern):
        found = []
        for p in passages:
            for sentence in re.split(r'(?<=[.!?])\s+|\n+', p['passage']):
                if re.search(pattern, sentence, re.I):
                    value = f"- {sentence.strip()} [{p['title']}]"
                    if value not in found:
                        found.append(value)
        return '\n'.join(found[:8])
    summary = '\n'.join(f"- {p['passage'][:500]} [{p['title']}]" for p in passages[:4])
    problems = entries(r'\b(problem|issue|risk|blocked|blocker|fail\w*|concern|pending|delay\w*|unresolved)\b')
    owners = entries(r'\b(owner|assigned|responsible|assignee)\b|\bwill update\b')
    actions = entries(r'\b(action|next step|must|needs? to|will update|to update|deadline|due)\b')
    return ('Search-only evidence report — live AI is unavailable. These are record excerpts, not a generated analysis.\n\n'
            'Summary / details\n'+summary+'\n\nRecorded problems / risks\n'+
            (problems or 'No explicit problem statement identified in the retrieved excerpts; this does not confirm there are no problems.')+
            '\n\nRecorded owners\n'+
            (owners or 'Owner not assigned in the retrieved evidence.')+
            '\n\nRecorded updates / next actions\n'+
            (actions or 'No explicit next action identified in the retrieved excerpts. Suggested follow-up: ask the project lead to record the responsible person, action and due date.')+
            '\n\nCoverage\n'+f"Reviewed {coverage['records_reviewed']} of {coverage['records_in_scope']} records in scope. "+
            ('Context limit reached; open source records for remaining details.' if coverage['partial'] else 'Only the selected project or matching records were reviewed.')+
            '\nMissing names, dates, completion status and causes must be confirmed from source records.')
