"""
Server-authoritative academic calculation engine.
All arithmetic uses Python Decimal for precision.
No mock data, no silent clamping, no fabricated official grades.
"""
from __future__ import annotations

import json
from decimal import ROUND_HALF_UP, Decimal, InvalidOperation
from typing import Any, Dict, List, Optional, Tuple

ZERO = Decimal("0")
ONE_HUNDRED = Decimal("100")


# ---------------------------------------------------------------------------
# Ethiopian university default grading scale (seed only — Admin can override)
# ---------------------------------------------------------------------------
ETHIOPIAN_UNIVERSITY_DEFAULT_SCALE = [
    # letter, min%, max%, grade_point, is_passing, description
    ("A+", Decimal("95"), Decimal("100"),  Decimal("4.0"), True, "Outstanding"),
    ("A",  Decimal("90"), Decimal("94.99"), Decimal("4.0"), True, "Excellent"),
    ("A-", Decimal("85"), Decimal("89.99"), Decimal("3.75"), True, "Very Good"),
    ("B+", Decimal("80"), Decimal("84.99"), Decimal("3.5"),  True, "Good"),
    ("B",  Decimal("75"), Decimal("79.99"), Decimal("3.0"),  True, "Above Average"),
    ("B-", Decimal("70"), Decimal("74.99"), Decimal("2.75"), True, "Average"),
    ("C+", Decimal("65"), Decimal("69.99"), Decimal("2.5"),  True, "Below Average"),
    ("C",  Decimal("60"), Decimal("64.99"), Decimal("2.0"),  True, "Satisfactory"),
    ("C-", Decimal("55"), Decimal("59.99"), Decimal("1.75"), True, "Pass"),
    ("D",  Decimal("50"), Decimal("54.99"), Decimal("1.0"),  True, "Minimum Pass"),
    ("F",  ZERO,          Decimal("49.99"), ZERO,            False, "Fail"),
    ("W",  None,          None,             None,            False, "Withdrawn — excluded from GPA"),
    ("I",  None,          None,             None,            False, "Incomplete — excluded from GPA"),
    ("P",  None,          None,             None,            True,  "Pass (Pass/Fail course — excluded from GPA)"),
    ("NP", None,          None,             None,            False, "No Pass (Pass/Fail course — excluded from GPA)"),
]

# Fallback school grade points for legacy/unknown scales
LEGACY_GRADE_POINTS: Dict[str, float] = {
    "A+": 4.0, "A": 4.0, "A-": 3.75,
    "B+": 3.5, "B": 3.0, "B-": 2.75,
    "C+": 2.5, "C": 2.0, "C-": 1.75,
    "D": 1.0, "F": 0.0,
    "P": None, "NP": None, "W": None, "I": None,
}


# ---------------------------------------------------------------------------
# Validation helpers
# ---------------------------------------------------------------------------

class CalcError(ValueError):
    """Raised when input data is invalid — message is user-visible."""


def _to_decimal(val: Any, label: str, *, min_val: Optional[Decimal] = None, max_val: Optional[Decimal] = None) -> Decimal:
    try:
        d = Decimal(str(val))
    except InvalidOperation:
        raise CalcError(f"{label}: '{val}' is not a valid number.")
    if min_val is not None and d < min_val:
        raise CalcError(f"{label} must be ≥ {min_val} (got {d}).")
    if max_val is not None and d > max_val:
        raise CalcError(f"{label} must be ≤ {max_val} (got {d}).")
    return d


def _round(val: Decimal, decimals: int = 2) -> Decimal:
    quantizer = Decimal(10) ** -decimals
    return val.quantize(quantizer, rounding=ROUND_HALF_UP)


# ---------------------------------------------------------------------------
# School subject weighted assessment calculator
# ---------------------------------------------------------------------------

