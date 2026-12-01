# Feedback format

The JSON the AI must return for a candor analysis (`Analyst` in `CandraCore`). Candra builds the
prompt (`docs/features/get-candor-feedback.md`) and asks for exactly this.

```json
{
  "overall": {
    "headline": "Named the delay plainly and offered to help",
    "summary": "You named the delay and asked what was blocking them."
  },
  "reliability": { "level": "high", "note": "A 1:1 with clear speaker labels." },
  "meetingType": "1:1",
  "moments": [
    {
      "timestamp": 130,
      "quote": "Can we agree a date?",
      "quadrant": "radical-candor",
      "why": "Specific and caring.",
      "care": 0.8,
      "challenge": 0.7,
      "pointer": "Name the date yourself."
    }
  ],
  "tips": ["Ask what stops them", "Agree the follow-up date"],
  "cantShow": "Tone and body language aren't in a transcript."
}
```

| Field | Rule |
|---|---|
| `overall.headline` | one short line (about 12 words at most) naming this meeting's pattern, non-empty; it must fit the moments (a mostly harsh meeting isn't called caring). Required in an answer; feedback saved before candra-8cn.8 has none and still loads |
| `overall.quadrant` | optional and ignored (any value): the verdict is the quadrant with the most moments, worked out by Candra (`docs/features/verdict-from-the-moments.md`) |
| `overall.summary` | one sentence of evidence, non-empty |
| `reliability.level` | `low`, `medium` or `high` |
| `reliability.note` | why, non-empty |
| `meetingType` | the AI's guess (1:1, stand-up, large hybrid…), non-empty text |
| `moments` | 1 or more (no upper limit), in transcript order |
| `moments[].timestamp` | seconds from the start; must equal the offset of one of the allowed turns for the analysed subject: You's turns, except echoes of the Them turn just before (`docs/features/discount-room-echoes.md`), for You; Them's turns for Them |
| `moments[].quote` | non-empty; approximate |
| `moments[].quadrant` | one of `radical-candor`, `ruinous-empathy`, `obnoxious-aggression`, `manipulative-insincerity` |
| `moments[].care`, `moments[].challenge` | numbers from 0 to 1, required; challenge is the horizontal axis (more is further right), care the vertical (more is higher). They place the moment's dot and are never shown |
| `moments[].quadrant` vs numbers | must agree: radical candor is care and challenge both above 0.5, ruinous empathy high care and low challenge, obnoxious aggression low care and high challenge, manipulative insincerity both below. Exactly 0.5 is on neither side and is rejected |
| `moments[].why` | non-empty |
| `moments[].pointer` | optional; left out when there is nothing useful to say (e.g. a moment that went well); `null`, empty or whitespace-only text counts as left out |
| `tips` | 2 or 3 non-empty strings |
| `cantShow` | one non-empty line on what the transcript can't show |

- No numeric score field (a moment's care and challenge only place it). Unknown extra fields are ignored.
- The answer may be wrapped in a markdown code fence, which Candra strips.
- Anything else breaks the contract and the whole answer is rejected (candra-bdv.3).
