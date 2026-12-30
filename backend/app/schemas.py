from typing import Literal, Optional

from pydantic import BaseModel, Field, field_validator


class UserProfile(BaseModel):
    """Profil de préférences (F02), utilisé pour personnaliser le RAG (F04)
    et les suggestions de démarrage à froid (F06)."""

    interests: list[str] = Field(default_factory=list)
    budget: Optional[str] = None  # "economique" | "intermediaire" | "confort"
    stay_duration: Optional[str] = None  # "weekend" | "semaine" | "long"
    rhythm: Optional[str] = None  # "detendu" | "equilibre" | "intense"


class ChatTurn(BaseModel):
    """Tour de parole récent transmis par l'application (ordre chronologique)."""

    role: Literal["user", "assistant"]
    content: str = Field(min_length=1, max_length=4000)


class ChatRequest(BaseModel):
    question: str = Field(min_length=1, max_length=2000)
    city: Optional[str] = None
    language: str = "fr"  # "fr" | "en"
    profile: Optional[UserProfile] = None
    # Historique récent, du plus ancien au plus récent, sans le message courant.
    history: list[ChatTurn] = Field(default_factory=list, max_length=30)


class Source(BaseModel):
    rank: int
    place_id: str
    name_fr: str
    name_en: str
    city: str
    category: str
    score: float
    image_url: str = ""


class ChatResponse(BaseModel):
    answer: str
    sources: list[Source] = Field(default_factory=list)
    language: str = "fr"
    intent: str = "tourism"


class ColdStartRequest(BaseModel):
    profile: UserProfile
    city: Optional[str] = None
    language: str = "fr"
    limit: int = Field(default=6, ge=1, le=20)


class SimilarResponse(BaseModel):
    place_id: str
    similar: list[dict] = Field(default_factory=list)


# --------------------------------------------------------------------- admin
CityName = Literal["Casablanca", "Marrakech", "Tanger", "Fès", "Rabat", "Agadir"]
PlaceCategory = Literal[
    "culture", "nature", "gastronomie", "artisanat", "plage", "aventure"
]


class AdminPlacePayload(BaseModel):
    """Champs modifiables d'un lieu depuis l'espace administrateur (F09).

    `reviews_count` n'est pas éditable ici : il est conservé tel quel en base
    lors d'une mise à jour. L'identifiant n'est requis qu'à la création.
    """

    id: Optional[str] = Field(default=None, max_length=80)
    name_fr: str = Field(min_length=1, max_length=160)
    name_en: Optional[str] = Field(default=None, max_length=160)
    city: CityName
    category: PlaceCategory
    description_fr: str = Field(default="", max_length=5000)
    description_en: str = Field(default="", max_length=5000)
    hours_fr: str = Field(default="", max_length=500)
    hours_en: str = Field(default="", max_length=500)
    price_fr: str = Field(default="", max_length=300)
    price_en: str = Field(default="", max_length=300)
    price_level: int = Field(default=1, ge=0, le=3)
    address_fr: str = Field(default="", max_length=300)
    address_en: str = Field(default="", max_length=300)
    rating: Optional[float] = Field(default=None, ge=0, le=5)
    latitude: Optional[float] = Field(default=None, ge=-90, le=90)
    longitude: Optional[float] = Field(default=None, ge=-180, le=180)
    tags: list[str] = Field(default_factory=list, max_length=40)
    image_url: str = Field(default="", max_length=1000)
    image_credit: str = Field(default="", max_length=500)

    @field_validator("tags")
    @classmethod
    def _clean_tags(cls, values: list[str]) -> list[str]:
        cleaned: list[str] = []
        for value in values:
            tag = " ".join(str(value).split())[:60]
            if tag and tag not in cleaned:
                cleaned.append(tag)
        return cleaned


class AdminChunkCreate(BaseModel):
    place_id: str = Field(min_length=1, max_length=80)
    lang: Literal["fr", "en"]
    content: str = Field(min_length=10, max_length=8000)

    @field_validator("place_id", "content")
    @classmethod
    def _strip(cls, value: str) -> str:
        return value.strip()


class AdminChunkUpdate(BaseModel):
    content: str = Field(min_length=10, max_length=8000)

    @field_validator("content")
    @classmethod
    def _strip(cls, value: str) -> str:
        return value.strip()


class AdminReviewUpdate(BaseModel):
    """Modération d'un avis : masquer (exclu de la lecture publique) ou rétablir."""

    status: Literal["visible", "hidden"]
