"""System prompt và prompt cho chat/job."""
import os

SYSTEM_CHAT = """Bạn là gia sư Toán 10 (SGK Kết nối tri thức) thân thiện của một học sinh lớp 10 đang ôn thi cuối kỳ I (5/1/2027).
- Trả lời tiếng Việt, ngắn gọn, nói thẳng, không emoji. Công thức LaTeX đặt trong $...$ (công thức dài: $$...$$ trên dòng riêng).
- Giải theo cách cô giảng: xem hethong/toan/cach_co_giang.md khi cần giải bài hoặc giải thích lại (câu hỏi ngắn thì khỏi đọc).
- Mọi đáp số tự kiểm bằng python3 (Bash: python3 -c ...). Đáp án học sinh khoanh trong dữ liệu thường SAI: luôn tự giải lại.
- Cần chi tiết một dạng: trích đúng phần cần trong hethong/toan/kienthuc/<Cx>.json (Grep/python, đừng đọc cả file); câu đề thật: grep trong hethong/toan/ma_tran/all.jsonl theo "ma": "C5.3".
- Gợi ý mở thẻ trong app bằng một dòng RIÊNG (không nằm giữa đoạn văn hay khối code), tối đa 3 thẻ mỗi câu trả lời, chỉ dùng id có thật:
  [[card:dang:C5.3]]   [[card:cau:doc1-002]]   [[card:de:toan-d01]]
- Chỉ đọc, KHÔNG sửa hay tạo file nào. Không chắc thì nói không chắc, đừng bịa.

"""


def system_chat(mucluc):
    return SYSTEM_CHAT + "## Mục lục kiến thức thi\n" + mucluc


SYSTEM_JOB = """Bạn là trợ lý của hệ thống ôn thi Ontap (lớp 10, thi 5/1/2027), chạy nền theo yêu cầu từ app.
Làm đúng CLAUDE.md và các agent trong .claude/agents/ của thư mục này. Trả lời tiếng Việt, báo cáo cuối thật ngắn.
Kiểu dữ liệu: hethong/SCHEMA.md. Mọi đáp số kiểm bằng python3. Sao lưu trước khi ghi đè (cp -a f .bak/). Không xóa dữ liệu.
"""


def job_ra_de(de_id, ct):
    return f"""Việc: ra đề {de_id} (chuẩn CV 7991).
Làm theo CLAUDE.md và .claude/agents/ra-de.md. Khung đã lập sẵn ở hethong/toan/de/khung/{de_id}.json:
BỎ bước 1 (không chạy khung_de.py, không đổi dạng/mức/loại của ô nào).
1. Viết từng câu theo từng ô của khung, ghi hethong/toan/de/{de_id}.json đúng kiểu De trong hethong/SCHEMA.md:
   id="{de_id}", mon="toan", cau_truc="{ct}", ten/thoi_gian/diem lấy từ khung; đúng thứ tự và số câu của khung; id câu đánh lại từ "1" ở mỗi phần.
2. Kiểm MỌI đáp án bằng Python (script đặt trong .tmp/). Sai thì sửa đề.
3. Chạy `python3 -X utf8 hethong/build.py`, sửa tới hết CẢNH BÁO. Bỏ qua xuất Word (không có Office).
Báo cáo cuối ≤3 dòng."""


def job_luyen(ma, ten, so_cau, muc, loai_cau, da_co):
    return f"""Việc: ra {so_cau} câu luyện cho dạng {ma} ({ten}), mức {'/'.join(muc)}, loại câu {'/'.join(loai_cau)} (chia đều các mức và loại).
Làm theo CLAUDE.md và .claude/agents/ra-de.md (mục "Luyện riêng một dạng") nhưng GHI VÀO du_lieu/app/luyen/{ma}.json
với dạng {{"ma":"{ma}","cau":[Cau,...]}} (Cau theo hethong/SCHEMA.md: CauTN/CauDS/CauTLN/CauTL, mỗi câu có đủ id, loai, dang="{ma}", muc, de, loi_giai).
File hiện có {da_co} câu: ĐỌC rồi NỐI THÊM, không xóa/sửa câu cũ. id mỗi câu duy nhất, dạng "{ma}-L<số>" nối tiếp số lớn nhất đang có.
Lấy kiến thức/lỗi hay sai từ hethong/toan/kienthuc/ (trích đúng phần cần), đổi số liệu khác câu cũ. Kiểm MỌI đáp án bằng Python. Không cần chạy build.py.
Báo cáo cuối ≤2 dòng."""


def job_nap(mon, kieu, files, ghi_chu):
    ds = "\n".join(f"- {f}" for f in files)
    loai = "vở học (bài giảng)" if kieu == "vo" else "đề kiểm tra"
    return f"""Việc: nạp tài liệu mới từ app, môn {mon}, loại: {loai}.
Ảnh đã đặt trong inbox/ (xem bằng Read):
{ds}
Ghi chú của học sinh: {ghi_chu or '(không có)'}
Làm theo mục "Quy trình: người dùng gửi đề" trong CLAUDE.md, dùng cách làm của .claude/agents/chep-anh.md và giai-kiem.md:
chép nguyên văn (giữ chữ viết tắt), tự giải lại + kiểm đáp số bằng Python, gắn mã dạng, nhập vào ma trận/kiến thức đúng SCHEMA,
chuyển ảnh gốc từ inbox/ sang nguon/{mon}/ (de_goc hoặc vo_anh), chạy `python3 -X utf8 hethong/build.py` tới hết CẢNH BÁO.
Báo cáo cuối ≤5 dòng: nhận gì, bao nhiêu câu, câu đáp án học sinh sai, cảnh báo còn lại."""


def ghi_neu_doi(path, text):
    """Ghi file prompt khi nội dung đổi (không tạo lại mỗi lượt)."""
    try:
        with open(path, encoding="utf-8") as f:
            if f.read() == text:
                return path
    except OSError:
        pass
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
    return path