class AssessmentItem:
    def __init__(
        self,
        *,
        name: str,
        assessment_type: str,
        max_marks: Any,
        obtained_marks: Optional[Any],  # None = not yet completed
        weight: Any,
        is_completed: bool = True,
        notes: str = "",
    ):
        self.name = name
        self.assessment_type = assessment_type
        self.max_marks = _to_decimal(max_marks, f"Max marks for '{name}'", min_val=Decimal("0.01"))
        self.weight = _to_decimal(weight, f"Weight for '{name}'", min_val=ZERO, max_val=ONE_HUNDRED)
        self.is_completed = is_completed
        self.notes = notes

        if obtained_marks is not None:
            if not is_completed:
                raise CalcError(f"'{name}': cannot supply obtained_marks when is_completed is False.")
            self.obtained_marks: Optional[Decimal] = _to_decimal(
                obtained_marks, f"Obtained marks for '{name}'",
                min_val=ZERO, max_val=self.max_marks,
            )
        else:
            self.obtained_marks = None
            self.is_completed = False

    @property
    def weighted_contribution(self) -> Decimal:
        if not self.is_completed or self.obtained_marks is None:
            return ZERO
        return (self.obtained_marks / self.max_marks) * self.weight


def calculate_subject_result(assessments: List[AssessmentItem], *, passing_percentage: Decimal = Decimal("50")) -> Dict[str, Any]:
    """
    Calculate weighted assessment result for a school subject.

    Returns a dict with:
    - weighted_percentage: earned so far (from completed assessments)
    - completed_weight: total weight of completed assessments
    - remaining_weight: total weight of non-completed assessments
    - total_obtained_marks, total_max_marks (sum of completed)
    - is_final: True when no remaining assessments
    - final_percentage: set only when is_final
    - is_passing: based on final_percentage vs passing_percentage (only when final)
    """
    completed_weight = ZERO
    remaining_weight = ZERO
    total_obtained = ZERO
    total_max = ZERO
    earned_weighted = ZERO

    for a in assessments:
        if a.is_completed:
            completed_weight += a.weight
            total_obtained += a.obtained_marks
            total_max += a.max_marks
            earned_weighted += a.weighted_contribution
        else:
            remaining_weight += a.weight

    weighted_pct = _round(earned_weighted, 4) if completed_weight > ZERO else ZERO
    is_final = remaining_weight == ZERO

    result: Dict[str, Any] = {
        "weighted_percentage": float(_round(weighted_pct, 2)),
        "completed_weight": float(_round(completed_weight, 2)),
        "remaining_weight": float(_round(remaining_weight, 2)),
        "total_obtained_marks": float(_round(total_obtained, 2)),
        "total_max_marks": float(_round(total_max, 2)),
        "is_final": is_final,
        "final_percentage": float(_round(weighted_pct, 2)) if is_final else None,
        "is_passing": (weighted_pct >= passing_percentage) if is_final else None,
        "assessment_detail": [
            {
                "name": a.name,
                "type": a.assessment_type,
                "obtained": float(a.obtained_marks) if a.obtained_marks is not None else None,
                "max": float(a.max_marks),
                "weight": float(a.weight),
                "contribution": float(_round(a.weighted_contribution, 4)),
                "is_completed": a.is_completed,
            }
            for a in assessments
        ],
    }
    return result


# ---------------------------------------------------------------------------
# School subject target planner
# ---------------------------------------------------------------------------

