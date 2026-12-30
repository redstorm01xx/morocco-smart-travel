"""Photos réelles des lieux (Wikimedia Commons → assets embarqués).

Pour chaque lieu de ``data/places.json``, télécharge la photo qui lui est
propre (fichier Commons curé dans ``PLACE_FILES`` ci-dessous, jamais une
image générique de ville), la convertit en JPEG (max 1000 px, qualité 82)
dans ``mobile/assets/images/places/<id>.jpg`` — l'app Flutter l'affiche
hors-ligne — et écrit dans les deux copies de ``places.json`` :

- ``image_url`` : URL de la vignette Commons (1200 px), utilisée par le
  backend et stockable dans Supabase (colonne ``places.image_url``) ;
- ``image_credit`` : auteur et licence Commons de la photo.

Usage (depuis le dossier backend/, internet requis) :

    pip install pillow
    python scripts/fetch_place_photos.py [--only <id>]

Les images sont des fichiers Commons sous licence libre (voir
``image_credit`` de chaque lieu) : ne pas remplacer par des photos
sous copyright.
"""

import html
import io
import json
import re
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "backend"))

from PIL import Image, ImageOps  # noqa: E402

USER_AGENT = {
    "User-Agent": "MoroccoSmartTravelPhotoFetch/1.0 "
                  "(PFA student project; Wikimedia Commons photos)"
}
COMMONS_API = "https://commons.wikimedia.org/w/api.php"
MAX_WIDTH = 1000
JPEG_QUALITY = 82

