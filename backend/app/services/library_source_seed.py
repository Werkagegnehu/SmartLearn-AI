import logging
from datetime import datetime, timezone
from typing import Dict, List

from sqlalchemy.orm import Session

from app.models.library import (
    ONLINE_RESOURCE_DISCIPLINES,
    Resource,
    ResourceCategory,
    ResourceSource,
)

logger = logging.getLogger(__name__)

VERIFIED_LIBRARY_SOURCES: List[Dict] = [
    {
        "slug": "stjohn_moe_textbooks",
        "name": "Ministry Textbook Collection (St. John LTS)",
        "source_type": "ethiopian_curriculum",
        "collection_url": "https://lts.stjohn.edu.et/find-borrow-request/moe-textbooks",
        "owner_organization": "St. John Baptist De La Salle Catholic School LTS (MoE Index)",
        "license_summary": "MoE Reference Collection — Verify redistribution rights per textbook",
        "access_conditions": "Collection index page referencing Ethiopian MoE textbooks; save authorized direct PDFs only after verifying file permissions.",
        "verification_status": "Verified Collection (HTTP 200)",
        "http_status_code": 200,
        "description": "Curated Ethiopian Ministry of Education textbook directory spanning primary and secondary school grades.",
        "is_official": True,
        "display_order": 1,
        "default_discipline": "Education",
        "default_category_slug": "educational_website",
    },
    {
        "slug": "neaea_textbooks",
        "name": "Ethiopian Student Textbooks (NEAEA Portal)",
        "source_type": "ethiopian_curriculum",
        "collection_url": "https://www.neaea.com/textbook/",
        "owner_organization": "NEAEA.com Portal",
        "license_summary": "External MoE Curriculum Directory — Link Only Unless Redistribution Authorized",
        "access_conditions": "Web portal organizing Ethiopian student textbooks and guides across grade levels; verify per-document permission before local import.",
        "verification_status": "Verified Collection (HTTP 200)",
        "http_status_code": 200,
        "description": "Ethiopian Grade 9–12 student textbook and teacher guide listing portal.",
        "is_official": False,
        "display_order": 2,
        "default_discipline": "Education",
        "default_category_slug": "educational_website",
    },
    {
        "slug": "ethiopiatemari_textbooks",
        "name": "EthiopiaTemari Textbook Listings",
        "source_type": "ethiopian_curriculum",
        "collection_url": "https://ethiopiatemari.com/textbooks?category_id=3",
        "owner_organization": "EthiopiaTemari",
        "license_summary": "External Collection Listing — Inspect Access Terms in Browser",
        "access_conditions": "Automated fetch returned HTTP 403 (Access Denied / WAF). Open in user browser; save external link only unless file download is permitted.",
        "verification_status": "Browser Verification Needed (HTTP 403)",
        "http_status_code": 403,
        "description": "Ethiopian curriculum textbook listing directory (Category 3).",
        "is_official": False,
        "display_order": 3,
        "default_discipline": "Education",
        "default_category_slug": "educational_website",
    },
    {
        "slug": "moe_digital_library",
        "name": "Ministry of Education Digital Library",
        "source_type": "ethiopian_curriculum",
        "collection_url": "https://moe.gov.et/resources/digital-library-e-learning?lang=en",
        "owner_organization": "Federal Democratic Republic of Ethiopia — Ministry of Education",
        "license_summary": "Official FDRE Ministry of Education Portal",
        "access_conditions": "Official federal MoE digital library & e-learning portal. Open official links directly or import authorized PDFs verified on moe.gov.et.",
        "verification_status": "Verified Official Collection (HTTP 200)",
        "http_status_code": 200,
        "description": "Official Ethiopian Ministry of Education digital library and national e-learning resources.",
        "is_official": True,
        "display_order": 4,
        "default_discipline": "Education",
        "default_category_slug": "educational_website",
    },
    {
        "slug": "nadle_ethernet",
        "name": "Ethiopian National Academic Digital Library (NADLE)",
        "source_type": "ethiopian_curriculum",
        "collection_url": "https://ndl.ethernet.edu.et/",
        "owner_organization": "EthERNet / Ethiopian Ministry of Education",
        "license_summary": "National Academic Repository — Check Item-Level License",
        "access_conditions": "National academic repository curated by EthERNet covering Ethiopian universities and reference works; verify per-item license before redistribution.",
        "verification_status": "Verified Official Collection (HTTP 200)",
        "http_status_code": 200,
        "description": "Ethiopian National Academic Digital Library indexing university modules, theses, and reference textbooks.",
        "is_official": True,
        "display_order": 5,
        "default_discipline": "Computer Science",
        "default_category_slug": "educational_website",
    },
    {
        "slug": "openstax_subjects",
        "name": "OpenStax Peer-Reviewed Textbooks",
        "source_type": "international_oer",
        "collection_url": "https://openstax.org/subjects",
        "owner_organization": "OpenStax (Rice University)",
        "license_summary": "Creative Commons CC BY 4.0 / CC BY-NC-SA (Check Per Title)",
        "access_conditions": "Openly licensed college and high-school textbooks; attribute author/OpenStax and confirm non-commercial terms per title before republishing.",
        "verification_status": "Verified Collection (HTTP 200)",
        "http_status_code": 200,
        "description": "Free, peer-reviewed textbooks in Mathematics, Physics, Chemistry, Biology, Computer Science, Business, and Social Sciences.",
        "is_official": True,
        "display_order": 6,
        "default_discipline": "Mathematics",
        "default_category_slug": "online_book",
    },
    {
        "slug": "doab_books",
        "name": "Directory of Open Access Books (DOAB)",
        "source_type": "international_oer",
        "collection_url": "https://doabooks.org/",
        "owner_organization": "DOAB Foundation (OAPEN / OpenEdition)",
        "license_summary": "Open Access Peer-Reviewed Monographs (Publisher OA / CC Terms)",
        "access_conditions": "Indexes peer-reviewed open-access academic books; each book retains its own Creative Commons or publisher open-access license.",
        "verification_status": "Verified Collection (HTTP 200)",
        "http_status_code": 200,
        "description": "Global discovery index for academic books spanning Engineering, Medicine & Health Sciences, Social Sciences, and Computing.",
        "is_official": True,
        "display_order": 7,
        "default_discipline": "Engineering",
        "default_category_slug": "online_book",
    },
    {
        "slug": "open_textbook_library",
        "name": "Open Textbook Library",
        "source_type": "international_oer",
        "collection_url": "https://open.umn.edu/opentextbooks",
        "owner_organization": "Open Education Network (University of Minnesota)",
        "license_summary": "Open Licenses (Typically CC BY / CC BY-NC-SA — Verify Title)",
        "access_conditions": "Curated higher-education textbook catalog reviewed by faculty; verify per-textbook Creative Commons license prior to mirroring.",
        "verification_status": "Verified Collection (HTTP 200)",
        "http_status_code": 200,
        "description": "Openly licensed university textbooks covering Computer Science, Business & Economics, Mathematics, Sciences, Medicine, and Education.",
        "is_official": True,
        "display_order": 8,
        "default_discipline": "Business and Economics",
        "default_category_slug": "online_book",
    },
    {
        "slug": "project_gutenberg",
        "name": "Project Gutenberg",
        "source_type": "international_oer",
        "collection_url": "https://www.gutenberg.org/",
        "owner_organization": "Project Gutenberg Literary Archive Foundation",
        "license_summary": "U.S. Public Domain / Project Gutenberg License (Check Local Law)",
        "access_conditions": "Returned HTTP 503 (temporary maintenance) at last verification. Texts are primarily U.S. public domain; verify local copyright laws before redistribution.",
        "verification_status": "Temporarily Unavailable During Check (HTTP 503)",
        "http_status_code": 503,
        "description": "Historic public-domain literature, foundational philosophy, classical science texts, and language references.",
        "is_official": True,
        "display_order": 9,
        "default_discipline": "Language and Literature",
        "default_category_slug": "online_book",
    },
]

