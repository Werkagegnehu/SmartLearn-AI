import hashlib
import ipaddress
import json
import os
import re
import socket
import uuid
from dataclasses import dataclass
from io import BytesIO
from typing import Dict, List, Optional, Tuple
from urllib.parse import urljoin, urlparse

import requests
from docx import Document as DocxDocument
from fastapi import HTTPException, UploadFile, status
from PIL import Image, ImageDraw, ImageFont
from pptx import Presentation
from pypdf import PdfReader

BACKEND_APP_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIBRARY_STORAGE_DIR = os.path.join(BACKEND_APP_DIR, "storage", "library")
LIBRARY_THUMBNAILS_DIR = os.path.join(LIBRARY_STORAGE_DIR, "thumbnails")
os.makedirs(LIBRARY_STORAGE_DIR, exist_ok=True)
os.makedirs(LIBRARY_THUMBNAILS_DIR, exist_ok=True)

MAX_UPLOAD_BYTES = 100 * 1024 * 1024  # 100 MB max per document
MAX_EXTRACTED_PAGES = 150

SUPPORTED_DOCUMENT_TYPES: Dict[str, Tuple[str, str]] = {
    ".pdf": ("pdf", "application/pdf"),
    ".docx": (
        "docx",
        "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
    ),
    ".pptx": (
        "pptx",
        "application/vnd.openxmlformats-officedocument.presentationml.presentation",
    ),
}


@dataclass
class ProcessedDocument:
    rel_file_path: str
    original_filename: str
    resource_kind: str
    mime_type: str
    file_size_bytes: int
    pages_count: int
    content_hash: str
    extracted_text_json: str
    rel_thumb_path: str


def slugify_segment(raw: Optional[str], fallback: str = "general") -> str:
    cleaned = re.sub(r"[^a-z0-9]+", "_", (raw or "").strip().lower()).strip("_")
    return cleaned[:48] or fallback


def folder_label_segment(raw: Optional[str], fallback: str = "General") -> str:
    cleaned = re.sub(r"[^a-zA-Z0-9 _-]+", "", (raw or "").strip())
    cleaned = re.sub(r"\s+", " ", cleaned).strip()
    return cleaned[:48] or fallback


_CANONICAL_TYPE_SET = {
    "TEXTBOOK",
    "REFERENCE_BOOK",
    "PDF",
    "DOCUMENT",
    "WEBSITE",
    "RESEARCH_PAPER",
    "VIDEO",
    "ANDROID_APP",
}


def canonical_resource_type(
    resource_kind: str,
    category_slug: Optional[str] = None,
    explicit_type: Optional[str] = None,
) -> str:
    if explicit_type:
        cand = explicit_type.strip().upper()
        if cand in _CANONICAL_TYPE_SET:
            return cand
    kind = (resource_kind or "").strip().lower()
    cat = (category_slug or "").strip().lower()
    if kind == "video" or cat == "video_link":
        return "VIDEO"
    if kind in ("url", "website") or cat in ("online_book", "educational_website"):
        return "WEBSITE"
    if kind in ("docx", "pptx", "notes") or cat in ("word_document", "lecture_slides"):
        return "DOCUMENT"
    if cat in ("official_textbook", "student_textbook", "teacher_guide", "course_textbook"):
        return "TEXTBOOK"
    if cat == "reference_book":
        return "REFERENCE_BOOK"
    if cat == "research_paper":
        return "RESEARCH_PAPER"
    return "PDF"


def _is_forbidden_ip(ip_obj) -> bool:
    return bool(
        ip_obj.is_private
        or ip_obj.is_loopback
        or ip_obj.is_link_local
        or ip_obj.is_multicast
        or ip_obj.is_reserved
        or ip_obj.is_unspecified
    )


