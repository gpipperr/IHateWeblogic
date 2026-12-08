# Documentation style: how the pages of this repository are written

One set of rules for everybody who writes or changes a Markdown page of this
repository, human or model. Read it before you write, and go through the
questions at the end before the page is done.

**Scope.** The rules hold for the English Markdown pages: `docs/`,
`80-FMW-Architecture/`, the module READMEs and `09-Install/docs/`. They do not
hold for the German customer cookbooks (plain ASCII text files with their own
rules: a blank line after each command, `Erwartet:` for the expected output,
`PRUEFEN:` for a step that has not run yet) and not for the author's German
articles on pipperr.de.

## Who reads the page

The reader is an administrator with basic knowledge of the product. He has not
seen the work session, the customer environment, or the other pages. He reads
the page because he has to decide or do something: patch or not, safe or not,
which step comes next. Write so that he can do that with this page alone.

- Explain every internal term at its first use on the page, in half a sentence
  or with a link: script names, report names, Oracle note numbers, "collector",
  "cookbook", "rule list", version stamps such as `2026-12-07.2`. Terms that
  are obvious inside the project are unknown outside it.
- When the page states a condition of a host (a package version, a setting),
  also state the verdict the reader wants (patched or not, with date). If the
  verdict is not known, write that it is open and which command answers it.

## Voice and tone

A practitioner writes for practitioners. No marketing, no warm-up, no
enthusiasm. This sentence sets the tone: "Oracle Text is one of the gems among
the options of the Oracle database." It has an opinion, and it is still calm.

- The first sentence of a page and of a section is a statement, not an
  introduction.
- History fits in one sentence, not in a paragraph.
- No generic adjectives: powerful, seamless, robust, mighty, innovative,
  exciting. Say what the thing does.
- Do not polish a sentence that is clear. A sentence that stumbles a little but
  says the right thing stays. It may sound like somebody who thinks while he
  types.

## Word register

Admin to admin, not a textbook. Take the plain word.

| Too smooth | Better |
|---|---|
| is required | must, needs |
| it is recommended | is the better way, makes sense |
| ensures | makes sure |
| enables, allows to | the direct verb ("with this you can ...") |
| utilize | use |
| in order to | to |

## Rhythm and sentences

- One statement per sentence.
- The length of the sentences may differ a lot. A short sentence after two long
  ones is not a mistake. Text in which every sentence has the same length and
  every transition is smooth reads as machine text.
- Short opening sentence, then the context, then the detail.

Good:

> Since 19c there is the parameter WALLET_ROOT. It replaces the old sqlnet.ora
> method and sets the wallet path in the database itself.

Bad:

> In the modern world of database development it is important to note that
> Oracle introduced a new, powerful method to manage wallets with version 19c.

## Phrases not to use

- "It is important to note that ..."
- "In today's world of ..."
- "Furthermore", "Moreover", "In addition" as the start of a paragraph
- "This allows us to ...", "With this we have ..."
- "In this article I show ...", "Today we look at ..."
- a closing sentence that only repeats the paragraph

## Evidence

A page marks its statements as **confirmed (code)**, **confirmed (live)**,
**documented**, **assumption** or **open** (table in
[README.md](README.md)). Keep them apart strictly, because the customer
reports copy from these pages. **confirmed (code)** only for what was read
from the shipped code itself (bytecode, script), with the file named.

- **documented** only for what the named source says itself. A conclusion drawn
  from a source ("relevant when `aio` is set") is an **assumption** until the
  vendor advisory has been read. When two sources describe a condition
  differently, quote both and mark the row.
- Attribute a number to the source that actually gives it. For CVSS give the
  value, the version of the scale and who rated it. Different sources often
  quote different scales for the same CVE.
- Translate severity words into what can happen and under which precondition
  (denial of service, code execution only without ASLR ...). "critical" alone
  causes alarm in a customer report.
- Every count ("inside the range of 32 advisories") says what is counted and
  can be reproduced from a list or rule on the page. Recount before writing it.
  With version ranges, check release lines one by one: a fix in a stable line
  makes a plain range compare wrong.
- A gap is written as **open** with what is needed to close it. Never fill a
  gap with a plausible guess, and never explain an abbreviation you have not
  seen explained.

