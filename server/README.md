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

## Test
```bash
cd server && python -m unittest -v
```
Dùng Claude giả (`tests/fake_claude.py`). Dữ liệu: Ontap thật nếu có (`ONTAP_TEST_ROOT`, `~/Ontap`, `~/Documents/Ontap`; chỉ đọc),
không thì `tests/fixture/Ontap` (nhỏ, dùng cho CI). Test có ghi chạy trên bản sao tối thiểu trong thư mục tạm.
