"""Tệp học sinh gửi (ảnh / PDF / Word) -> danh sách file Claude đọc được (ảnh trang + chữ)."""
import os
import re
import zipfile

TOI_DA_TRANG = 20
M = "http://schemas.openxmlformats.org/officeDocument/2006/math"
W = "http://schemas.openxmlformats.org/wordprocessingml/2006/main"


def loai(data, ctype):
    """(đuôi) theo nội dung thật; None nếu không nhận."""
    if data[:3] == b"\xff\xd8\xff":
        return "jpg"
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        return "png"
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "webp"
    if data[:5] == b"%PDF-":
        return "pdf"
    if data[:2] == b"PK" and ("word" in ctype or "officedocument" in ctype or ctype in ("", "application/octet-stream", "application/zip")):
        try:
            import io
            with zipfile.ZipFile(io.BytesIO(data)) as z:
                if "word/document.xml" in z.namelist():
                    return "docx"
        except zipfile.BadZipFile:
            return None
    return None


def _pdf(p):
    import pypdfium2 as pdfium
    d = pdfium.PdfDocument(p)
    ra = []
    try:
        n = min(len(d), TOI_DA_TRANG)
        for i in range(n):
            q = f"{p[:-4]}_p{i + 1:02d}.jpg"
            if not os.path.exists(q):
                trang = d[i]
                w = trang.get_width()
                trang.render(scale=min(2.5, 1600 / max(w, 1))).to_pil().convert("RGB").save(q, quality=85)
                trang.close()
            ra.append(q)
        # chữ có sẵn trong PDF (đề đánh máy) giúp chép đúng hơn; PDF scan thì rỗng
        txt = f"{p[:-4]}.txt"
        if not os.path.exists(txt):
            chu = []
            for i in range(n):
                tp = d[i].get_textpage()
                chu.append(f"--- Trang {i + 1} ---\n" + tp.get_text_range())
                tp.close()
            s = "\n".join(chu)
            if len(re.sub(r"\s|-+ Trang \d+ -+", "", s)) > 40:
                with open(txt, "w", encoding="utf-8") as f:
                    f.write(s)
        if os.path.exists(txt):
            ra.insert(0, txt)
        if len(d) > n:
            ra.append(f"(PDF có {len(d)} trang, chỉ lấy {n} trang đầu)")
    finally:
        d.close()
    return ra


def _docx(p):
    """Chữ (kể cả công thức Word, viết phẳng) + bảng + ảnh nhúng."""
    from lxml import etree
    md = f"{p[:-5]}.md"
    thu_muc = f"{p[:-5]}_anh"
    with zipfile.ZipFile(p) as z:
        if not os.path.exists(md):
            goc = etree.fromstring(z.read("word/document.xml"))
            dong = []
            for el in goc.iter(f"{{{W}}}p", f"{{{W}}}tbl"):
                if el.tag == f"{{{W}}}tbl":
                    continue
                s = []
                for t in el.iter(f"{{{W}}}t", f"{{{M}}}t", f"{{{W}}}tab", f"{{{M}}}oMath"):
                    if t.tag == f"{{{M}}}oMath":
                        s.append(" $")  # mở công thức; m:t bên trong nối tiếp
                    elif t.tag == f"{{{W}}}tab":
                        s.append("\t")
                    else:
                        s.append(t.text or "")
                x = "".join(s)
                x = re.sub(r" \$([^$]*)$", r" $\1$", x) if x.count("$") % 2 else x
                trong_bang = any(a.tag == f"{{{W}}}tc" for a in el.iterancestors())
                dong.append(("| " if trong_bang else "") + x)
            with open(md, "w", encoding="utf-8") as f:
                f.write("\n".join(dong))
        anh = [n for n in z.namelist() if n.startswith("word/media/") and n.lower().endswith((".png", ".jpg", ".jpeg"))]
        ra = [md]
        os.makedirs(thu_muc, exist_ok=True)
        for n in anh[:30]:
            q = os.path.join(thu_muc, os.path.basename(n))
            if not os.path.exists(q):
                with open(q, "wb") as f:
                    f.write(z.read(n))
            ra.append(q)
    return ra


def chuan_bi(p):
    """Đường dẫn file đã tải lên -> các file để Claude Read (ảnh giữ nguyên)."""
    if p.endswith(".pdf"):
        return _pdf(p)
    if p.endswith(".docx"):
        return _docx(p)
    return [p]
