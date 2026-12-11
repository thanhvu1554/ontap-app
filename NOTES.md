# NOTES: tiến độ và quyết định

## Cài app lên iPhone
1. GitHub → repo `ontap-app` → Actions → workflow **iOS** → run xanh mới nhất trên `main` → tải artifact **On-unsigned** (file `.ipa`).
2. Ký và cài bằng công cụ bạn vẫn dùng cho BelugaLive (Sideloadly / AltStore / TrollStore).
3. iPhone bật Tailscale. Mở app → Cài đặt → Máy chủ: `mytv:8080` (mặc định sẵn).

## Server trên box
- Chạy trong tmux session `web`: `cd ~/ontap-app/server && python3 -m ontap --root ~/Ontap --port 8080` (đã đưa vào `~/start-ontap.sh`, bản cũ: `~/start-ontap.sh.bak.20261209`).
- Web cũ vẫn chạy: `http://mytv:8080/web/index.html`, `/api/tiendo` giữ nguyên.
- Cập nhật server: `scp -r server/ontap mytv:~/ontap-app/server/` rồi `tmux kill-session -t web; ~/start-ontap.sh`.
- RAM: server ~26 MB; mỗi tiến trình Claude ~170 MB, chỉ giữ ấm 1 cái, rảnh 5 phút thì đóng.

## Đo trên box (9/12/2026)
| Việc | Kết quả |
|---|---|
| Gói dữ liệu Toán (gzip) | 99 KB, 0,34 s |
| Chat, lượt đầu (chưa ấm) | 6,4 s tới chữ đầu |
| Chat, lượt sau (ấm) | **1,1 s** tới chữ đầu |
| Ngữ cảnh mỗi lượt | 81k → ~16k token nhờ `--strict-mcp-config --disable-slash-commands --tools …` |
| Job sinh 3 câu luyện (Haiku high) | 68 s, đáp án kiểm bằng Python |
| Tóm tắt 80/20 một chương (Sonnet medium) | 16–25 s |

## Tóm tắt 80/20
- `~/Ontap/hethong/tools/tom_tat_8020.py rank|run [Cx…]` → `hethong/toan/tom_tat/Cx.json` (kiểu `TomTat` trong SCHEMA.md).
- Hạng do Python tính: điểm dạng = số câu đề thật (phiếu ×0,25) × trọng số phạm vi; dạng trọng tâm chưa ra đề có điểm nền 2. 20% dạng đầu = **vàng** (hiện 15/75 dạng ≈ 45% điểm ước tính: dữ liệu đề thật còn mỏng, mới có đề giữa kỳ); `hang_chuong` = 1/3 dạng đầu mỗi chương.
- Khi có đề thật mới: chạy lại `run` để cập nhật hạng.

## Giai đoạn
- [x] 1. Server API v1 + nền app (chat, drawer, 6 màn chào, cài đặt) + CI ra IPA.
- [x] Server chạy thật trên box cổng 8080; làm ấm Claude.
- [x] Tóm tắt 80/20 đủ 12 chương, đã rà soát (sửa 10 chỗ ở C2, C3, C5, C6, C8, C12).
- [x] 2A. Luyện theo dạng + tab 80/20 (CI xanh ở nhánh: run 48138594911).
- [x] 2B. Ma trận đề, tạo đề, làm đề, nạp kiến thức (CI xanh ở nhánh: run 48135532210).
- [x] Gộp vào main (d939d95) + app gọi `/warm` (8f57d1d). **CHƯA biên dịch**: CI bị chặn.
- [ ] **CI bị chặn từ 9/12 ~3h**: GitHub báo "recent account payments have failed or your spending limit needs to be increased"
      (repo private, máy macOS tính phút x10). Cần: tăng spending limit/sửa thanh toán, HOẶC chuyển repo sang public (phút miễn phí).
      Sau đó: `gh workflow run iOS --ref main`, sửa lỗi gộp nếu có.
