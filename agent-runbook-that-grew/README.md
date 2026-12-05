# The runbook every agent session read first, and added to, reached 1.45 MB in four weeks

You run many AI agent sessions against one set of standing instructions. One instruction says: before a risky change, read the runbook. Another says: at the end of every session, add what you learned to the runbook. Both sound like how a runbook stays useful.

Twenty-eight days later ours held 448 sections and 1.45 MB, about 350,000 tokens. "Read it first" had become impossible, so no session did, and the file had turned into a second session log. Each session only ever added a few kilobytes, which is why no single session could see the problem.

This folder is how we got it back to 24 KB in one sitting, and what keeps it there.

## The trap

An append-only file has writers and no editor. Nobody budgets the reader. The rule "write the lesson down at every wrap-up" produces one section per session, and a section is a story: what happened, in order, with the evidence. A reader who needs the rule has to dig it out of the story, 448 times.

## The method

1. **Read the leads, not the file.** The authors had already written the rule as the bold first sentence of each bullet. `extract_leads.py` prints every section title with its line number and every bold lead under it. For us that was 3,459 leads in 316 KB, 22% of the bytes, and it could be read in one sitting. Read the few core sections in full.

2. **Sort by recurrence, then by kind of work.** A rule that separate sessions re-learned five times goes in a part every reader takes. The rest go in short sections by kind of work (deploys, credentials, firewall, data writes, and so on), so a reader takes the common part plus one section. Our read went from 350,000 tokens to about 2,500.

3. **Freeze the old file where it is.** Do not move or rename it: older notes cite it. Change its "add to me" sentence in place, so that no line number moves, and make it read-only. A session that still carries the old instruction gets "permission denied", looks at the file, and finds the new rule on line 2.

4. **Point every kept line at its proof.** Each line in the new book ends with the line numbers of the archive sections behind it (`→ L1436 L1555`). `section.py` prints one section by line number, or lists the titles that match a word, so nobody reads the archive whole again.

5. **Put the cap in the path of every session.** `book_check.py` fails when the book is over its byte cap, when someone appended a dated section to it, when a pointer no longer lands on an archive heading, or when the archive's frozen note is gone. It prints nothing when all is well. We run it from the hook that prints each session's start banner, so a breach is one line in front of the very next session.

6. **Change the closing rule.** From "add a section" to "edit a line only when a rule changed, and take a weaker line out for each one you add". A session's story goes in that session's own handoff.

```sh
python3 extract_leads.py RUNBOOK.md > leads.txt          # step 1
python3 section.py RUNBOOK.md 1436                       # one section, by line
python3 section.py RUNBOOK.md firewall block             # titles that hold both words
python3 book_check.py --book BOOK.md --archive RUNBOOK.md --cap 24576 --frozen-mark "FROZEN 2026-12-05"
```

## What we checked before trusting it

- The checker was run against four broken copies first: an oversized book, a book with an appended dated section, a book with one pointer moved by a line, and an archive with no frozen note. It had to fail on each.
- After the two in-place edits, the list of every heading with its line number was compared with the list taken before. They were identical.
- A word-overlap pass compared each rule with the sections it points at and flagged the weak pairs for a hand read. It found one wrong pointer.

## What it does not do

The book was built from titles and bold leads, so a rule that lived only in a section's plain sentences can be missing. The book says so at its top, and says the archive section wins where the two disagree. And the cap is a seatbelt: it stops growth, it does not make anyone write a good line.
