"""Backstop safety scan for client-written notes (prompt section 9).

Deliberately errs towards flagging. It is a backstop, not a clinical triage tool:
a match means "show emergency guidance and alert the coach", never "diagnose".
"""

import re

PATTERNS = {
    "self_harm": re.compile(
        r"\b(suicid\w*|kill(ing)? (myself|me)|end (my life|it all)|hurt(ing)? myself|harm(ing)? myself|"
        r"self[- ]?harm\w*|don'?t want to (live|be here)|no reason to live|better off dead)\b", re.I),
    "emergency": re.compile(
        r"\b(chest pains?|faint(ed|ing)?|passed out|collapsed|can'?t breathe|cannot breathe|"
        r"short(ness)? of breath|severe(ly)? breathless\w*|very confused|confusion)\b", re.I),
    "harm_from_others": re.compile(
        r"\b((he|she|they|someone|partner|husband|wife|boyfriend|girlfriend) "
        r"(hit|hits|hurt|hurts|beat|beats|threaten\w*) me|not safe at home|afraid (of|to go) home)\b", re.I),
}

CLIENT_MESSAGE = ("If you are in danger or this is an emergency, contact local emergency services now. "
                  "For thoughts of self-harm, reach a crisis line or someone you trust right away.")
COACH_BANNER = "This check-in may describe an urgent safety concern. Follow your escalation procedure."
NO_PROCEDURE = "No escalation procedure is configured — contact the program administrator."


def scan(text):
    """Return the matched concern kinds for a note (empty list when nothing matches)."""
    if not text:
        return []
    return [kind for kind, pattern in PATTERNS.items() if pattern.search(text)]