def calculate_subject_target(
    *,
    earned_weighted_pct: Any,
    completed_weight: Any,
    remaining_weight: Any,
    target_percentage: Any,
    max_possible_per_assessment_pct: Decimal = ONE_HUNDRED,
) -> Dict[str, Any]:
    """
    Calculate the required average score (as %) on remaining assessments to
    achieve target_percentage overall.

    Formula:
        required_average = (target - earned_weighted_pct) / remaining_weight * 100

    Returns a dict with:
    - required_average_remaining (% of each remaining assessment's max)
    - feasibility_status: "achieved" | "achievable" | "unachievable" | "invalid"
    - status_message: user-visible explanation
    - max_possible_final: the best possible final % given remaining assessments

    Strict validation:
    - earned_weighted_pct may not exceed completed_weight (not >100% per weight)
    - target_percentage must be 0–100
    - remaining_weight must be > 0 when target is not already achieved
    """
    earned = _to_decimal(earned_weighted_pct, "Earned weighted %", min_val=ZERO)
    completed = _to_decimal(completed_weight, "Completed weight", min_val=ZERO)
    remaining = _to_decimal(remaining_weight, "Remaining weight", min_val=ZERO)
    target = _to_decimal(target_percentage, "Target %", min_val=ZERO, max_val=ONE_HUNDRED)

    # Sanity: earned should not exceed completed_weight (would mean >100% on some assessment)
    if completed > ZERO and earned > completed:
        raise CalcError(
            f"Earned weighted % ({float(earned):.2f}) exceeds completed weight ({float(completed):.2f}). "
            "Check that obtained marks do not exceed max marks."
        )

    max_possible = earned + remaining  # best case: 100% on all remaining

    # Already achieved?
    if earned >= target:
        return {
            "required_average_remaining": None,
            "max_possible_final": float(_round(max_possible, 2)),
            "feasibility_status": "achieved",
            "status_message": f"You have already achieved {float(_round(earned, 2)):.2f}% — your target of {float(target):.2f}% is met!",
        }

    if remaining == ZERO:
        return {
            "required_average_remaining": None,
            "max_possible_final": float(_round(earned, 2)),
            "feasibility_status": "unachievable",
            "status_message": (
                f"No remaining assessments (remaining weight = 0). "
                f"Your final score is {float(_round(earned, 2)):.2f}% — target {float(target):.2f}% is not achievable."
            ),
        }

    if max_possible < target:
        return {
            "required_average_remaining": None,
            "max_possible_final": float(_round(max_possible, 2)),
            "feasibility_status": "unachievable",
            "status_message": (
                f"Target not achievable with the remaining assessments. "
                f"Even scoring 100% on all remaining ({float(remaining):.0f}% weight) only gives "
                f"{float(_round(max_possible, 2)):.2f}% — below your target of {float(target):.2f}%."
            ),
        }

    gap = target - earned
    required_avg = _round(gap / remaining * ONE_HUNDRED, 4)

    if required_avg > max_possible_per_assessment_pct:
        return {
            "required_average_remaining": float(required_avg),
            "max_possible_final": float(_round(max_possible, 2)),
            "feasibility_status": "unachievable",
            "status_message": (
                f"Target not achievable with the remaining assessments. "
                f"You need {float(_round(required_avg, 2)):.2f}% average on remaining assessments — above 100%."
            ),
        }

    return {
        "required_average_remaining": float(_round(required_avg, 2)),
        "max_possible_final": float(_round(max_possible, 2)),
        "feasibility_status": "achievable",
        "status_message": (
            f"You need {float(_round(required_avg, 2)):.2f}% average on the remaining "
            f"{float(remaining):.0f}-weight assessments to reach {float(target):.2f}%."
        ),
    }


# ---------------------------------------------------------------------------
# University / College GPA & CGPA engine
# ---------------------------------------------------------------------------

class CourseEntry:
    def __init__(
        self,
        *,
        code: str,
        title: str,
        credit_hours: Any,
        letter_grade: str,
        grade_point: Optional[Any],
        grade_status: str = "completed",  # completed, repeated, withdrawn, pass_fail_pass, pass_fail_fail, incomplete
        is_planned: bool = False,
    ):
        self.code = code
        self.title = title
        self.credit_hours = _to_decimal(credit_hours, f"Credit hours for {code}", min_val=Decimal("0.5"))
        self.letter_grade = (letter_grade or "").strip().upper()
        self.grade_status = (grade_status or "completed").lower()
        self.is_planned = is_planned

        raw_gp = None if grade_point is None else grade_point
        if raw_gp is not None:
            try:
                self.grade_point: Optional[Decimal] = _to_decimal(raw_gp, f"Grade point for {code}", min_val=ZERO)
            except CalcError:
                self.grade_point = None
        else:
            self.grade_point = None

    @property
    def counts_in_gpa(self) -> bool:
        return self.grade_status in ("completed", "repeated") and self.grade_point is not None

    @property
    def counts_earned_credits(self) -> bool:
        if self.grade_status in ("withdrawn", "incomplete", "pass_fail_fail"):
            return False
        if self.grade_status == "pass_fail_pass":
            return True
        return self.grade_point is not None and self.grade_point > ZERO