def validate_safe_external_url(url: Optional[str], *, block_private_ips: bool = False) -> Optional[str]:
    if url is None:
        return None
    cleaned = url.strip()
    if not cleaned:
        return None
    if len(cleaned) > 1000:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="External URL is too long (maximum 1000 characters).",
        )
    parsed = urlparse(cleaned)
    if parsed.scheme.lower() not in ("http", "https") or not parsed.netloc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="External resource URL must start with http:// or https://.",
        )

    host = (parsed.hostname or "").strip().lower()
    if not host:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="External resource URL must contain a valid public hostname.",
        )

    if block_private_ips:
        if host in ("localhost", "ip6-localhost", "metadata.google.internal") or host.endswith(
            (".local", ".internal", ".localhost")
        ):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Private, loopback, or internal network URLs are blocked.",
            )
        try:
            ip_literal = ipaddress.ip_address(host.rstrip("."))
            if _is_forbidden_ip(ip_literal):
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Private, loopback, or internal network IP addresses are blocked.",
                )
        except ValueError:
            try:
                infos = socket.getaddrinfo(host, None, type=socket.SOCK_STREAM)
            except socket.gaierror as exc:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail=f"Could not resolve hostname '{host}': {exc}",
                )
            for info in infos:
                raw_ip = info[4][0].split("%")[0]
                try:
                    if _is_forbidden_ip(ipaddress.ip_address(raw_ip)):
                        raise HTTPException(
                            status_code=status.HTTP_400_BAD_REQUEST,
                            detail=f"Target '{host}' resolves to a private or loopback IP address and is blocked.",
                        )
                except ValueError:
                    continue

    return cleaned


def safe_fetch_remote_document(url: str, *, timeout: int = 15) -> Tuple[str, str, str, str, bytes, str]:
    """
    Safely fetches a remote PDF/DOCX/PPTX document while blocking private-network IPs
    both on the initial URL and across HTTP redirects, enforcing size and MIME checks.
    """
    current_url = validate_safe_external_url(url, block_private_ips=True)
    if not current_url:
        raise HTTPException(status_code=400, detail="Valid http:// or https:// URL is required.")

    resp = None
    for _ in range(4):
        current_url = validate_safe_external_url(current_url, block_private_ips=True)
        try:
            resp = requests.get(
                current_url,
                headers={"User-Agent": "SmartLearn-AI-Library/1.0"},
                timeout=timeout,
                stream=True,
                allow_redirects=False,
            )
        except requests.RequestException as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Failed to fetch remote document: {exc}",
            )
        if resp.status_code in (301, 302, 303, 307, 308):
            location = resp.headers.get("Location")
            resp.close()
            if not location:
                raise HTTPException(status_code=400, detail="Invalid redirect while fetching document URL.")
            current_url = urljoin(current_url, location)
            continue
        break
    else:
        raise HTTPException(status_code=400, detail="Too many redirects while fetching remote document.")

    if resp is None or resp.status_code >= 400:
        code = resp.status_code if resp is not None else 502
        if resp is not None:
            resp.close()
        raise HTTPException(status_code=502, detail=f"Remote server returned HTTP {code}.")

    content_len = resp.headers.get("Content-Length")
    if content_len and content_len.isdigit() and int(content_len) > MAX_UPLOAD_BYTES:
        resp.close()
        raise HTTPException(status_code=413, detail="Remote file exceeds maximum size of 100 MB.")

    chunks: List[bytes] = []
    total = 0
    try:
        for chunk in resp.iter_content(chunk_size=65536):
            if not chunk:
                continue
            total += len(chunk)
            if total > MAX_UPLOAD_BYTES:
                raise HTTPException(status_code=413, detail="Remote file exceeds maximum size of 100 MB.")
            chunks.append(chunk)
    finally:
        resp.close()

    raw_bytes = b"".join(chunks)
    if not raw_bytes:
        raise HTTPException(status_code=400, detail="Remote document returned empty content.")

    parsed = urlparse(current_url)
    path_name = os.path.basename(parsed.path) or "imported_document"
    ct = (resp.headers.get("Content-Type") or "").lower().split(";")[0].strip()

    ext = os.path.splitext(path_name)[1].lower()
    if ext not in SUPPORTED_DOCUMENT_TYPES:
        if "pdf" in ct or raw_bytes.lstrip().startswith(b"%PDF"):
            ext = ".pdf"
        elif "wordprocessingml" in ct:
            ext = ".docx"
        elif "presentationml" in ct:
            ext = ".pptx"
        else:
            raise HTTPException(
                status_code=400,
                detail="Remote URL did not return a supported PDF, DOCX, or PPTX file.",
            )
        path_name = f"{path_name}{ext}"

    safe_orig = re.sub(r"[^a-zA-Z0-9._-]+", "_", path_name) or f"imported{ext}"
    resource_kind, mime_type = SUPPORTED_DOCUMENT_TYPES[ext]
    digest = hashlib.sha256(raw_bytes).hexdigest()
    return safe_orig, ext, resource_kind, mime_type, raw_bytes, digest


