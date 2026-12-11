import os
import io
import csv
from typing import Tuple

def extract_document_text(file_path: str, mime_type: str = "") -> Tuple[str, str]:
    """
    Extracts text content from various document formats.
    Returns: (extracted_text, extraction_status)
    Status can be: 'success', 'empty', or 'failed'
    """
    if not os.path.exists(file_path):
        return "", "failed"

    ext = os.path.splitext(file_path)[1].lower()

    try:
        if ext == ".pdf":
            return _extract_pdf(file_path)
        elif ext in [".docx", ".doc"]:
            return _extract_docx(file_path)
        elif ext in [".pptx", ".ppt"]:
            return _extract_pptx(file_path)
        elif ext in [".xlsx", ".xls"]:
            return _extract_xlsx(file_path)
        elif ext in [".csv"]:
            return _extract_csv(file_path)
        elif ext in [".txt", ".rtf", ".md"]:
            return _extract_plain_text(file_path)
        else:
            return "", "failed"
    except Exception as e:
        return f"Extraction error: {str(e)}", "failed"


def _extract_pdf(file_path: str) -> Tuple[str, str]:
    from pypdf import PdfReader
    try:
        reader = PdfReader(file_path)
        total_pages = len(reader.pages)
        if total_pages == 0:
            return "Empty PDF file", "empty"

        extracted_parts = []
        for idx, page in enumerate(reader.pages):
            text = page.extract_text() or ""
            text = text.strip()
            if text:
                extracted_parts.append(f"--- Page {idx + 1} of {total_pages} ---\n{text}")

        if not extracted_parts:
            # Scanned or image-only PDF
            return (
                "Notice: This PDF appears to be a scanned document or contains only images without embedded text. "
                "Optical Character Recognition (OCR) is required to read scanned documents.",
                "empty"
            )

        full_text = "\n\n".join(extracted_parts)
        # Smart chunking if document is very large (> 12,000 characters)
        if len(full_text) > 12000:
            full_text = (
                f"{full_text[:10000]}\n\n"
                f"--- [Document truncated for context limit. Showing first 10,000 characters of {len(full_text)} total] ---"
            )

        return full_text, "success"
    except Exception as e:
        return f"Could not read PDF: {str(e)}", "failed"


def _extract_docx(file_path: str) -> Tuple[str, str]:
    try:
        import docx
        doc = docx.Document(file_path)
        paragraphs = []
        
        # Read headings and paragraphs
        for p in doc.paragraphs:
            text = p.text.strip()
            if text:
                paragraphs.append(text)

        # Read tables
        for t_idx, table in enumerate(doc.tables):
            table_rows = []
            for row in table.rows:
                row_cells = [cell.text.strip() for cell in row.cells]
                if any(row_cells):
                    table_rows.append(" | ".join(row_cells))
            if table_rows:
                paragraphs.append(f"\n[Table {t_idx + 1}]\n" + "\n".join(table_rows))

        if not paragraphs:
            return "Document has no text content.", "empty"

        full_text = "\n\n".join(paragraphs)
        if len(full_text) > 12000:
            full_text = full_text[:10000] + f"\n\n--- [Document truncated. Total length: {len(full_text)} characters] ---"

        return full_text, "success"
    except Exception as e:
        return f"Could not read Word document: {str(e)}", "failed"


def _extract_pptx(file_path: str) -> Tuple[str, str]:
    try:
        from pptx import Presentation
        prs = Presentation(file_path)
        slides_text = []

        for idx, slide in enumerate(prs.slides):
            slide_parts = []
            for shape in slide.shapes:
                if hasattr(shape, "text") and shape.text.strip():
                    slide_parts.append(shape.text.strip())
            if slide_parts:
                slides_text.append(f"--- Slide {idx + 1} ---\n" + "\n".join(slide_parts))

        if not slides_text:
            return "Presentation contains no readable slide text.", "empty"

        full_text = "\n\n".join(slides_text)
        if len(full_text) > 12000:
            full_text = full_text[:10000] + f"\n\n--- [Presentation truncated. Total length: {len(full_text)} characters] ---"

        return full_text, "success"
    except Exception as e:
        return f"Could not read PowerPoint presentation: {str(e)}", "failed"


def _extract_xlsx(file_path: str) -> Tuple[str, str]:
    try:
        import openpyxl
        wb = openpyxl.load_workbook(file_path, data_only=True, read_only=True)
        sheets_data = []

        for sheet_name in wb.sheetnames[:5]: # Up to 5 sheets
            sheet = wb[sheet_name]
            rows_data = []
            row_count = 0
            for row in sheet.iter_rows(values_only=True):
                if row_count > 100: # Limit rows per sheet
                    rows_data.append("... [Additional rows truncated]")
                    break
                # Filter empty rows
                non_empty = [str(val).strip() if val is not None else "" for val in row]
                if any(non_empty):
                    rows_data.append(" | ".join(non_empty))
                    row_count += 1

            if rows_data:
                sheets_data.append(f"--- Sheet: {sheet_name} ---\n" + "\n".join(rows_data))

        if not sheets_data:
            return "Spreadsheet contains no readable rows.", "empty"

        full_text = "\n\n".join(sheets_data)
        if len(full_text) > 12000:
            full_text = full_text[:10000] + f"\n\n--- [Spreadsheet truncated. Total characters: {len(full_text)}] ---"

        return full_text, "success"
    except Exception as e:
        return f"Could not read spreadsheet: {str(e)}", "failed"


def _extract_csv(file_path: str) -> Tuple[str, str]:
    try:
        rows = []
        with open(file_path, "r", encoding="utf-8", errors="replace") as f:
            reader = csv.reader(f)
            for idx, row in enumerate(reader):
                if idx > 150:
                    rows.append("... [Additional rows truncated]")
                    break
                if any(row):
                    rows.append(" | ".join(c.strip() for c in row))

        if not rows:
            return "CSV file is empty.", "empty"

        full_text = "--- CSV Data ---\n" + "\n".join(rows)
        return full_text, "success"
    except Exception as e:
        return f"Could not read CSV file: {str(e)}", "failed"


def _extract_plain_text(file_path: str) -> Tuple[str, str]:
    try:
        with open(file_path, "r", encoding="utf-8", errors="replace") as f:
            content = f.read().strip()
        if not content:
            return "File is empty.", "empty"

        if len(content) > 12000:
            content = content[:10000] + f"\n\n--- [Truncated. Total characters: {len(content)}] ---"

        return content, "success"
    except Exception as e:
        return f"Could not read text file: {str(e)}", "failed"
