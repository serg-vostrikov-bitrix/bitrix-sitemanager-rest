# Agent Rules

This file gives the rules for every agent that works in this repository.
Agents read this file before they start a task.

## Documentation Is Written in ASD-STE100 Style (Required)

Every specification and every technical document follows **ASD-STE100
Simplified Technical English** at about 80 %. This covers this file, OpenSpec
and Comet artifacts (`proposal.md`, `design.md`, `tasks.md`,
`specs/**/spec.md` under `docs/openspec/`), design docs and verification
reports. "80 %" means: apply the writing rules strictly, but do not limit the
vocabulary to the STE dictionary — project terms, Bitrix24 method names and
code identifiers stay as they are.

Apply these rules:

- **One topic per sentence.** Procedural sentences: 20 words or fewer.
  Descriptive sentences: 25 words or fewer.
- **One topic per paragraph**, six sentences or fewer.
- **Active voice.** Name who does the action: "The proxy rejects the
  request", not "The request is rejected".
- **Instructions use the imperative**: "Send the token", not "The token
  should be sent".
- **One word, one meaning.** Use the same term for the same thing in the
  whole document. Do not use synonyms for variety.
- **Simple verb tenses**: present, simple past, simple future. Do not use
  "-ing" forms as verbs, and do not hide a verb in a noun ("validate", not
  "perform validation of").
- **No ambiguous words**: no "etc.", "and/or", "appropriate", "properly",
  "as needed". Write the actual list or the actual condition.
- **Write out conditions and numbers.** "If the token expires, the server
  returns 401", not "handle expiry gracefully".
- **Short noun clusters**: three words or fewer; split longer ones with a
  preposition.

OpenSpec keywords keep their required form: `SHALL`, `MUST`,
`WHEN` / `THEN` in scenarios. A requirement is still one testable
statement.

## Division of Work Between Models (Required)

The main session model and a subagent model do different work.

| Work | Who does it |
|---|---|
| Planning, design, task breakdown | Main session model |
| Code and tests | Subagent: GPT Luna |
| Review and acceptance of subagent results | Main session model |

Apply these rules:

- **Delegate all code and test writing** to a GPT Luna subagent. Do not
  write production code or tests in the main session.
- **Select the reasoning effort by task complexity:**
  - Use `low` for a change in one file with a clear specification.
  - Use `medium` for a change in two or more files, a new module, or a
    change with unclear edge cases.
- **Give the subagent a complete brief.** Include the goal, the files to
  change, the acceptance criteria and the test command.
- **Check every subagent result** in the main session. Read the diff and run
  the tests before you accept the result.
- **If the result fails the check**, send a new brief with the defects to a
  new subagent run. Fix a defect in the main session only if the fix is one
  line or shorter.