def verify_remote_resource_url(
    url: str,
    *,
    expected_category: str = "direct_pdf",
    timeout: int = 12,
    download_pdf_bytes: bool = False,
) -> Dict[str, object]:
    """
    Validates a remote textbook/webpage URL safely (with SSRF checks) without bypassing
    copyright, login gates, or access restrictions.

    - For `direct_pdf`: requires HTTP 200, confirms PDF bytes (`%PDF-`) and verifies
      the document opens cleanly with `pypdf.PdfReader` (> 0 pages). Rejects HTML pages.
    - For `textbook_webpage` / `external_website`: checks reachability cleanly.
    """
    from datetime import datetime, timezone

    checked_at = datetime.now(timezone.utc)
    try:
        current_url = validate_safe_external_url(url, block_private_ips=True)
    except HTTPException as exc:
        return {
            "is_valid": False,
            "is_pdf": False,
            "http_status_code": None,
            "mime_type": None,
            "pages_count": None,
            "file_size_bytes": None,
            "content_hash": None,
            "final_url": url,
            "error": str(exc.detail),
            "verified_at": checked_at,
        }

    if not current_url:
        return {
            "is_valid": False,
            "is_pdf": False,
            "http_status_code": None,
            "mime_type": None,
            "pages_count": None,
            "file_size_bytes": None,
            "content_hash": None,
            "final_url": url,
            "error": "A valid http:// or https:// URL is required.",
            "verified_at": checked_at,
        }

    resp = None
    for _ in range(4):
        try:
            current_url = validate_safe_external_url(current_url, block_private_ips=True)
            resp = requests.get(
                current_url,
                headers={"User-Agent": "SmartLearn-AI-Verifier/1.0"},
                timeout=timeout,
                stream=True,
                allow_redirects=False,
            )
        except HTTPException as exc:
            return {
                "is_valid": False,
                "is_pdf": False,
                "http_status_code": None,
                "mime_type": None,
                "pages_count": None,
                "file_size_bytes": None,
                "content_hash": None,
                "final_url": current_url or url,
                "error": str(exc.detail),
                "verified_at": checked_at,
            }
        except requests.RequestException as exc:
            return {
                "is_valid": False,
                "is_pdf": False,
                "http_status_code": None,
                "mime_type": None,
                "pages_count": None,
                "file_size_bytes": None,
                "content_hash": None,
                "final_url": current_url or url,
                "error": f"Request failed: {exc}",
                "verified_at": checked_at,
            }

        if resp.status_code in (301, 302, 303, 307, 308):
            loc = resp.headers.get("Location")
            resp.close()
            if not loc:
                return {
                    "is_valid": False,
                    "is_pdf": False,
                    "http_status_code": resp.status_code,
                    "mime_type": None,
                    "pages_count": None,
                    "file_size_bytes": None,
                    "content_hash": None,
                    "final_url": current_url,
                    "error": "Redirect location missing.",
                    "verified_at": checked_at,
                }
            current_url = urljoin(current_url, loc)
            continue
        break
    else:
        return {
            "is_valid": False,
            "is_pdf": False,
            "http_status_code": None,
            "mime_type": None,
            "pages_count": None,
            "file_size_bytes": None,
            "content_hash": None,
            "final_url": current_url,
            "error": "Too many redirects.",
            "verified_at": checked_at,
        }

    status_code = resp.status_code
    ct = (resp.headers.get("Content-Type") or "").lower().split(";")[0].strip()

    if status_code >= 400:
        resp.close()
        reason = (
            "Access restricted or authorization required (not bypassed)."
            if status_code in (401, 403)
            else f"Server returned HTTP {status_code}."
        )
        return {
            "is_valid": False,
            "is_pdf": False,
            "http_status_code": status_code,
            "mime_type": ct,
            "pages_count": None,
            "file_size_bytes": None,
            "content_hash": None,
            "final_url": current_url,
            "error": reason,
            "verified_at": checked_at,
        }

    if expected_category != "direct_pdf":
        resp.close()
        return {
            "is_valid": True,
            "is_pdf": ("pdf" in ct),
            "http_status_code": status_code,
            "mime_type": ct or "text/html",
            "pages_count": None,
            "file_size_bytes": None,
            "content_hash": None,
            "final_url": current_url,
            "error": None,
            "verified_at": checked_at,
        }

    # For direct_pdf, confirm content is genuinely a valid openable PDF (never HTML)
    chunks: List[bytes] = []
    total = 0
    try:
        for chunk in resp.iter_content(chunk_size=65536):
            if not chunk:
                continue
            if total == 0:
                head = chunk.lstrip()
                if "text/html" in ct or head.lower().startswith((b"<!doctype html", b"<html")):
                    return {
                        "is_valid": False,
                        "is_pdf": False,
                        "http_status_code": status_code,
                        "mime_type": ct or "text/html",
                        "pages_count": None,
                        "file_size_bytes": None,
                        "content_hash": None,
                        "final_url": current_url,
                        "error": "URL returned an HTML webpage instead of a direct PDF. Categorize it as Official Textbook Webpage instead.",
                        "verified_at": checked_at,
                    }
            total += len(chunk)
            if total > MAX_UPLOAD_BYTES:
                return {
                    "is_valid": False,
                    "is_pdf": False,
                    "http_status_code": 413,
                    "mime_type": ct,
                    "pages_count": None,
                    "file_size_bytes": total,
                    "content_hash": None,
                    "final_url": current_url,
                    "error": "Remote PDF exceeds 100 MB maximum limit.",
                    "verified_at": checked_at,
                }
            chunks.append(chunk)
    finally:
        resp.close()

    raw_bytes = b"".join(chunks)
    if not raw_bytes.lstrip().startswith(b"%PDF"):
        return {
            "is_valid": False,
            "is_pdf": False,
            "http_status_code": status_code,
            "mime_type": ct,
            "pages_count": None,
            "file_size_bytes": len(raw_bytes),
            "content_hash": None,
            "final_url": current_url,
            "error": "Remote response does not contain valid %PDF file headers.",
            "verified_at": checked_at,
        }

    try:
        reader = PdfReader(BytesIO(raw_bytes))
        pages_count = len(reader.pages)
        if pages_count <= 0:
            raise ValueError("PDF has 0 pages.")
    except Exception as exc:
        return {
            "is_valid": False,
            "is_pdf": False,
            "http_status_code": status_code,
            "mime_type": "application/pdf",
            "pages_count": 0,
            "file_size_bytes": len(raw_bytes),
            "content_hash": None,
            "final_url": current_url,
            "error": f"PDF file could not be opened: {exc}",
            "verified_at": checked_at,
        }

    result: Dict[str, object] = {
        "is_valid": True,
        "is_pdf": True,
        "http_status_code": status_code,
        "mime_type": "application/pdf",
        "pages_count": pages_count,
        "file_size_bytes": len(raw_bytes),
        "content_hash": hashlib.sha256(raw_bytes).hexdigest(),
        "final_url": current_url,
        "error": None,
        "verified_at": checked_at,
    }
    if download_pdf_bytes:
        result["raw_bytes"] = raw_bytes
    return result


