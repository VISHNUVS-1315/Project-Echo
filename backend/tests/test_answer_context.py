import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from answer_context import prepare_evidence, extractive_report


def record(id, title, content, **extra):
    return dict(id=id, title=title, content=content, project='Forge', **extra)


def test_selected_project_summary_needs_no_keyword_overlap_and_orders_updates():
    records = [record('1','Frame decision','Steel frame selected.', date_recorded='2026-12-01'),
               record('2','Test update','Weight issue remains pending. Owner: Vishnu; update CAD by Friday.', date_recorded='2026-12-05')]
    passages, coverage = prepare_evidence('Give full details and summarize', records, project='Forge')
    assert [p['record_id'] for p in passages] == ['2','1']
    report = extractive_report(passages, coverage)
    assert 'Weight issue remains pending.' in report
    assert 'Owner: Vishnu' in report
    assert '[Test update]' in report
    assert coverage['records_reviewed'] == 2


def test_long_document_retains_late_owner_and_context_limit_is_honest():
    text = ('Frame design uses steel tubing. '*90) + 'Owner: Kavya. Kavya will update the bracket drawing tomorrow.'
    passages, coverage = prepare_evidence('Frame design details', [record('1','Frame design',text)])
    assert any('Owner: Kavya' in p['passage'] for p in passages)
    assert coverage['partial'] is False
    records = [record(str(i),'Frame design',text*10) for i in range(30)]
    passages, coverage = prepare_evidence('Summarize', records, project='Forge')
    assert len(passages) <= 24
    assert sum(len(p['passage']) for p in passages) <= 24000
    assert coverage['partial'] is True


def test_missing_owner_is_explicit_and_author_is_not_assigned():
    passages, coverage = prepare_evidence('summarize', [record('1','Review by Priya','Author: Priya. The frame has a weight issue.')], project='Forge')
    report = extractive_report(passages, coverage)
    assert 'Owner not assigned' in report
    assert 'Priya must' not in report


def test_followup_uses_user_topic_without_assistant_claims():
    records = [record('1','Frame design','Steel frame design. Owner: Hari.'),record('2','Payment','Payment issue. Owner: Bank.')]
    history = [{'role':'user','content':'Tell me about the frame design'}, {'role':'assistant','content':'Payment Bank'}]
    passages, _ = prepare_evidence('Who should update it?',records,history)
    assert {p['record_id'] for p in passages} == {'1'}


def test_unrelated_question_does_not_trigger_workspace_dump():
    passages, _ = prepare_evidence('Weather in Tokyo?', [record('1','Frame design','Steel tubing selected.')])
    assert passages == []


def test_detailed_topic_query_does_not_require_report_words_in_document():
    passages, _ = prepare_evidence('Give full details about frame', [record('1','Frame','Steel tubing selected.')])
    assert passages[0]['record_id'] == '1'


def test_pending_action_does_not_hide_missing_owner():
    passages, coverage = prepare_evidence('summarize', [record('1','Frame review','Action: update the CAD drawing. Due: Friday.')], project='Forge')
    report = extractive_report(passages, coverage)
    assert 'Owner not assigned in the retrieved evidence.' in report
    assert 'Action: update the CAD drawing.' in report
