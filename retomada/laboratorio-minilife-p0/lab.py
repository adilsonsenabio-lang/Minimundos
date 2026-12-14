"""MiniLife Intelligence Lab P0. Offline, pure validation, no model client."""
from dataclasses import dataclass
import json
import re

EVENTS = {"enjoyed", "unpleasant", "neutral", "unknown"}
LIKES = {"likes", "dislikes", "unknown"}
ENERGY = {"tired", "rested", "unknown"}
RECALL = {"enjoyed", "unpleasant"}
PROFILES = {
    "Acacia": "Voz sintética: observadora. Não transforme observação em desejo.",
    "Favo": "Voz sintética: curioso. Não transforme interesse em aceitação.",
}
FIELDS = ("emotion", "preference", "need", "intent", "memory")
NEUTRAL = dict(zip(FIELDS, ["unknown", "unknown", "unknown", "unknown", None]))

@dataclass(frozen=True)
class Memory:
    id: str
    actor: str
    activity: str
    outcome: str

@dataclass(frozen=True)
class Context:
    actor: str
    activity: str
    event: str
    preference: str
    energy: str
    memories: tuple = ()

def eligible(c):
    # Adapter contract: memories already belong to the active session; no save reads.
    pool = c.memories[:4]
    ids = [m.id for m in pool]
    return {m.id: m for m in pool
            if m.actor == c.actor and m.activity == c.activity
            and m.outcome in RECALL and isinstance(m.id,str)
            and re.fullmatch(r"[A-Za-z0-9_-]{1,24}",m.id) and ids.count(m.id) == 1}

def constrain(c, memory=None):
    if c.actor not in PROFILES or c.event not in EVENTS or c.preference not in LIKES or c.energy not in ENERGY:
        raise ValueError("invalid native context")
    emotion = {"enjoyed":"pleased", "unpleasant":"uneasy", "neutral":"neutral", "unknown":"unknown"}[c.event]
    need = {"tired":"rest", "rested":"none", "unknown":"unknown"}[c.energy]
    if need == "rest":
        intent = "pause"
    elif c.event == "unpleasant" or c.preference == "dislikes":
        intent = "hesitate"
    elif memory and memory.outcome == "unpleasant":
        intent = "hesitate"
    elif c.energy == "rested" and (c.preference == "likes" or c.event == "enjoyed" or memory):
        intent = "interested"
    else:
        intent = "unknown"
    return dict(zip(FIELDS, [emotion, c.preference, need, intent, memory.id if memory else None]))

def unique_keys(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError("duplicate JSON key")
        result[key] = value
    return result

def resolve(c, raw):
    """Validate a simulated untrusted reply. Returns descriptive metadata only."""
    try:
        fallback = constrain(c)
    except ValueError:
        return {"source":"native_fallback", "reason":"invalid_context", "reflection":dict(NEUTRAL)}
    def reject(reason):
        return {"source":"native_fallback", "reason":reason, "reflection":fallback}
    if not isinstance(raw, str) or len(raw.encode("utf-8", errors="replace")) > 512:
        return reject("size_or_type")
    try:
        draft = json.loads(raw, object_pairs_hook=unique_keys)
    except (ValueError, RecursionError):
        return reject("invalid_json")
    if not isinstance(draft, dict) or set(draft) != set(FIELDS) or any(type(draft[k]) is not str for k in FIELDS[:-1]):
        return reject("invalid_shape")
    ref = draft["memory"]
    if ref is not None and (not isinstance(ref, str) or ref not in eligible(c)):
        return reject("invalid_memory")
    if draft != constrain(c, eligible(c).get(ref)):
        return reject("unsupported_interpretation")
    return {"source":"simulated", "reason":"validated", "reflection":draft}

def prompt(c):
    """Trusted adapter supplies enum keys and IDs; no user chat or model text."""
    constrain(c)  # Validate enums before serialization.
    prior = [{"id":m.id,"outcome":m.outcome} for m in eligible(c).values()]
    data = {"event":c.event,"preference":c.preference,"energy":c.energy,"same_activity_recall":prior}
    return (PROFILES[c.actor] + " Retorne só JSON com cinco chaves: "
            "emotion (pleased|uneasy|neutral|unknown), preference (likes|dislikes|unknown), "
            "need (rest|none|unknown), intent (pause|hesitate|interested|unknown), memory (id|null). "
            "Preferência e energia vêm do contexto. Emoção vem do resultado (enjoyed→pleased, "
            "unpleasant→uneasy, neutral→neutral, unknown→unknown). Tired→rest e pause; rested→none; "
            "energia desconhecida→need unknown. Para intent, depois de checar pause, experiência ruim, dislikes ou lembrança ruim "
            "→hesitate; com energia rested e interesse sustentado por likes, enjoyed ou lembrança "
            "boa→interested; caso contrário→unknown. Lembrança opcional, somente ID oferecido. "
            "Não decida ações. Contexto: " + json.dumps(data, ensure_ascii=False, separators=(",",":")))

def baseline_proxy(c):
    """Representative V1.2-style single tone, NOT the actual integrated implementation."""
    return {"enjoyed":"content","unpleasant":"uneasy","neutral":"neutral","unknown":"unknown"}.get(c.event,"unknown")

