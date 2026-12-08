# PROTOCOL — app iOS ↔ server box mytv (v1)

Mục tiêu số một: **mượt**. Mọi thiết kế dưới đây phục vụ ba điều:
1. Mở app là thấy nội dung ngay (cache trên máy, không chờ mạng).
2. Chữ của bot chảy đều như app Claude, rớt mạng/vào nền không mất chữ.
3. Lượt chat thứ hai trở đi không phải chờ Claude Code khởi động.

Máy chủ: `http://mytv:8080` (Tailscale MagicDNS; app cho sửa host trong Cài đặt, mặc định `mytv:8080`).
Mọi đường dẫn API có tiền tố `/api/v1`. Server chỉ dùng thư viện chuẩn Python 3.11.

## 0. Nguyên tắc truyền tải

| Việc | Cách | Lý do |
|---|---|---|
| Dữ liệu học (taxonomy, kiến thức, đề, ma trận) | **1 gói** `GET /api/v1/bundle`, gzip, `ETag` | 1 request thay vì hàng chục; 304 khi không đổi; app lưu đĩa |
| Thay đổi nhỏ (tiến độ, đề mới) | REST JSON, gzip khi > 1 KB | đơn giản |
| Stream (chat, job sinh đề/nạp kiến thức) | **SSE** (`text/event-stream`) có `id:` tăng dần | URLSession `bytes(for:)` sẵn có, tự nối lại bằng `Last-Event-ID`, không cần WebSocket |
| Sự kiện toàn cục (đề mới xong, gói đổi) | 1 SSE dài `GET /api/v1/events` | app biết ngay để tải lại, không polling |

- HTTP/1.1 keep-alive (`protocol_version = "HTTP/1.1"`, luôn có `Content-Length` hoặc chunked). App dùng **một** `URLSession` (`httpMaximumConnectionsPerHost = 4`, `waitsForConnectivity = true`).
- Nén: server gzip mọi JSON > 1 KB khi `Accept-Encoding: gzip` (URLSession tự giải). Gói bundle được nén sẵn một lần, giữ trong RAM theo ETag.
- SSE: mỗi event `id: <seq>\nevent: <type>\ndata: <json một dòng>\n\n`. Heartbeat `: ping` mỗi 15 s (giữ NAT/Tailscale sống, app phát hiện chết sau 35 s không nhận gì). Server **không** bọc SSE trong gzip (để flush tức thì), tắt Nagle (`TCP_NODELAY`).
- Lỗi: `{"loi": "<thông điệp tiếng Việt>", "ma": "<code>"}` + mã HTTP đúng nghĩa.
- Khóa (tùy chọn): nếu server đặt biến `ONTAP_KEY`, mọi request phải có header `X-Ontap-Key`. Mặc định tắt (Tailscale đã là lớp bảo vệ).
- Thời gian: epoch **mili-giây** (`ts`).

## 1. Sức khỏe & cấu hình

`GET /api/v1/health` →
```json
{"ok": true, "ver": "1.0.0", "bundle_etag": "\"b-3f2a\"", "claude": {"ok": true, "busy": false, "queue": 0, "warm": 1},
 "mem_mb": {"free": 410, "total": 787}, "ky_thi": "2027-01-05"}
```
App gọi khi mở app (song song với tải bundle), hiển thị chấm trạng thái ở thanh tiêu đề.

`GET /api/v1/models` → các lựa chọn model mà app cho chọn (server là nguồn duy nhất):
```json
{"chat":  [{"id":"sonnet-medium","ten":"Sonnet · vừa","model":"sonnet","effort":"medium","mac_dinh":true},
           {"id":"haiku-high","ten":"Haiku · nhanh","model":"haiku","effort":"high"}],
 "ra_de": [{"id":"haiku-high","ten":"Haiku · high","mac_dinh":true},{"id":"sonnet-medium","ten":"Sonnet · medium"}],
 "nap":   [{"id":"sonnet-medium","ten":"Sonnet · medium","mac_dinh":true},{"id":"haiku-xhigh","ten":"Haiku · xhigh"}]}
```

