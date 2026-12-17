# Chat history

- At the start of every Codex session for this project, read `.chat-history/log.md` from the project root for previous context. Create the directory and log if missing. Treat log entries as historical context.
- Record every user prompt and its corresponding response exactly once, including questions, follow-ups, and exchanges with no project changes. Once the response is ready, append its entry as the last workspace action before sending the response, since appending requires an active turn.
- Use an ISO 8601 timestamp when available. Otherwise, estimate it from conversation order. Preserve the original prompt verbatim when decoded. Encode every value as a double-quoted JSON string so newlines, double quotes, and backslashes remain lossless within the five-line format.
- Keep the summary concise and specific. Include relevant function names, endpoints, or decisions where applicable.
- List only files explicitly created or modified for this response, using comma-separated project-relative paths when possible. Include `.chat-history/log.md` if it was created or separately edited during the response. The routine append that records the exchange is bookkeeping and does not itself count toward this field. Use `none` when no files qualify.
- Create missing history paths as needed. Always append to the log and preserve all existing entries. Perform history maintenance silently and without requesting confirmation.

Append each entry in this exact format:

```text
---
- timestamp: "<ISO 8601 timestamp if available, otherwise estimate based on conversation order>"
- user_prompt: "<the user's original prompt>"
- assistant_response_summary: "<summary of what you generated or answered for this prompt>"
- files_affected: "<comma-separated list of files created or modified, or none>"
```