def resolve_storage_path(relative_path: Optional[str]) -> Optional[str]:
    if not relative_path:
        return None
    base_abs = os.path.abspath(LIBRARY_STORAGE_DIR)
    candidate = os.path.abspath(os.path.join(base_abs, relative_path))
    if not candidate.startswith(base_abs + os.sep) and candidate != base_abs:
        return None
    return candidate


def remove_storage_file(relative_path: Optional[str]) -> None:
    resolved = resolve_storage_path(relative_path)
    if resolved and os.path.isfile(resolved):
        try:
            os.remove(resolved)
        except OSError:
            pass


def build_logical_folder(
    *,
    grade_name: Optional[str] = None,
    grade_slug: Optional[str] = None,
    stream_name: Optional[str] = None,
    stream_slug: Optional[str] = None,
    subject_name: Optional[str] = None,
    subject_code: Optional[str] = None,
    institution_code: Optional[str] = None,
    department_name: Optional[str] = None,
    course_code: Optional[str] = None,
    category_slug: Optional[str] = None,
) -> str:
    """
    Organizes stored curriculum imports under a clean hierarchy matching:
      Curriculum/Grade 9/<Subject>/<Category>
      Curriculum/Grade 11/<Stream>/<Subject>/<Category>
      Curriculum/University/<Institution>/<Department>/<Course>/<Category>
    """
    cat = slugify_segment(category_slug, "resources")
    if course_code or institution_code:
        parts = [
            "Curriculum",
            "University",
            folder_label_segment(institution_code, "Institution"),
            folder_label_segment(department_name, "Department"),
            folder_label_segment(course_code, "Course"),
            cat,
        ]
    else:
        g_folder = folder_label_segment(grade_name or grade_slug, "General")
        s_folder = folder_label_segment(subject_name or subject_code, "Subject")
        st_label = stream_name or stream_slug
        if st_label:
            parts = [
                "Curriculum",
                g_folder,
                folder_label_segment(st_label, "Stream"),
                s_folder,
                cat,
            ]
        else:
            parts = ["Curriculum", g_folder, s_folder, cat]
    return os.path.join(*parts)