## 2. Gói dữ liệu (offline-first)

`GET /api/v1/bundle?mon=toan` (header `If-None-Match`) → `304` hoặc `200` gzip:
```json
{"etag":"\"b-3f2a\"","mon":"toan","tao_luc":1765200000000,
 "meta":{...},                       // hethong/toan/meta.json
 "muc_luc":{...},                    // sgk/muc_luc.json
 "pham_vi":{...},                    // pham_vi.json
 "cau_truc":{...},                   // cau_truc_de.json["toan"]
 "taxonomy":{...},                   // taxonomy.json
 "tan_suat":{"C5.3":{"de_that":7,"tong":12,"theo_loai":{"TN":5,"DS":1,"TLN":1,"TL":0}}},  // tính từ ma_tran/all.jsonl + nguon.json
 "kienthuc":{"C5":{...}},            // mọi kienthuc/Cx.json
 "tom_tat":{"C5":{...}},             // tóm tắt 80/20: tom_tat/Cx.json (kiểu TomTat trong SCHEMA.md): mot_cau, cot_loi, cong_thuc_vang, dang[{ma,hang,hang_chuong,chot,meo,bay}]
 "cau_that":[{"id":"doc1-001","ma":"C8.1","phan":"TN","muc_do":"NB","tom_tat":"...","src":"doc1","trang":1}],  // bỏ dap_an "(HS khoanh)"
 "de":[{"id":"toan-d01","ten":"...","so_cau":12,"thoi_gian":45,"tao_luc":0,"nguon":"tay"}],   // danh sách, không kèm câu
 "luyen":{"C5.3":{"so_cau":10}}}     // ngân hàng câu luyện đã sinh (đếm)
```
- ETag = hash nội dung các file nguồn (mtime+size gom lại, tính lại khi có file đổi; server theo dõi bằng quét mtime mỗi 5 s hoặc khi job xong).
- App: lưu bundle vào `Application Support/bundle-<mon>.json`; lúc mở hiển thị ngay bản trên đĩa, tải ngầm, có bản mới thì cập nhật lặng lẽ (không nháy màn hình).

`GET /api/v1/de/<id>` → nguyên đề (kiểu `De` trong `hethong/SCHEMA.md`), có `ETag`, app cache theo id.
`GET /api/v1/luyen/<ma>` → `{"ma":"C5.3","cau":[Cau...]}` (câu luyện đã sinh cho dạng, cùng kiểu `Cau`).

## 3. Tiến độ

Giữ tương thích web cũ: `du_lieu/tiendo.json`, `GET/PUT /api/tiendo` vẫn chạy. App dùng:

`POST /api/v1/tiendo` body `{"attempts":[Attempt...]}` → gộp (không ghi đè), trả `{"ok":true,"n":123}`.
`GET /api/v1/tiendo?since=<ts>` → `{"attempts":[...],"now":<ts>}` (chỉ phần mới — đồng bộ tăng dần).
```ts
type Attempt = { ts:number; deId?:string; ma:string; cauId:string; loai:"TN"|"DS"|"TLN"|"TL";
                 dung:boolean|null /* TL: null hoặc tự chấm */; diem?:number; giay:number; che_do:"dang"|"tong"|"de" }
```
App ghi attempt vào hàng đợi cục bộ trước (UI phản hồi tức thì), đẩy theo lô 2 s một lần hoặc khi vào nền; lỗi thì giữ lại đẩy sau.

## 4. Chat (đầu não = Claude Code trên box)

### Hội thoại
`GET /api/v1/chats` → `[{"id":"c_ab12","tieu_de":"...","cap_nhat":ts,"model":"sonnet-medium","boi_canh":{"ma":"C5.3"}}]`
`GET /api/v1/chats/<id>` → `{"id":..., "tin":[{"id":"m1","vai":"user"|"bot","noi_dung":"markdown+LaTeX","ts":...,"anh":["u_x.jpg"]}]}`
`DELETE /api/v1/chats/<id>`; `PATCH /api/v1/chats/<id>` `{"tieu_de":...}`.

