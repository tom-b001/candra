# Hex transcript format

What Candra reads from `~/Documents/Hex Meetings/*.md`. Taken from a real transcript
(`CandraCore/Tests/CandraCoreTests/Fixtures/real-transcript.md`, names changed). Candra only reads.

```
# Meeting — 9:30 AM

- **Date:** Thursday, November 26, 2026, 9:30 AM
- **Duration:** 21:25

## Transcript

**You** · 00:11
Morning

**Them** · 00:23
Morning. Morning
```

- **Title:** the first H1 line. Hex's default is `Meeting — <start time>`.
- **Date:** `- **Date:** <weekday>, <month> <day>, <year>, <h:mm> AM|PM`, in the Mac's local time
  zone (the header has no zone).
- **Duration:** `- **Duration:** mm:ss`, or `h:mm:ss` for long meetings.
- **Transcript:** a `## Transcript` section of turns. A turn is `**You** · mm:ss` or
  `**Them** · mm:ss` (`h:mm:ss` for turns past an hour), then its text. The text is every line
  after the header line up to the next turn header, without leading and trailing blank lines;
  inner line breaks are kept. A transcript with no `## Transcript` section, or no turns in it,
  has zero turns.
- **File name:** `<yyyy-MM-dd> <HHmm> <title>.md`. Candra doesn't depend on it.
- A markdown file without a parsable `Date` and `Duration` header line is not a transcript.
