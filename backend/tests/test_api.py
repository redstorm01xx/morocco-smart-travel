from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_health():
    r = client.get("/health")
    assert r.status_code == 200
    data = r.json()
    assert data["status"] == "ok"
    assert data["places"] >= 30
    assert data["chunks"] == 2 * data["places"]


def test_chat_grounded_on_fes():
    r = client.post("/chat", json={
        "question": "Que visiter dans la médina de Fès ? Patrimoine et histoire",
        "city": "Fès",
        "language": "fr",
    })
    assert r.status_code == 200
    data = r.json()
    assert data["sources"], "des sources doivent être citées"
    assert all(s["city"] == "Fès" for s in data["sources"])
    assert "[1]" in data["answer"]
    assert any(s["name_fr"] in data["answer"] for s in data["sources"])


def test_chat_city_filter():
    r = client.post("/chat", json={
        "question": "Quels jardins visiter à Marrakech ?",
        "city": "Marrakech",
        "language": "fr",
    })
    assert r.status_code == 200
    data = r.json()
    assert data["sources"]
    assert all(s["city"] == "Marrakech" for s in data["sources"])


def test_chat_question_city_overrides_selected_chip():
    r = client.post("/chat", json={
        "question": "Que visiter à Agadir ?",
        "city": "Casablanca",
        "language": "fr",
    })
    assert r.status_code == 200
    data = r.json()
    assert data["sources"]
    assert all(s["city"] == "Agadir" for s in data["sources"])
    assert "Casablanca" not in data["answer"]


def test_chat_city_in_question_is_used_without_chip():
    r = client.post("/chat", json={
        "question": "Quels jardins visiter à Marrakech ?",
        "language": "fr",
    })
    assert r.status_code == 200
    data = r.json()
    assert data["sources"]
    assert all(s["city"] == "Marrakech" for s in data["sources"])


def test_chat_follow_up_keeps_previous_city_over_chip():
    r = client.post("/chat", json={
        "question": "Et les horaires ?",
        "city": "Rabat",
        "language": "fr",
        "history": [
            {"role": "user", "content": "Que visiter à Fès ?"},
            {"role": "assistant", "content": "Voici des lieux à Fès [1]."},
        ],
    })
    assert r.status_code == 200
    data = r.json()
    assert data["sources"]
    assert all(s["city"] == "Fès" for s in data["sources"])
    assert "Rabat" not in data["answer"]


def test_chat_two_cities_do_not_get_truncated_by_a_chip():
    r = client.post("/chat", json={
        "question": "Que visiter à Marrakech et à Fès ?",
        "city": "Casablanca",
        "language": "fr",
    })
    assert r.status_code == 200
    data = r.json()
    assert data["sources"]
    assert {s["city"] for s in data["sources"]} <= {"Marrakech", "Fès"}
    assert {"Marrakech", "Fès"} <= {s["city"] for s in data["sources"]}


def test_chat_no_source_refuses_to_invent():
    r = client.post("/chat", json={
        "question": "xyzzy plugh quantumflux zebra quasar blorple",
        "language": "fr",
    })
    assert r.status_code == 200
    data = r.json()
    assert data["sources"] == []
    assert "pas trouvé" in data["answer"]


def test_chat_personalisation_budget():
    r = client.post("/chat", json={
        "question": "Que visiter à Rabat kasbah vue panoramique",
        "city": "Rabat",
        "language": "fr",
        "profile": {"interests": ["culture"], "budget": "economique"},
    })
    assert r.status_code == 200
    assert r.json()["sources"], "la recherche doit aboutir pour personnaliser"


def test_similar_places():
    r = client.get("/places/jardin-majorelle/similar?top_k=3")
    assert r.status_code == 200
    data = r.json()
    assert data["place_id"] == "jardin-majorelle"
    assert len(data["similar"]) == 3
    assert all(s["id"] != "jardin-majorelle" for s in data["similar"])
    scores = [s["score"] for s in data["similar"]]
    assert scores == sorted(scores, reverse=True)


def test_similar_unknown_place_404():
    r = client.get("/places/inexistant/similar")
    assert r.status_code == 404


def test_cold_start_plage_agadir():
    r = client.post("/cold-start", json={
        "profile": {"interests": ["plage"], "budget": "economique"},
        "city": "Agadir",
        "language": "fr",
        "limit": 3,
    })
    assert r.status_code == 200
    data = r.json()
    assert data
    assert all(p["city"] == "Agadir" for p in data)
    assert data[0]["category"] == "plage"


def test_places_filter():
    r = client.get("/places", params={"city": "Marrakech", "lang": "fr"})
    assert r.status_code == 200
    data = r.json()
    assert data and all(p["city"] == "Marrakech" for p in data)


def test_places_have_real_unique_photos():
    # Chaque lieu a sa propre photo réelle (URL distante + crédit Commons).
    r = client.get("/places")
    assert r.status_code == 200
    data = r.json()
    assert len(data) >= 50
    urls = [p["image_url"] for p in data]
    assert all(u.startswith("https://") for u in urls)
    assert len(set(urls)) == len(urls), "une photo propre à chaque lieu"
    assert all(p["image_credit"] for p in data)