## Consistency inside the page

- When the page states a principle ("for the Linux package the OS advisories
  decide, not the version"), every later table and sentence has to follow it.
  Separate "this feature opens a path" from "this CVE applies": the second also
  needs the version in the vulnerable range or an open OS advisory.
- A qualifier that holds for several rows of a table stands in every one of
  them ("not on Windows" for all HTTP/3 rows, not only the first).
- Give absolute words a scope: "the only process **of the middleware stack**
  that listens", not "the only process that listens".
- Content stands under the heading that fits. A point that holds for both
  platforms does not sit in a section named "Windows extras" without saying so.

## Structure

- Prose for explanations and for how things hang together.
- Tables for comparisons, numbered lists for steps. Bullet lists only for
  definitions, options, parameters and error codes.
- An example stands right at the term it belongs to.
- Link to the page that explains a topic. Do not explain it a second time. An
  internal term still gets its half sentence or its link at first use (section
  "Who reads the page").
- A section is built like this: a statement that hits the point, one sentence
  of context if it is needed, then the detail or the example. No sentence at
  the end that repeats the section.
- Do not change existing headings without need: other pages link to their
  anchors. If a heading changes, search the repository for the old anchor.

## Procedures

- Every step can be carried out in the order written. If something has to be
  renamed before something is copied, the rename comes first in the sentence.
- A verification step must not be circular. "Compare the hash with a host that
  is already checked" does not say who checked the first one: name the primary
  check (signature), then the shortcut.
- Say what happens to data at a switch and at a delete (logs, temp files,
  certificates), and what a test does **not** cover (for example absolute
  paths that still point to the old directory).
- Every change procedure ends with the check and the way back.

## Diagrams

Arrows show the real path of a request. Before finishing an ASCII diagram,
read it as a stranger: a box drawn below another box reads as "is called by
it". Targets of the same component stand in one row under that component.

## Typography

| Rule | Write | Not |
|---|---|---|
| Dash in a sentence | a colon, a comma or a new sentence | the em dash, the en dash |
| En dash | only in version ranges (`1.21.4 – 1.31.9`) and in existing headings | as a pause in body text |
| Hyphen | in compound words ("read-only") | as a replacement for the dash |
| Omission | `...` (three dots) | the Unicode ellipsis |
| "means", "leads to" in body text | words: "so", "which means", "this gives" | an arrow sign |
| Arrow in tables, diagrams and code | `->` | other arrow characters |
| Bold | real key terms and the evidence markers | as a help for the structure |

## Code blocks

Always with the language of the block. Comments in English, and only where
they help to understand the command.

```sql
-- set the wallet path in the database
ALTER SYSTEM SET WALLET_ROOT='/opt/oracle/wallet' SCOPE=SPFILE;
```

## Sources

Only links that were opened while the page was written, primary source first,
with the date of the check. A link that was not opened is not added to a list
that says "all links checked".

## Before the page is done

Read the finished page once as the reader described above and answer:

1. Is the first sentence of the page and of every section a statement?
2. Is every internal term explained or linked?
3. Does every relevance statement carry the right evidence marker?
4. Does every number have its source, scale and a reproducible count?
5. Do the tables agree with the principles stated in the text?
6. Can every procedure be run top to bottom, with check and way back?
7. Is the page free of the phrases and adjectives listed above, and of closing
   sentences that only repeat?
8. Is the text over-polished? Does every sentence have the same length?
9. Is there an em dash, an en dash outside a version range, a Unicode ellipsis
   or an arrow in body text?
10. Which question will the reader ask next, and does the page answer it or
    mark it as open?

List what stayed open when you hand the page over, so that it can be closed or
given to a review by a second reader.

## Where the rules come from

Two sources were merged on 2026-12-08. The first is the review of the page
[nginx_windows.md](nginx_windows.md) on 2026-12-07, where a second model read
the finished page without any context: reader, evidence, consistency,
procedures, diagrams and sources come from there, and each of those rules names
the mistake it prevents. The second is the author's writing style for his
articles on pipperr.de: voice, word register, rhythm and the phrases not to
use.

Pages written before 2026-12-07 do not follow all of this yet. They are
reviewed after the current patch cycle and are not reworked on the side.