def _resolve_grade_point(letter: str, boundaries: List[Dict]) -> Optional[Decimal]:
    """Resolve grade point from institution's configured boundaries, or legacy fallback."""
    lu = letter.upper()
    for b in boundaries:
        if b.get("letter_grade", "").upper() == lu:
            gp = b.get("grade_point")
            return Decimal(str(gp)) if gp is not None else None
    # Legacy fallback
    legacy = LEGACY_GRADE_POINTS.get(lu)
    return Decimal(str(legacy)) if legacy is not None else None


def calculate_semester_gpa(
    courses: List[CourseEntry],
    *,
    rounding_decimals: int = 2,
    exclude_withdrawn: bool = True,
    exclude_pass_fail_from_gpa: bool = True,
    exclude_incomplete: bool = True,
    repeat_policy: str = "latest_counts",
) -> Dict[str, Any]:
    """
    Calculate semester GPA from a list of CourseEntry objects.
    Applies institution-configured repeat/withdrawn/P-F/incomplete rules.
    Returns attempted_credits, gpa_credits, earned_credits, total_grade_points, semester_gpa.
    """
    # Apply repeat policy if multiple entries share the same course code
    code_groups: Dict[str, List[CourseEntry]] = {}
    for c in courses:
        code_groups.setdefault(c.code, []).append(c)

    effective: List[CourseEntry] = []
    for code, group in code_groups.items():
        if len(group) == 1:
            effective.append(group[0])
        else:
            # Multiple rows for same code — apply repeat policy
            completed = [c for c in group if c.grade_status in ("completed", "repeated")]
            if not completed:
                effective.extend(group)
            elif repeat_policy == "latest_counts":
                for c in completed[:-1]:
                    c.grade_status = "repeated"
                effective.extend(group)
            elif repeat_policy == "highest_counts":
                by_gp = sorted(completed, key=lambda c: c.grade_point or ZERO, reverse=True)
                for c in by_gp[1:]:
                    c.grade_status = "repeated"
                effective.extend(group)
            else:
                effective.extend(group)

    attempted = ZERO
    gpa_credits = ZERO
    earned = ZERO
    total_pts = ZERO
    course_details = []

    for c in effective:
        skip_gpa = False
        if exclude_withdrawn and c.grade_status == "withdrawn":
            skip_gpa = True
        if exclude_incomplete and c.grade_status == "incomplete":
            skip_gpa = True
        if exclude_pass_fail_from_gpa and c.grade_status in ("pass_fail_pass", "pass_fail_fail"):
            skip_gpa = True
        if c.grade_status == "repeated":
            skip_gpa = True

        attempted += c.credit_hours
        if not skip_gpa and c.counts_in_gpa and c.grade_point is not None:
            gpa_credits += c.credit_hours
            total_pts += c.credit_hours * c.grade_point
        if c.counts_earned_credits and not c.is_planned:
            earned += c.credit_hours

        gp_val = float(c.grade_point) if c.grade_point is not None else None
        course_details.append({
            "code": c.code,
            "title": c.title,
            "credit_hours": float(c.credit_hours),
            "letter_grade": c.letter_grade,
            "grade_point": gp_val,
            "grade_status": c.grade_status,
            "counts_in_gpa": not skip_gpa and c.counts_in_gpa,
            "counts_earned_credits": c.counts_earned_credits and not c.is_planned,
            "is_planned": c.is_planned,
        })

    sem_gpa = _round(total_pts / gpa_credits, rounding_decimals) if gpa_credits > ZERO else ZERO

    return {
        "attempted_credits": float(_round(attempted, 2)),
        "gpa_credits": float(_round(gpa_credits, 2)),
        "earned_credits": float(_round(earned, 2)),
        "total_grade_points": float(_round(total_pts, 4)),
        "semester_gpa": float(sem_gpa),
        "course_details": course_details,
    }


def calculate_cgpa(semester_results: List[Dict[str, Any]], *, rounding_decimals: int = 2) -> Dict[str, Any]:
    """
    Calculate CGPA from a list of semester result dicts (each with gpa_credits, total_grade_points).
    Uses unequal-credit weighting — never a simple average of GPAs.
    """
    total_gpa_credits = ZERO
    total_grade_points = ZERO

    for s in semester_results:
        cr = Decimal(str(s.get("gpa_credits") or 0))
        pts = Decimal(str(s.get("total_grade_points") or 0))
        total_gpa_credits += cr
        total_grade_points += pts

    cgpa = _round(total_grade_points / total_gpa_credits, rounding_decimals) if total_gpa_credits > ZERO else ZERO

    return {
        "cumulative_gpa": float(cgpa),
        "total_gpa_credits": float(_round(total_gpa_credits, 2)),
        "total_grade_points": float(_round(total_grade_points, 4)),
    }