- [ ] Chưa kiểm bằng CI: sửa crash màn luyenjob (`LuyenStore.jobs` đọc-ghi cùng lúc, commit c7a9219) — lỗi thật khi bấm "Sinh thêm câu".
- [x] Polish (nhánh `ux-review`, chưa biên dịch/chụp ảnh): màn Job căn giữa; tên dạng dài xuống dòng ở Ma trận/Tạo đề; nút "Hỏi bot" ở KetQuaView có chữ.
- [ ] Còn lại từ Polish: màn chào 3 (hạ chữ "Ôn" 0,07·cạnh theo ước lượng font metric, cần xem ảnh thật để chỉnh); nút "Hỏi bot" ở thanh trên `DangScreen.swift` vẫn chỉ hiện icon (Label trong toolbar: thêm `.labelStyle(.titleAndIcon)`).
- Rà soát UX (nhánh `ux-review`): chữ theo Dynamic Type (`TypeScale` dùng text style), `Haptics.enabled` theo Cài đặt, `waitsForConnectivity = false`, vùng chạm 44pt, banner ngoại tuyến ở chat, VoiceOver cho ngăn kéo.
- [ ] Thử app thật trên iPhone với server thật.

## Thiết kế lại + đa môn (nhánh `ux-review`, 9/12/2026, chưa biên dịch)
- Màu nhấn theo môn: `SacMon` (Toán đất nung, Lí xanh trời, Hóa lục ngọc, Anh đỏ mận, Ngoại ngữ tím) trong `Design/MonTheme.swift`; `Palette.accent` đọc `ThemeState.shared` nên cả app đổi màu khi đổi môn. Sao 80/20 dùng `Palette.vang` cố định. Thẻ dùng `.surface()`.
- Gốc app là `HomeView` (Bàn học): thanh chọn môn (vuốt thẻ môn cũng đổi), thẻ môn đếm ngược + vòng thạo, "Hôm nay nên ôn" (`DangYeu.chon`), 4 lối vào, Ngoại ngữ, nút "Hỏi bot" Liquid Glass. Chat là `Route.chat`.
- Môn trống (`co_du_lieu: false`/404): `MonChoDuLieuView`; các màn học của môn trống cũng thay bằng màn này (`Route.canDuLieuMon`).
- Dữ liệu theo môn: `AppModel.goiMon`, `tienDoMon` (file `tien-do.json` cho Toán, `tien-do-<mon>.json`), `LuyenStore` khóa `mon/ma`, `DeKit.doiMon()`; Attempt/JobRequest/BoiCanh/TurnRequest/warm gửi `mon`.
- Chụp ảnh: `-mockScreen home [-mockMon ly]`.

## 9/12/2026 chiều: nhánh `ux-review` (chưa gộp main)
- Opus: Kiến thức mới (KienThucView, MathView kho WebView, OnCore/KienThuc) + redesign "Bàn học" đa môn (MonTheme, UI/Home).
- Sonnet: sửa crash/treo, polish NOTES, Xuất PDF đề (DePDF.swift, web/de_in.*), server đa môn (`?mon=`), mhchem.
- Dữ liệu Lí (C1–C3), Hóa (C1–C5), Anh (Unit 1–5) dựng từ SGK KNTT/Global Success, phạm vi SUY ĐOÁN; đã đồng bộ lên box, server mới chạy (health báo 4 môn).
- IPA: On-20261209-65ac764.ipa (CI run 48247001438). Chờ thử trên iPhone rồi gộp main.

## 11/12/2026: sửa lỗi + giao diện (nhánh `ux-review`)
- Server: `tiendo._khoa` nhận `de_id/cau_id`; đề đang ra dở bị ẩn (`Hoc.an`), đề hỏng cất vào `de/.hong/`; `khung` lặp dạng khi thiếu, môn không có Đ/S/TLN (Anh) dồn điểm sang TN; tối đa 4 job; SIGHUP/SIGTERM đóng Claude con.
- Chat chỉ đọc trong `~/Ontap`, tính toán qua `server/ontap/tinh.py` (không còn `python3` tùy ý). Job ra đề/luyện/nạp VẪN có Python và quyền ghi.
- App: ôn lại câu sai 1-3-7 ngày (`OnCore/OnLai.swift`, `OnLaiView`), luống đề tuần (khối `tuan` trong `bo_cuc.json`), icon màu, màn không tự tắt khi làm đề.
- Chưa sửa: đồng hồ thi dừng khi xuống nền (chờ người dùng chọn), job dài chặn chat, gói dữ liệu hỏng thì app giữ bản cũ mà không báo.
