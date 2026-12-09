# Server "Ôn" (box mytv)

Python 3.11, **chỉ thư viện chuẩn**. Giao thức: `../docs/PROTOCOL.md`. RAM mục tiêu < 40 MB (không tính Claude Code).

## Chạy
```bash
cd server
python3 -m ontap --root ~/Ontap --port 8080 [--host 0.0.0.0]
```
Mở `http://mytv:8080/` (web cũ `/web/...` + `/api/tiendo` vẫn chạy như `server.py`); API mới ở `/api/v1/...`.
Laptop: `python -m ontap --root C:\Users\Beluga\Documents\Ontap --port 8080`.

| Biến môi trường | Ý nghĩa |
|---|---|
| `ONTAP_CLAUDE` | lệnh claude (ghi đè tìm trong PATH rồi `~/.local/bin/claude`); có thể kèm đối số, dùng cho test |
| `ONTAP_KEY` | nếu đặt, mọi request `/api/v1/*` phải có header `X-Ontap-Key` |
| `ONTAP_IDLE` | giây rảnh trước khi đóng Claude ấm (mặc định 300) |
| `ONTAP_LOG` | đặt bất kỳ giá trị để log mọi request (mặc định chỉ log lỗi 5xx) |

## Cài lên box
Trên box (đã `git clone` repo, hoặc `scp -r server mytv:~/ontap-app/`):
```bash
bash ~/ontap-app/server/deploy/install-box.sh
```
Script chép vào `~/ontap-app/server`, sửa window `web` trong `~/start-ontap.sh` chạy `python3 -m ontap --root ~/Ontap --port 8080`
(có sao lưu), rồi khởi động lại window đó. Không động tới `/etc`, mạng, tailscale.

## Cấu trúc
- `ontap/http.py` định tuyến, gzip, SSE (id, heartbeat 15 s, `Last-Event-ID`), phục vụ `/web`.
- `ontap/streams.py` luồng sự kiện giữ 10 phút trong RAM. `ontap/hoc.py` bundle (ETag theo mtime, nén sẵn trong RAM), ma trận, mục lục thi.
- `ontap/claude_runner.py` Claude Code "ấm" (1 tiến trình, hàng đợi 1 việc, chat trước job, rảnh 5 phút thì đóng, `--resume`).
- `ontap/turns.py` lượt chat (gộp delta 30 ms, tách thẻ `[[card:...]]`), `ontap/jobs.py` ra_de / luyen / nap, `ontap/khung.py` lập khung đề.
- Dữ liệu server ghi: `<root>/du_lieu/tiendo.json`, `du_lieu/app/{chats,upload,luyen,prompt}`, `inbox/` (job nap), `hethong/toan/de/` (job ra_de).

## Đa môn (toan, ly, hoa, anh)
- Mọi endpoint nhận `?mon=` (hoặc `mon` trong body); mặc định `toan`. Môn lạ -> 404 `mon`. Môn chưa có dữ liệu (taxonomy rỗng/thiếu thư mục) vẫn hợp lệ: bundle/ma trận rỗng, `co_du_lieu:false`; khung/job báo 404/400 rõ ràng.
- `/health`: `mon` (môn có dữ liệu), `bundle_etags` {mon: etag}, `mon_ho_tro`; `bundle_etag` giữ nghĩa cũ (Toán).
- Bundle có thêm `co_du_lieu`, `cau_truc_ghi_chu` (khác null khi môn dùng cấu trúc chung CV 7991 vì `cau_truc_de.json` thiếu môn đó; khung đề cũng trả `ghi_chu`).
- Id đề `<mon>-dNN` (`/de/<id>` tự suy môn từ tiền tố); đề/khung nằm ở `hethong/<mon>/de/`.
- Câu luyện: Toán `du_lieu/app/luyen/<ma>.json` (như cũ), môn khác `du_lieu/app/luyen/<mon>/<ma>.json`; `GET /luyen/<ma>?mon=`.
- Chat: hội thoại có `mon` (cố định từ lúc tạo; chat cũ = toan); system prompt theo môn ở `du_lieu/app/prompt/chat[_<mon>].md` (Toán: cách cô giảng; Hóa: `$\ce{}$`; Anh: không LaTeX, quy tắc + IPA). `warm` nhận `mon`.
- Tiến độ: attempt nên có `mon` (không có thì đoán theo tiền tố `deId`, cuối cùng là toan) để tỉ lệ sai không lẫn giữa các môn (mã dạng `C1.1` trùng nhau).

## Test
```bash
cd server && python -m unittest -v
```
Dùng Claude giả (`tests/fake_claude.py`). Dữ liệu: Ontap thật nếu có (`ONTAP_TEST_ROOT`, `~/Ontap`, `~/Documents/Ontap`; chỉ đọc),
không thì `tests/fixture/Ontap` (nhỏ, dùng cho CI). Test có ghi chạy trên bản sao tối thiểu trong thư mục tạm.