# ---------------------------------------------------------------------------
# GPA Target Planner
# ---------------------------------------------------------------------------

def calculate_gpa_target(
    *,
    current_earned_gpa_credits: Any,
    current_grade_points: Any,
    future_credits: Any,
    target_cgpa: Any,
    max_grade_point: Any = Decimal("4.0"),
    rounding_decimals: int = 2,
) -> Dict[str, Any]:
    """
    Calculate the GPA required over future_credits to achieve target_cgpa.

    Required future GPA = (target_cgpa × (completed_credits + future_credits) − current_grade_points) / future_credits

    Keeps actual vs planned vs estimated future strictly separate.
    """
    completed_cr = _to_decimal(current_earned_gpa_credits, "Completed GPA credits", min_val=ZERO)
    grade_pts = _to_decimal(current_grade_points, "Current grade points", min_val=ZERO)
    future_cr = _to_decimal(future_credits, "Future credits", min_val=Decimal("0.5"))
    target = _to_decimal(target_cgpa, "Target CGPA", min_val=ZERO, max_val=_to_decimal(max_grade_point, "Max grade point"))
    max_gp = _to_decimal(max_grade_point, "Max grade point", min_val=Decimal("0.01"))

    total_cr = completed_cr + future_cr
    required_total_pts = target * total_cr
    required_future_pts = required_total_pts - grade_pts
    required_future_gpa = _round(required_future_pts / future_cr, rounding_decimals)

    current_cgpa = _round(grade_pts / completed_cr, rounding_decimals) if completed_cr > ZERO else ZERO
    max_possible_cgpa = _round((grade_pts + max_gp * future_cr) / total_cr, rounding_decimals)

    if required_future_gpa < ZERO:
        return {
            "required_future_gpa": None,
            "required_future_grade_points": float(_round(required_future_pts, 4)),
            "current_cgpa": float(current_cgpa),
            "max_possible_cgpa": float(max_possible_cgpa),
            "feasibility_status": "already_achieved",
            "status_message": (
                f"Your target CGPA of {float(target):.2f} is already achieved. "
                f"Your current CGPA is {float(current_cgpa):.2f}."
            ),
        }

    if required_future_gpa > max_gp:
        return {
            "required_future_gpa": float(required_future_gpa),
            "required_future_grade_points": float(_round(required_future_pts, 4)),
            "current_cgpa": float(current_cgpa),
            "max_possible_cgpa": float(max_possible_cgpa),
            "feasibility_status": "unachievable",
            "status_message": (
                f"Target CGPA of {float(target):.2f} is not achievable. "
                f"You would need a future GPA of {float(required_future_gpa):.2f}, "
                f"which exceeds the maximum grade point of {float(max_gp):.2f}. "
                f"The highest possible CGPA is {float(max_possible_cgpa):.2f}."
            ),
        }

    return {
        "required_future_gpa": float(required_future_gpa),
        "required_future_grade_points": float(_round(required_future_pts, 4)),
        "current_cgpa": float(current_cgpa),
        "max_possible_cgpa": float(max_possible_cgpa),
        "feasibility_status": "achievable",
        "status_message": (
            f"You need a GPA of {float(required_future_gpa):.2f} over your remaining "
            f"{float(future_cr):.1f} credit hours to achieve a CGPA of {float(target):.2f}."
        ),
    }


# ---------------------------------------------------------------------------
# PDF report builder (personal academic record — no official transcript claim)
# ---------------------------------------------------------------------------

DISCLAIMER = "Personal academic calculation — not an official transcript."


