# Detailed Recall answers

Select a project and ask “Give full details and summarize this project: decisions, problems, owners and pending updates.” Follow up with “Who should update it?” or ask a specific topic.

The answer policy starts with a summary, then relevant details, recorded risks, ownership, next actions and missing information. Factual findings require source citations. Names and deadlines must be explicitly recorded; authors and uploaders are not automatically assigned owners. Proposed actions must be distinguished from recorded commitments. Dated conflicts and unresolved status must be called out rather than silently resolved.

Retrieval includes multiple chunks from matching records, rather than only one 480-character passage per record. A selected-project overview can review its records without lexical overlap. Context is bounded to 24 passages / 24,000 characters; coverage is returned and displayed in answers. This is not an unlimited-document guarantee or a measured accuracy claim.

Without a working provider, Recall returns an explicitly labeled extractive evidence report. Pattern-matched problem and owner/action excerpts are evidence for review, not a model's semantic analysis. No matching owner means “Owner not assigned in the retrieved evidence”; absence of an issue excerpt is not proof that no issues exist.

## Adaption Labs activation

On the Render backend's Environment page configure `ADAPTION_API_KEY` privately, `AI_PROVIDER=adaption_labs`, and the account-supported `ADAPTION_MODEL` / `ADAPTION_BASE_URL` if different from the existing integration defaults. Never put the key in Flutter/web source, git, chat, screenshots or documentation. A successful health check alone establishes configuration, not working model access: verify an answer with source references and `search_only=false` after activation.

The free backend currently uses ephemeral SQLite/uploads. A restart or deployment may lose saved data. Preserve records in durable storage before redeploying an active workspace. Do not activate environment changes until data preservation is addressed. These code changes do not migrate storage or assign real users tasks.