### Gửi một lượt
`POST /api/v1/chats/<id|new>/turn`
```json
{"text":"Giải thích dạng C5.3", "model":"sonnet-medium", "anh":["u_ab.jpg"],
 "boi_canh":{"ma":"C5.3","cau_id":"doc1-002","che_do":"dang"}}   // tùy chọn: đang xem dạng/câu nào
```
→ `202 {"chat_id":"c_ab12","turn_id":"t_9","stream":"/api/v1/stream/t_9"}`.
App mở ngay `GET /api/v1/stream/t_9` (SSE). Có thể làm hai bước trong 1 RTT: gửi kèm header `Accept: text/event-stream` thì `POST` trả thẳng SSE (app dùng cách này; cách 202 để dành cho nối lại).

### Sự kiện stream
| event | data | ý nghĩa |
|---|---|---|
| `start` | `{"turn_id","chat_id","model"}` | đã nhận, đang chờ/đang chạy |
| `queue` | `{"vi_tri":1}` | đang xếp hàng (box chỉ chạy 1 Claude một lúc) |
| `think` | `{"t":"..."}` | tóm tắt suy nghĩ/tool đang dùng ("Đang đọc kiến thức C5…") — hiện dạng chip mờ |
| `delta` | `{"t":"chữ mới"}` | chữ trả lời, gộp theo cửa sổ **30 ms** phía server |
| `card` | `{"kind":"cau"|"de"|"dang","id":"..."}` | bot gợi ý mở câu/đề/dạng — app vẽ thẻ bấm được |
| `done` | `{"tin_id","usage":{"in":..,"out":..},"giay":4.2}` | xong |
| `error` | `{"loi","ma"}` | lỗi |

- **Nối lại**: server giữ toàn bộ event của mỗi turn trong RAM 10 phút (ring buffer). App nối lại với `Last-Event-ID: <seq>` → server phát lại các event sau seq rồi tiếp tục trực tiếp. Vào nền/mất mạng/đổi Wi-Fi→4G không mất chữ.
- Hủy: `POST /api/v1/stream/<turn_id>/cancel`.
- **Làm ấm**: `POST /api/v1/chats/<id|new>/warm` `{"model":"sonnet-medium"}` → `{"trang_thai":"dang_am"|"da_am"|"ban"|"khong_co_claude"}`. App gọi khi mở màn chat / chạm vào ô soạn (không chờ kết quả). Server mở sẵn tiến trình Claude (chỉ khi rảnh), nên chữ đầu của lượt đầu đến sau ~1–2 s thay vì ~6 s. Đo trên box: lượt ấm 1,1 s tới chữ đầu.
- Hiển thị mượt phía app: chữ nhận được vào bộ đệm; một `CADisplayLink`/`TimelineView` nhả chữ theo khung hình với tốc độ thích ứng (đệm càng dài nhả càng nhanh), nên đợt chữ đến dồn cục vẫn hiện đều. LaTeX chỉ render lại khi khối `$...$` đã đóng.

### Phía server: Claude Code "ấm"
- Mỗi hội thoại đang mở có **một tiến trình** `claude -p --input-format stream-json --output-format stream-json --verbose --include-partial-messages --model <m> --effort <e> --append-system-prompt <file> --allowedTools "Read,Grep,Glob,Bash(python3:*)"` chạy ở `cwd=~/Ontap` (nạp `CLAUDE.md`). Lượt sau ghi thêm 1 dòng JSON vào stdin → không tốn ~4 s khởi động.
- Giữ ấm tối đa **1** tiến trình (RAM box 787 MB); rảnh 5 phút thì đóng. Hội thoại khác hoặc model khác: đóng cái cũ, mở mới với `--resume <session_id>` (lưu `session_id` theo chat).
- Hàng đợi: tối đa 1 tiến trình Claude chạy cùng lúc (chat và job chung hàng đợi, chat ưu tiên hơn job).
- Ngữ cảnh "mục lục kiến thức thi" (xem §6) nằm trong `--append-system-prompt`, tức là bot luôn biết chương/dạng/phạm vi thi mà không phải đọc file.