# Verified top-level discipline links strictly pointing ONLY to the verified collection portals above
# (never fabricating deep book or PDF download links).
DISCIPLINE_PORTAL_LINKS: List[Dict] = [
    ("Computer Science", "nadle_ethernet", "NADLE Academic Computing & Engineering Collection"),
    ("Mathematics", "openstax_subjects", "OpenStax Mathematics Textbook Collection"),
    ("Physics", "openstax_subjects", "OpenStax Physics & Astronomy Collection"),
    ("Chemistry", "openstax_subjects", "OpenStax Chemistry Collection"),
    ("Biology", "openstax_subjects", "OpenStax Biology Collection"),
    ("Engineering", "doab_books", "DOAB Open Access Engineering Books"),
    ("Medicine and Health Sciences", "doab_books", "DOAB Medicine & Health Sciences Open Books"),
    ("Business and Economics", "open_textbook_library", "Open Textbook Library — Business & Economics"),
    ("Education", "moe_digital_library", "FDRE Ministry of Education Digital Library"),
    ("Social Sciences", "open_textbook_library", "Open Textbook Library — Social Sciences"),
    ("Language and Literature", "project_gutenberg", "Project Gutenberg World Literature Collection"),
]


def seed_library_sources(db: Session) -> None:
    """
    Idempotently seeds the verified Ethiopian curriculum and International OER collection sources
    plus non-fabricated discipline collection links. Never invents PDF files or synthetic books.
    """
    try:
        now_utc = datetime.now(timezone.utc)
        src_map: Dict[str, ResourceSource] = {}

        for spec in VERIFIED_LIBRARY_SOURCES:
            existing = db.query(ResourceSource).filter(ResourceSource.slug == spec["slug"]).first()
            if not existing:
                src = ResourceSource(
                    slug=spec["slug"],
                    name=spec["name"],
                    source_type=spec["source_type"],
                    collection_url=spec["collection_url"],
                    owner_organization=spec.get("owner_organization"),
                    license_summary=spec["license_summary"],
                    access_conditions=spec.get("access_conditions"),
                    verification_status=spec["verification_status"],
                    http_status_code=spec.get("http_status_code"),
                    last_verified_at=now_utc,
                    description=spec.get("description"),
                    is_official=bool(spec.get("is_official", True)),
                    is_active=True,
                    display_order=spec.get("display_order", 1),
                )
                db.add(src)
                db.flush()
                src_map[spec["slug"]] = src
            else:
                src_map[spec["slug"]] = existing

        # Ensure website & online_book categories exist cleanly
        web_cat = db.query(ResourceCategory).filter(ResourceCategory.slug == "educational_website").first()
        online_cat = db.query(ResourceCategory).filter(ResourceCategory.slug == "online_book").first()
        fallback_cat = web_cat or online_cat or db.query(ResourceCategory).first()
        if not fallback_cat:
            db.commit()
            return

        # Seed top-level Ethiopian & Discipline collection portal links cleanly (URL only, has_file=False)
        existing_pairs = {
            (row[0], row[1])
            for row in db.query(Resource.external_url, Resource.discipline)
            .filter(Resource.external_url.isnot(None))
            .all()
        }

        for spec in VERIFIED_LIBRARY_SOURCES:
            if spec["source_type"] != "ethiopian_curriculum":
                continue
            src = src_map.get(spec["slug"])
            if not src:
                continue
            key = (spec["collection_url"], spec.get("default_discipline"))
            if key in existing_pairs:
                continue
            cat = (web_cat if spec.get("default_category_slug") == "educational_website" else online_cat) or fallback_cat
            db.add(
                Resource(
                    title=spec["name"],
                    author=spec.get("owner_organization") or spec["name"],
                    language="en",
                    source=spec["name"],
                    source_id=src.id,
                    license=spec["license_summary"],
                    discipline=spec.get("default_discipline"),
                    description=spec.get("description"),
                    category_id=cat.id,
                    resource_kind="website",
                    resource_type="WEBSITE",
                    external_url=spec["collection_url"],
                    pages_count=1,
                    is_download_permitted=False,
                    is_published=True,
                    is_authorized=True,
                    is_sample=False,
                    verification_status=spec["verification_status"],
                )
            )
            existing_pairs.add(key)

        for discipline, src_slug, entry_title in DISCIPLINE_PORTAL_LINKS:
            if discipline not in ONLINE_RESOURCE_DISCIPLINES:
                continue
            src = src_map.get(src_slug)
            if not src:
                continue
            key = (src.collection_url, discipline)
            if key in existing_pairs:
                continue
            cat = online_cat or web_cat or fallback_cat
            db.add(
                Resource(
                    title=entry_title,
                    author=src.owner_organization or src.name,
                    language="en",
                    source=src.name,
                    source_id=src.id,
                    license=src.license_summary,
                    discipline=discipline,
                    description=f"{discipline} collection portal at {src.name}. {src.access_conditions or ''}".strip(),
                    category_id=cat.id,
                    resource_kind="website",
                    resource_type="WEBSITE",
                    external_url=src.collection_url,
                    pages_count=1,
                    is_download_permitted=False,
                    is_published=True,
                    is_authorized=True,
                    is_sample=False,
                    verification_status=src.verification_status,
                )
            )
            existing_pairs.add(key)

        db.commit()
    except Exception as exc:
        db.rollback()
        logger.warning("Library source seeding notice: %s", exc)
