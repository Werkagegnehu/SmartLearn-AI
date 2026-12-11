"""
Idempotent seed for academic grading scales, boundaries, and assessment policies.
Seeds ONLY clearly-labelled configurable defaults — never fabricates official grades.
Hooked into backend/app/main.py startup.
"""
from __future__ import annotations

import json
import logging
from decimal import Decimal

from sqlalchemy.orm import Session

from app.models.academic import AssessmentPolicy, GradeBoundary, GradingScale
from app.services.academic_calculator import ETHIOPIAN_UNIVERSITY_DEFAULT_SCALE

logger = logging.getLogger(__name__)


# ---------------------------------------------------------------------------
# Assessment type definitions (school level — configurable by Admin)
# ---------------------------------------------------------------------------

SCHOOL_ASSESSMENT_TYPES = [
    {"key": "assignment",  "label": "Assignment",          "default_weight": 10},
    {"key": "quiz",        "label": "Quiz",                "default_weight": 10},
    {"key": "test",        "label": "Class Test",          "default_weight": 10},
    {"key": "practical",   "label": "Practical / Lab",     "default_weight": 10},
    {"key": "midterm",     "label": "Mid-Term Exam",        "default_weight": 30},
    {"key": "final_exam",  "label": "Final Exam",          "default_weight": 50},
    {"key": "custom",      "label": "Custom Assessment",   "default_weight": 0},
]

UNIVERSITY_ASSESSMENT_TYPES = [
    {"key": "assignment",  "label": "Assignments / Homework", "default_weight": 10},
    {"key": "quiz",        "label": "Quizzes",                "default_weight": 10},
    {"key": "lab",         "label": "Laboratory / Practical", "default_weight": 10},
    {"key": "midterm",     "label": "Mid-Term Exam",          "default_weight": 30},
    {"key": "final_exam",  "label": "Final Examination",      "default_weight": 50},
    {"key": "project",     "label": "Project / Thesis",       "default_weight": 0},
    {"key": "custom",      "label": "Custom Assessment",      "default_weight": 0},
]


def _ensure_grading_scale(
    db: Session,
    *,
    code: str,
    name: str,
    scope: str,
    max_gp: str,
    passing_pct: str,
    rounding_decimals: int,
    description: str,
    boundaries: list[dict],
    is_default: bool = False,
) -> GradingScale:
    scale = db.query(GradingScale).filter(GradingScale.code == code).first()
    if not scale:
        scale = GradingScale(
            code=code,
            name=name,
            education_level_scope=scope,
            max_grade_point=Decimal(max_gp),
            passing_percentage=Decimal(passing_pct),
            rounding_decimals=rounding_decimals,
            description=description,
            is_default=is_default,
            is_published=True,
            is_archived=False,
        )
        db.add(scale)
        db.flush()
        for b in boundaries:
            boundary = GradeBoundary(
                grading_scale_id=scale.id,
                letter_grade=b["letter"],
                min_percentage=Decimal(str(b["min"])) if b.get("min") is not None else None,
                max_percentage=Decimal(str(b["max"])) if b.get("max") is not None else None,
                grade_point=Decimal(str(b["gp"])) if b.get("gp") is not None else None,
                is_passing=b.get("passing", True),
                counts_in_gpa=b.get("counts_gpa", True),
                counts_earned_credits=b.get("counts_earned", True),
                grade_status=b.get("status", "completed"),
                description=b.get("description", ""),
                display_order=b.get("order", 1),
            )
            db.add(boundary)
        logger.info("Seeded grading scale: %s", code)
    return scale


def _ensure_assessment_policy(
    db: Session,
    *,
    code: str,
    name: str,
    scope_slug: str,
    passing_pct: str,
    assessment_types: list[dict],
    description: str,
    is_default: bool = False,
) -> AssessmentPolicy:
    policy = db.query(AssessmentPolicy).filter(AssessmentPolicy.code == code).first()
    if not policy:
        policy = AssessmentPolicy(
            code=code,
            name=name,
            passing_percentage=Decimal(passing_pct),
            assessment_types_json=json.dumps(assessment_types),
            default_weights_json=json.dumps({a["key"]: a["default_weight"] for a in assessment_types}),
            description=description,
            is_default=is_default,
            is_published=True,
            is_archived=False,
        )
        db.add(policy)
        db.flush()
        logger.info("Seeded assessment policy: %s", code)
    return policy


def seed_academic_defaults(db: Session) -> None:
    """
    Idempotently seeds the configurable grading scales and assessment policies.
    Admin can edit, override, or extend these at any time via the Admin dashboard.
    """
    try:
        # 1. Ethiopian University Default Grading Scale (4.0 scale — configurable per institution)
        uni_boundaries = []
        for order, (letter, min_p, max_p, gp, is_passing, desc) in enumerate(ETHIOPIAN_UNIVERSITY_DEFAULT_SCALE, 1):
            status = "completed"
            counts_gpa = True
            counts_earned = True
            if letter in ("W",):
                status = "withdrawn"
                counts_gpa = False
                counts_earned = False
            elif letter in ("I",):
                status = "incomplete"
                counts_gpa = False
                counts_earned = False
            elif letter in ("P", "NP"):
                status = "pass_fail_pass" if letter == "P" else "pass_fail_fail"
                counts_gpa = False
                counts_earned = letter == "P"
            uni_boundaries.append({
                "letter": letter,
                "min": float(min_p) if min_p is not None else None,
                "max": float(max_p) if max_p is not None else None,
                "gp": float(gp) if gp is not None else None,
                "passing": is_passing,
                "counts_gpa": counts_gpa,
                "counts_earned": counts_earned,
                "status": status,
                "description": desc,
                "order": order,
            })

        _ensure_grading_scale(
            db,
            code="ETH-UNIV-DEFAULT-4.0",
            name="Ethiopian University Standard — 4.0 Scale (Configurable Default)",
            scope="university",
            max_gp="4.00",
            passing_pct="50.00",
            rounding_decimals=2,
            description=(
                "Standard 4.0 scale used at most Ethiopian public universities. "
                "Admin can clone or override per institution and academic year. "
                "This entry is a configurable default — not an official policy."
            ),
            boundaries=uni_boundaries,
            is_default=True,
        )

        # 2. Assessment policies
        _ensure_assessment_policy(
            db,
            code="ETH-SCHOOL-DEFAULT",
            name="Ethiopian Secondary School Assessment (Configurable Default)",
            scope_slug="high_school",
            passing_pct="50.00",
            assessment_types=SCHOOL_ASSESSMENT_TYPES,
            description=(
                "Configurable assessment type weights for Grade 9–12. "
                "Admin can adjust weights and types per grade and academic year."
            ),
            is_default=True,
        )

        _ensure_assessment_policy(
            db,
            code="ETH-UNIV-DEFAULT",
            name="Ethiopian University Assessment (Configurable Default)",
            scope_slug="university",
            passing_pct="50.00",
            assessment_types=UNIVERSITY_ASSESSMENT_TYPES,
            description=(
                "Configurable university assessment types and weights. "
                "Institution/Admin can override per faculty, department, or course."
            ),
            is_default=False,
        )

        db.commit()
        logger.info("Academic defaults seeded successfully.")
    except Exception as exc:
        db.rollback()
        logger.warning("academic seed warning (non-fatal): %s", exc)