# Fichier Commons (sans le préfixe « File: ») propre à chaque lieu.
PLACE_FILES = {
    # Casablanca
    "mosquee-hassan-ii": "Hassan_II_mosque,_Casablanca_2.jpg",
    "quartier-habous": "Quartier Habous Casablanca.jpg",
    "corniche-ain-diab": "Sidi_Abderrahman_island_corniche_d'Ain_Diab_CASABLANCA_MAROCCO_(55472642983).jpg",
    "cathedrale-sacre-coeur": "Staircase, Sacre-Coeur Cathedral (5280524469).jpg",
    "place-mohammed-v-casablanca": "Place Mohammed V - Casablanca - 2022.jpg",
    "musee-judaisme-marocain": "Moroccan Jewish Museum, Casablanca Morocco.jpg",
    "parc-ligue-arabe": "Parc de la Ligue arabe Casablanca.jpg",
    "marche-central-casablanca": "Κεντρική_Αγορά_Καζαμπλάνκα_1821.jpg",
    "ricks-cafe-casablanca": "Rickscafe_casablanca.jpg",
    # Marrakech
    "jemaa-el-fna": "Djemaa_el_Fna.jpg",
    "jardin-majorelle": "Le_jardin_des_majorelle_40.JPG",
    "palais-bahia": "Bahia_Palace_large_court.jpg",
    "souks-medina-marrakech": "Souks_Marrakech_120.JPG",
    "tombeaux-saadiens": "Saadian_Tombs_1044-HDR.jpg",
    "koutoubia": "Koutoubia minaret from the city.JPG",
    "jardins-agdal-marrakech": "Maroc Marrakech Agdal Luc Viatour 2 (cropped for pavilion).jpg",
    "musee-ysl-marrakech": "Architetti studio ko, museo YSL a Marrakech.jpg",
    "palmeraie-marrakech": "Palmeraie_de_Marrakech.JPG",
    "dar-si-said-marrakech": "Dar Si Said 1465.jpg",
    # Tanger
    "kasbah-tanger": "Place de la Kasbah Tanger Marokko.jpg",
    "cap-spartel": "Faro_del_cabo_Espartel,_Marruecos,_2015-12-11,_DD_02.JPG",
    "grottes-hercule": "Cuevas_de_Hércules,_Cabo_Espartel,_Marruecos,_2015-12-11,_DD_07-09_HDR.JPG",
    "medina-tanger": "Tangier Medina (40115238324).jpg",
    "cafe-hafa": "Café_Hafa.jpg",
    "grand-socco-tanger": "Grand_Socco_Tangier.jpg",
    "parc-perdicaris-tanger": "Perdicares_palace_Tangier.jpg",
    "plage-achakar-tanger": "Achakar beach tangier city Morroco.JPG",
    "cafe-de-paris-tanger": "Gran Cafe de Paris, Tanger.jpg",
    # Fès
    "bab-boujeloud-medina-fes": "Bab_Bou_Jeloud_(Fes,_Marocco).jpg",
    "madrasa-bou-inania": "Main courtyard of Bou Inania Madrasa, Fez, Marocco.jpg",
    "tannerie-chouara": "Chouara_Tannery_-_154_-_Marokko_Handybilder_2018_-_Fes_(27347707917).jpg",
    "universite-al-quaraouiyine": "University_of_Al_Qaraouiyine.jpg",
    "jardin-jnan-sbil": "جنان السبيل بفاس.jpg",
    "musee-nejjarine-fes": "فندق النجارين بالمدينة العتيقة لفاس - المغرب.jpg",
    "tombeaux-merinides-fes": "Marinid_Tombs_in_April_2016_1.jpg",
    "dar-batha-fes": "Dar Batha DSCF2861.jpg",
    "borj-nord-fes": "Borj Nord-Fes-Morocco.jpg",
    # Rabat
    "kasbah-oudayas": "Kasbah_Oudayas_exterior.jpg",
    "tour-hassan-rabat": "Hassan_Tower,_Rabat,_Marocco_(صومعة_حسان_).jpg",
    "mausolee-mohammed-v": "Morocco_-_Mausoleum_of_Mohammed_V.jpg",
    "chellah-rabat": "Roman_Ruins_Zawiya_Chellah_Rabat_Nov25_A7CR_08989.jpg",
    "marina-bouregreg": "03032012-Marina de Rabat-Salé (6805763132).jpg",
    "musee-mohammed-vi-rabat": "Rabat Mohammed VI Museum.jpg",
    "zoo-rabat": "Lion_and_lioness_at_the_zoo_of_Rabat,_Morocco.jpg",
    "plage-harhoura-rabat": "Plage de guy ville Harhoura-Temara.jpg",
    "cathedrale-saint-pierre-rabat": "Rabat_St._Peter's_Cathedral.jpg",
    # Agadir
    "kasbah-agadir-oufella": "Kasbah of Agadir Oufella (cropped).jpg",
    "plage-agadir": "Plage d'Agadir - from Dunes d'Or hotel 1.jpg",
    "souk-el-had-agadir": "Maroko (25331494614).jpg",
    "vallee-des-oiseaux": "Birds park in agadir.jpg",
    "parc-souss-massa": "Little Egret Souss-Massa Park Oct25 A7CR 08141.jpg",
    "musee-amazigh-agadir": "Building Amazigh Culture Museum Agadir.jpg",
    "jardin-olhao-agadir": "Agadir 28.01.2011 15-29-21.JPG",
    "plage-taghazout": "Blue_fishing_boats_in_Taghazout,_Morocco_(8628196631).jpg",
    "marina-agadir": "Port agadir.jpg",
}


def fetch_json(url: str) -> dict:
    for attempt in range(5):
        try:
            req = urllib.request.Request(url, headers=USER_AGENT)
            with urllib.request.urlopen(req, timeout=30) as resp:
                return json.load(resp)
        except Exception as exc:  # 429 Wikimedia : réessayer avec backoff
            print(f"  retry ({exc})", file=sys.stderr)
            time.sleep(3 * (attempt + 1))
    raise RuntimeError(f"échec API après retries : {url}")


def fetch_bytes(url: str) -> bytes:
    for attempt in range(5):
        try:
            req = urllib.request.Request(url, headers=USER_AGENT)
            with urllib.request.urlopen(req, timeout=60) as resp:
                return resp.read()
        except Exception as exc:
            print(f"  retry téléchargement ({exc})", file=sys.stderr)
            time.sleep(3 * (attempt + 1))
    raise RuntimeError(f"échec téléchargement : {url}")


def clean_credit(imageinfo: dict) -> str:
    meta = imageinfo.get("extmetadata", {})

    def val(key: str) -> str:
        raw = (meta.get(key) or {}).get("value", "")
        raw = re.sub(r"<[^>]+>", " ", raw)
        return re.sub(r"\s+", " ", html.unescape(raw)).strip()

    artist, licence = val("Artist"), val("LicenseShortName") or "Licence libre"
    credit = f"{artist[:80]} · {licence} · Wikimedia Commons" if artist else \
        f"{licence} · Wikimedia Commons"
    return credit.strip(" ·")