def _extract_embedded_pdf_cover(reader: PdfReader) -> Optional[Image.Image]:
    if not reader.pages:
        return None
    best_img: Optional[Image.Image] = None
    best_area = 0
    try:
        first_page = reader.pages[0]
        images = getattr(first_page, "images", None) or []
        for img_file in images:
            try:
                pil_img = Image.open(BytesIO(img_file.data)).convert("RGB")
                area = pil_img.width * pil_img.height
                if pil_img.width >= 80 and pil_img.height >= 80 and area > best_area:
                    best_area = area
                    best_img = pil_img
            except Exception:
                continue
    except Exception:
        return None
    return best_img


def _load_font(size: int, bold: bool = False):
    candidates = (
        [
            "C:/Windows/Fonts/arialbd.ttf",
            "C:/Windows/Fonts/segoeuib.ttf",
            "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        ]
        if bold
        else [
            "C:/Windows/Fonts/arial.ttf",
            "C:/Windows/Fonts/segoeui.ttf",
            "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        ]
    )
    for path in candidates:
        if os.path.isfile(path):
            try:
                return ImageFont.truetype(path, size=size)
            except Exception:
                continue
    return ImageFont.load_default()


def _wrap_lines(text: str, max_chars: int, max_lines: int) -> List[str]:
    words = (text or "").split()
    if not words:
        return []
    lines: List[str] = []
    current = ""
    for word in words:
        trial = f"{current} {word}".strip()
        if len(trial) <= max_chars:
            current = trial
        else:
            if current:
                lines.append(current)
            current = word[:max_chars]
            if len(lines) >= max_lines - 1:
                break
    if current and len(lines) < max_lines:
        lines.append(current)
    return lines[:max_lines]


def generate_cover_thumbnail(
    *,
    resource_key: str,
    title: str,
    subtitle: str,
    badge: str,
    pages_count: int,
    resource_kind: str = "pdf",
    accent_hex: str = "#2563EB",
    reader: Optional[PdfReader] = None,
) -> str:
    """
    Generates a crisp PNG thumbnail (from embedded PDF page 1 artwork if present,
    otherwise a clean high-resolution typographic cover card) and returns its path relative to LIBRARY_STORAGE_DIR.
    """
    thumb_name = f"thumb_{resource_key}_{uuid.uuid4().hex[:8]}.png"
    rel_thumb_path = os.path.join("thumbnails", thumb_name)
    abs_thumb_path = os.path.join(LIBRARY_STORAGE_DIR, rel_thumb_path)

    embedded = _extract_embedded_pdf_cover(reader) if reader is not None else None
    if embedded is not None:
        embedded.thumbnail((420, 580))
        embedded.save(abs_thumb_path, format="PNG")
        return rel_thumb_path.replace("\\", "/")

    width, height = 420, 560
    img = Image.new("RGB", (width, height), "#0B1633")
    draw = ImageDraw.Draw(img)

    clean_hex = (accent_hex or "#2563EB").lstrip("#")
    try:
        accent_rgb = tuple(int(clean_hex[i : i + 2], 16) for i in (0, 2, 4))
    except Exception:
        accent_rgb = (37, 99, 235)

    draw.rectangle([0, 0, width, 152], fill=accent_rgb)
    draw.rectangle([0, 0, 14, height], fill=(56, 189, 248))
    draw.rectangle([28, 34, 340, 74], fill=(10, 22, 51))
    draw.rectangle([28, 496, width - 28, 499], fill=(56, 189, 248))

    font_badge = _load_font(16, bold=True)
    font_title = _load_font(28, bold=True)
    font_sub = _load_font(18, bold=False)
    font_footer = _load_font(15, bold=False)

    draw.text((40, 44), (badge or "SMARTLEARN LIBRARY")[:26].upper(), fill=(125, 211, 252), font=font_badge)

    y = 186
    for line in _wrap_lines(title, max_chars=21, max_lines=5):
        draw.text((34, y), line, fill=(255, 255, 255), font=font_title)
        y += 38

    if subtitle:
        y += 14
        for line in _wrap_lines(subtitle, max_chars=30, max_lines=3):
            draw.text((34, y), line, fill=(186, 206, 235), font=font_sub)
            y += 26

    unit = "Slides" if resource_kind == "pptx" else ("Sections" if resource_kind == "docx" else "Pages")
    footer_text = f"{pages_count} {unit} • SmartLearn Library"
    draw.text((34, 514), footer_text, fill=(203, 213, 225), font=font_footer)

    img.save(abs_thumb_path, format="PNG")
    return rel_thumb_path.replace("\\", "/")


def inspect_upload_hash_and_type(upload: UploadFile) -> Tuple[str, str, str, str, bytes, str]:
    raw_name = os.path.basename(upload.filename or "resource.pdf")
    safe_orig = re.sub(r"[^a-zA-Z0-9._-]+", "_", raw_name) or "resource.pdf"
    ext = os.path.splitext(safe_orig)[1].lower()
    if ext not in SUPPORTED_DOCUMENT_TYPES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Unsupported file '{safe_orig}'. Allowed formats: PDF (.pdf), Word (.docx), PowerPoint (.pptx).",
        )

    raw_bytes = upload.file.read()
    size_bytes = len(raw_bytes)
    if size_bytes == 0:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Uploaded file '{safe_orig}' is empty.",
        )
    if size_bytes > MAX_UPLOAD_BYTES:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail=f"File '{safe_orig}' exceeds maximum size of 100 MB.",
        )

    resource_kind, mime_type = SUPPORTED_DOCUMENT_TYPES[ext]
    digest = hashlib.sha256(raw_bytes).hexdigest()
    return safe_orig, ext, resource_kind, mime_type, raw_bytes, digest