def build_pdf_bytes(*, title: str, sections: List[Dict[str, Any]]) -> bytes:
    """
    Build a simple but readable PDF personal academic report using pypdf/reportlab-free
    approach: embed a minimal valid PDF. We use pypdf (already installed) for reading,
    but for writing we build it via Python's built-in string formatting.

    If the content is simple text, we return a minimal hand-crafted PDF. For richer
    output we fall back to a plain-text UTF-8 body wrapped in a PDF shell.
    """
    try:
        from io import BytesIO
        try:
            import reportlab  # noqa: F401 — optional rich output
            from reportlab.lib.pagesizes import A4
            from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
            from reportlab.lib.units import cm
            from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle
            from reportlab.lib import colors

            buf = BytesIO()
            doc = SimpleDocTemplate(buf, pagesize=A4, rightMargin=2*cm, leftMargin=2*cm, topMargin=2*cm, bottomMargin=2*cm)
            styles = getSampleStyleSheet()
            story = []

            story.append(Paragraph(title, styles["Title"]))
            story.append(Spacer(1, 0.3*cm))
            story.append(Paragraph(f'<i>{DISCLAIMER}</i>', styles["Italic"]))
            story.append(Spacer(1, 0.5*cm))

            for sec in sections:
                sec_title = sec.get("title", "")
                if sec_title:
                    story.append(Paragraph(sec_title, styles["Heading2"]))
                rows = sec.get("rows", [])
                if rows:
                    table_data = [list(rows[0].keys())] + [list(r.values()) for r in rows]
                    t = Table(table_data, hAlign="LEFT")
                    t.setStyle(TableStyle([
                        ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#1e3a5f")),
                        ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
                        ("FONTNAME", (0, 0), (-1, 0), "Helvetica-Bold"),
                        ("FONTSIZE", (0, 0), (-1, -1), 9),
                        ("GRID", (0, 0), (-1, -1), 0.5, colors.grey),
                        ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#f0f4f8")]),
                        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
                        ("LEFTPADDING", (0, 0), (-1, -1), 6),
                        ("RIGHTPADDING", (0, 0), (-1, -1), 6),
                    ]))
                    story.append(t)
                    story.append(Spacer(1, 0.3*cm))
                text = sec.get("text", "")
                if text:
                    story.append(Paragraph(text, styles["Normal"]))
                    story.append(Spacer(1, 0.2*cm))

            doc.build(story)
            return buf.getvalue()
        except ImportError:
            pass

        # Minimal hand-crafted PDF fallback (no external library)
        lines = [title, "", DISCLAIMER, ""]
        for sec in sections:
            if sec.get("title"):
                lines.append(f"=== {sec['title']} ===")
            for row in sec.get("rows", []):
                lines.append("  " + "  |  ".join(f"{k}: {v}" for k, v in row.items()))
            if sec.get("text"):
                lines.append(sec["text"])
            lines.append("")

        body_text = "\n".join(lines)
        body_encoded = body_text.encode("latin-1", errors="replace")

        pdf_parts = [
            b"%PDF-1.4\n",
            b"1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n",
            b"2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n",
            b"4 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>\nendobj\n",
        ]
        stream_content = (
            b"BT\n/F1 11 Tf\n50 750 Td\n12 TL\n"
            + b"\n".join(
                b"(" + line.replace("(", r"\(").replace(")", r"\)").encode("latin-1", "replace") + b") Tj T*"
                for line in body_text.splitlines()[:60]
            )
            + b"\nET\n"
        )
        stream_len = len(stream_content)
        page_obj = (
            b"3 0 obj\n<< /Type /Page /Parent 2 0 R "
            b"/MediaBox [0 0 595 842] "
            b"/Resources << /Font << /F1 4 0 R >> >> "
            b"/Contents 5 0 R >>\nendobj\n"
        )
        content_obj = (
            f"5 0 obj\n<< /Length {stream_len} >>\nstream\n".encode()
            + stream_content
            + b"\nendstream\nendobj\n"
        )
        xref_offset = sum(len(p) for p in pdf_parts) + len(page_obj) + len(content_obj)
        trailer = (
            b"xref\n0 6\n0000000000 65535 f \n"
            + b"".join(f"{i*10:010d} 00000 n \n".encode() for i in range(5))
            + f"trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n{xref_offset}\n%%EOF\n".encode()
        )
        return b"".join(pdf_parts) + page_obj + content_obj + trailer

    except Exception:
        return b"%PDF-1.4\n% Error generating report\n%%EOF\n"
