from typing import Optional

from pydantic import BaseModel, Field


class UserProfile(BaseModel):
    """Profil de préférences (F02), utilisé pour personnaliser le RAG (F04)
    et les suggestions de démarrage à froid (F06)."""

    interests: list[str] = Field(default_factory=list)
    budget: Optional[str] = None  # "economique" | "intermediaire" | "confort"
    stay_duration: Optional[str] = None  # "weekend" | "semaine" | "long"
    rhythm: Optional[str] = None  # "detendu" | "equilibre" | "intense"


class ChatRequest(BaseModel):
    question: str = Field(min_length=1)
    city: Optional[str] = None
    language: str = "fr"  # "fr" | "en"
    profile: Optional[UserProfile] = None


class Source(BaseModel):
    rank: int
    place_id: str
    name_fr: str
    name_en: str
    city: str
    category: str
    score: float


class ChatResponse(BaseModel):
    answer: str
    sources: list[Source] = Field(default_factory=list)
    language: str = "fr"


class ColdStartRequest(BaseModel):
    profile: UserProfile
    city: Optional[str] = None
    language: str = "fr"
    limit: int = Field(default=6, ge=1, le=20)


class SimilarResponse(BaseModel):
    place_id: str
    similar: list[dict] = Field(default_factory=list)