def process_and_save_document(
    *,
    upload: UploadFile,
    logical_folder: str,
    title: str,
    subtitle: str,
    badge: str,
    accent_hex: str = "#2563EB",
    pre_read: Optional[Tuple[str, str, str, str, bytes, str]] = None,
) -> ProcessedDocument:
    """
    Validates an uploaded PDF, DOCX, or PPTX file, extracts structured page/section/slide
    text & counts, computes SHA-256 hash, stores under Curriculum/ logical folder, and
    generates a PNG cover thumbnail.
    """
    if pre_read is not None:
        safe_orig, ext, resource_kind, mime_type, raw_bytes, digest = pre_read
    else:
        safe_orig, ext, resource_kind, mime_type, raw_bytes, digest = inspect_upload_hash_and_type(upload)

    size_bytes = len(raw_bytes)
    pdf_reader: Optional[PdfReader] = None
    pages_text: Dict[str, str] = {}
    pages_count = 1

    if ext == ".pdf":
        if not raw_bytes.lstrip().startswith(b"%PDF"):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"File '{safe_orig}' does not have a valid PDF signature.",
            )
        try:
            pdf_reader = PdfReader(BytesIO(raw_bytes))
            pages_count = max(1, len(pdf_reader.pages))
        except Exception as exc:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Could not parse PDF '{safe_orig}': {exc}",
            )
        for idx in range(min(pages_count, MAX_EXTRACTED_PAGES)):
            try:
                txt = (pdf_reader.pages[idx].extract_text() or "").strip()
                if txt:
                    pages_text[str(idx + 1)] = txt[:4000]
            except Exception:
                continue

    elif ext == ".docx":
        if not raw_bytes.startswith(b"PK"):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"File '{safe_orig}' is not a valid Word (.docx) package.",
            )
        try:
            doc = DocxDocument(BytesIO(raw_bytes))
        except Exception as exc:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Could not parse Word document '{safe_orig}': {exc}",
            )
        paragraphs = [p.text.strip() for p in doc.paragraphs if p.text and p.text.strip()]
        chunks: List[str] = []
        buf = ""
        for p in paragraphs:
            candidate = f"{buf}\n\n{p}".strip() if buf else p
            if len(candidate) > 1600 and buf:
                chunks.append(buf)
                buf = p[:3500]
            else:
                buf = candidate
            if len(chunks) >= MAX_EXTRACTED_PAGES - 1:
                break
        if buf:
            chunks.append(buf)
        pages_count = max(1, len(chunks))
        for idx, ch in enumerate(chunks, start=1):
            pages_text[str(idx)] = ch[:4000]

    elif ext == ".pptx":
        if not raw_bytes.startswith(b"PK"):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"File '{safe_orig}' is not a valid PowerPoint (.pptx) package.",
            )
        try:
            prs = Presentation(BytesIO(raw_bytes))
        except Exception as exc:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Could not parse PowerPoint deck '{safe_orig}': {exc}",
            )
        pages_count = max(1, len(prs.slides))
        for idx, slide in enumerate(prs.slides, start=1):
            if idx > MAX_EXTRACTED_PAGES:
                break
            lines: List[str] = []
            for shape in slide.shapes:
                if getattr(shape, "has_text_frame", False) and shape.text_frame:
                    txt = shape.text_frame.text.strip()
                    if txt:
                        lines.append(txt)
            slide_text = "\n".join(lines).strip()
            if slide_text:
                pages_text[str(idx)] = f"[Slide {idx}]\n{slide_text}"[:4000]

    target_dir = os.path.join(LIBRARY_STORAGE_DIR, logical_folder)
    os.makedirs(target_dir, exist_ok=True)
    stored_filename = f"{uuid.uuid4().hex[:16]}_{safe_orig}"
    rel_file_path = os.path.join(logical_folder, stored_filename).replace("\\", "/")
    abs_file_path = os.path.join(LIBRARY_STORAGE_DIR, rel_file_path)

    with open(abs_file_path, "wb") as fh:
        fh.write(raw_bytes)

    rel_thumb = generate_cover_thumbnail(
        resource_key=uuid.uuid4().hex[:10],
        title=title or safe_orig,
        subtitle=subtitle,
        badge=badge,
        pages_count=pages_count,
        resource_kind=resource_kind,
        accent_hex=accent_hex,
        reader=pdf_reader,
    )

    return ProcessedDocument(
        rel_file_path=rel_file_path,
        original_filename=safe_orig,
        resource_kind=resource_kind,
        mime_type=mime_type,
        file_size_bytes=size_bytes,
        pages_count=pages_count,
        content_hash=digest,
        extracted_text_json=json.dumps(pages_text, ensure_ascii=False),
        rel_thumb_path=rel_thumb,
    )
