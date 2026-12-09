"""Providers externes optionnels : LLM et embeddings (format OpenAI-compatible).

Sans clé configurée, `llm_answer` renvoie None et la couche RAG retombe sur
la réponse extractive ancrée sur les passages retrouvés (voir main.py) :
le chatbot reste fonctionnel, < 10 s, et ne répond qu'à partir des sources.
"""

import os

import httpx

LLM_TIMEOUT = 8.0  # garde de marge sous l'exigence « réponse < 10 s »


def llm_configured() -> bool:
    return bool(os.environ.get("LLM_API_KEY"))


def embedding_configured() -> bool:
    return bool(os.environ.get("EMBEDDING_API_KEY"))


class ApiEmbedder:
    """Embeddings via API compatible OpenAI (/embeddings)."""

    def __init__(self):
        self.base_url = os.environ.get("EMBEDDING_BASE_URL", "https://api.openai.com/v1").rstrip("/")
        self.model = os.environ.get("EMBEDDING_MODEL", "text-embedding-3-small")
        self.api_key = os.environ.get("EMBEDDING_API_KEY", "")

    def embed(self, text: str) -> list[float]:
        try:
            resp = httpx.post(
                f"{self.base_url}/embeddings",
                headers={"Authorization": f"Bearer {self.api_key}"},
                json={"model": self.model, "input": text},
                timeout=LLM_TIMEOUT,
            )
            resp.raise_for_status()
            return resp.json()["data"][0]["embedding"]
        except Exception:
            from .rag import HashEmbedder

            return HashEmbedder().embed(text)


def get_embedder():
    """Choisit le provider d'embeddings selon l'environnement."""
    if embedding_configured():
        return ApiEmbedder()
    from .rag import HashEmbedder

    return HashEmbedder()


def _profile_text(profile) -> str:
    if profile is None:
        return ""
    parts = []
    if profile.interests:
        parts.append(f"Centres d'intérêt : {', '.join(profile.interests)}")
    if profile.budget:
        parts.append(f"Budget : {profile.budget}")
    if profile.stay_duration:
        parts.append(f"Durée du séjour : {profile.stay_duration}")
    if profile.rhythm:
        parts.append(f"Rythme souhaité : {profile.rhythm}")
    return "\n".join(parts)


def llm_answer(question: str, passages: list[str], profile, lang: str):
    """Génère une réponse via le LLM, limitée aux passages et avec citations.

    Retourne None si aucun provider n'est configuré ou en cas d'erreur :
    l'appelant utilise alors la réponse extractive.
    """
    if not llm_configured() or not passages:
        return None
    base_url = os.environ.get("LLM_BASE_URL", "https://api.openai.com/v1").rstrip("/")
    model = os.environ.get("LLM_MODEL", "gpt-4o-mini")
    numbered = "\n\n".join(f"[{i + 1}] {p}" for i, p in enumerate(passages))
    if lang == "en":
        system = (
            "You are a tourist assistant for Morocco. Answer ONLY from the "
            "passages below, cite sources like [1], [2]. If the passages do "
            "not contain the answer, say so honestly. Personalise your answer "
            "with the user profile when provided."
        )
    else:
        system = (
            "Tu es un assistant touristique pour le Maroc. Réponds UNIQUEMENT "
            "à partir des passages ci-dessous et cite tes sources comme [1], [2]. "
            "Si les passages ne contiennent pas la réponse, dis-le honnêtement. "
            "Personnalise ta réponse avec le profil de l'utilisateur si fourni."
        )
    user = f"Profil :\n{_profile_text(profile) or 'non précisé'}\n\nPassages :\n{numbered}\n\nQuestion : {question}"
    try:
        resp = httpx.post(
            f"{base_url}/chat/completions",
            headers={"Authorization": f"Bearer {os.environ['LLM_API_KEY']}"},
            json={
                "model": model,
                "messages": [
                    {"role": "system", "content": system},
                    {"role": "user", "content": user},
                ],
                "temperature": 0.2,
            },
            timeout=LLM_TIMEOUT,
        )
        resp.raise_for_status()
        content = resp.json()["choices"][0]["message"]["content"]
        return content.strip() or None
    except Exception:
        return None