def _norm_title(title: str) -> str:
    # L'API peut renvoyer « File:Nom avec espaces.jpg » pour une requête en
    # underscores (et réciproquement) : comparer en normalisant.
    return title.replace("_", " ").strip().lower()


def imageinfos(place_ids: list[str]) -> dict[str, dict]:
    """Métadonnées de l'image (URL vignette 1200 px + crédit), par lots de 40.

    Certaines photos de pages Wikipédia sont hébergées localement sur
    en/fr.wikipedia plutôt que sur Commons : on interroge donc les trois
    wikis successivement jusqu'à trouver chaque fichier.
    """
    out: dict[str, dict] = {}
    hosts = ["commons.wikimedia.org", "en.wikipedia.org", "fr.wikipedia.org"]
    for host in hosts:
        remaining = [pid for pid in place_ids if pid not in out]
        if not remaining:
            break
        by_title = {_norm_title(f"File:{PLACE_FILES[pid]}"): pid for pid in remaining}
        titles = [f"File:{PLACE_FILES[pid]}" for pid in remaining]
        for i in range(0, len(titles), 40):
            batch = titles[i:i + 40]
            qs = urllib.parse.urlencode({
                "action": "query", "prop": "imageinfo", "iiprop": "url|size|extmetadata",
                "iiurlwidth": 1200, "titles": "|".join(batch),
                "format": "json", "formatversion": 2,
            })
            data = fetch_json(f"https://{host}/w/api.php?{qs}")
            for page in data.get("query", {}).get("pages", []):
                pid = by_title.get(_norm_title(page.get("title", "")))
                if pid and page.get("imageinfo"):
                    out[pid] = page["imageinfo"][0]
            time.sleep(1.2)
    return out


def save_jpeg(raw: bytes, dest: Path) -> tuple[int, int]:
    img = Image.open(io.BytesIO(raw))
    img = ImageOps.exif_transpose(img).convert("RGB")
    img.thumbnail((MAX_WIDTH, MAX_WIDTH), Image.LANCZOS)
    dest.parent.mkdir(parents=True, exist_ok=True)
    img.save(dest, "JPEG", quality=JPEG_QUALITY, optimize=True)
    return img.size


def main() -> int:
    only = None
    if "--only" in sys.argv:
        only = sys.argv[sys.argv.index("--only") + 1]

    places_path = ROOT / "data" / "places.json"
    places = json.loads(places_path.read_text(encoding="utf-8"))
    ids = [p["id"] for p in places]
    missing_map = [pid for pid in ids if pid not in PLACE_FILES]
    extra_map = [pid for pid in PLACE_FILES if pid not in ids]
    if missing_map or extra_map:
        print(f"Correspondance lieux/photos incomplète. Sans photo : {missing_map} ; "
              f"en trop : {extra_map}", file=sys.stderr)
        return 1

    targets = [only] if only else ids
    infos = imageinfos(targets)
    failures = []
    for place in places:
        pid = place["id"]
        if pid not in targets:
            continue
        info = infos.get(pid)
        if not info or not info.get("thumburl"):
            failures.append(pid)
            print(f"{pid} : fichier Commons introuvable", file=sys.stderr)
            continue
        try:
            raw = fetch_bytes(info["thumburl"])
            dest = ROOT / "mobile" / "assets" / "images" / "places" / f"{pid}.jpg"
            w, h = save_jpeg(raw, dest)
        except Exception as exc:
            failures.append(pid)
            print(f"{pid} : {exc}", file=sys.stderr)
            continue
        place["image_url"] = info["thumburl"].split("?")[0]
        place["image_credit"] = clean_credit(info)
        print(f"{pid} : {w}x{h} -> {dest.name}")
        time.sleep(0.4)

    text = json.dumps(places, ensure_ascii=False, indent=2) + "\n"
    places_path.write_text(text, encoding="utf-8")
    (ROOT / "mobile" / "assets" / "places.json").write_text(text, encoding="utf-8")

    if failures:
        print(f"Échecs ({len(failures)}) : {failures}", file=sys.stderr)
        return 1
    print(f"{len(targets)} photos téléchargées et enregistrées.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