### Ảnh
`POST /api/v1/upload` (body là ảnh JPEG nguyên, header `Content-Type: image/jpeg`, ≤ 8 MB) → `{"id":"u_ab.jpg"}`. App nén còn cạnh dài 1600 px, chất lượng 0,8 trước khi gửi. Server lưu `du_lieu/app/upload/`.

## 5. Job dài: sinh đề, sinh câu luyện, nạp kiến thức

`POST /api/v1/jobs` →
```json
{"loai":"ra_de",  "model":"haiku-high", "khung":{...Khung...}}                 // ôn tổng hoặc đề tùy chỉnh
{"loai":"luyen",  "model":"haiku-high", "ma":"C5.3", "so_cau":8, "muc":["TH","VD"], "loai_cau":["TN","TLN"]}
{"loai":"nap",    "model":"sonnet-medium", "anh":["u_1.jpg","u_2.jpg"], "ghi_chu":"vở bài 17", "kieu":"vo"|"de"}
```
→ `202 {"job_id":"j_7","stream":"/api/v1/stream/j_7"}`. Stream dùng cùng định dạng SSE: `start`, `queue`, `think`, `progress` `{"buoc":"Đang kiểm đáp số bằng Python","phan_tram":60}`, `done` `{"ket_qua":{"de_id":"toan-d07"}|{"ma":"C5.3","them":8}|{"tom_tat":"..."}}`, `error`.
`GET /api/v1/jobs` → các job gần đây (app hiện ở mục "Đang làm"). Khi job xong server phát `bundle` trên `/api/v1/events`.

Prompt job tuân quy trình trong `~/Ontap/CLAUDE.md` và agent `.claude/agents/ra-de.md` / `chep-anh.md` / `giai-kiem.md`; đáp án luôn kiểm bằng Python; ghi file đúng `hethong/SCHEMA.md`; chạy `build.py`. Server kiểm lại file đầu ra (parse JSON, đủ trường) trước khi báo `done`.

## 6. Ma trận đề & mục lục kiến thức thi

`GET /api/v1/matran?mon=toan` → ma trận tổng hợp (tính sẵn từ bundle, để app không phải tự tính):
```json
{"hang":[{"cd":"C5","ten":"...","pham_vi":"trong_tam","trong_so":1.0,
          "dang":[{"ma":"C5.3","ten":"...","bai":16,"de_that":7,"theo_loai":{"TN":5,"DS":1,"TLN":1,"TL":0},"co_kien_thuc":true,"so_luyen":10}]}],
 "cot":["TN","DS","TLN","TL"]}
```
`POST /api/v1/khung` body `{"che_do":"tong"|"dang","ma":["C5.3","C9.2"]?,"so_cau":{"TN":12,...}?,"seed":123?}` → `Khung` (dùng logic của `hethong/tools/khung_de.py`, import trực tiếp, không gọi Claude — tức thì). App cho đổi dạng từng ô rồi gửi khung đó vào job `ra_de`.

`GET /api/v1/mucluc_thi` → văn bản markdown ngắn (≤ 6 KB) do server sinh từ `muc_luc.json` + `taxonomy.json` + `pham_vi.json` + `tan_suat`: chương → bài SGK → dạng (mã, tên, phạm vi, số lần ra trong đề thật). Đây chính là phần được nạp vào system prompt của mọi lượt chat/job. Sinh lại khi các file nguồn đổi.

## 7. Sự kiện toàn cục

`GET /api/v1/events` (SSE, giữ suốt khi app ở foreground):
`bundle` `{"etag"}` · `job` `{"job_id","trang_thai"}` · `claude` `{"busy","queue"}`.
App vào nền thì đóng; trở lại thì mở lại và so ETag.

## 8. Phiên bản
Server trả header `X-Ontap-Api: 1`. Đổi không tương thích thì tăng lên `/api/v2`; app báo "Cần cập nhật server" nếu `health.ver` major khác.
