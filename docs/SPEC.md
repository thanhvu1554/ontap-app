# SPEC — app "Ôn" (iOS) + server box

Người dùng: học sinh lớp 10, thi cuối kỳ I ngày **5/1/2027**, Toán trước (Lí/Hóa/Anh sau, cùng khung `mon`).
Dữ liệu gốc: `~/Ontap/hethong/` trên box (kiểu dữ liệu: `hethong/SCHEMA.md`). Giao thức: `docs/PROTOCOL.md`.
Người dùng cực kỳ để ý chi tiết nhỏ: mọi khoảng cách, chữ, chuyển động phải có chủ đích.

## Kiến trúc
- `server/` Python 3.11 **chỉ thư viện chuẩn**, gói `ontap/`, chạy `python3 -m ontap --root ~/Ontap --port 8080`.
  Thay `server.py` cũ: vẫn phục vụ `/web/...` (thư mục `hethong/`) và `/api/tiendo` để web cũ không gãy. RAM mục tiêu < 40 MB (không tính Claude).
- `ios/` SwiftUI, iOS 26, Swift 6, XcodeGen (`project.yml`), gói logic thuần `OnCore` (SwiftPM, có test chạy trên CI bằng `swift test`).
  Không thư viện ngoài trừ KaTeX (bundle tĩnh, chép từ `Liveapp/shared/board/vendor`).
- CI GitHub Actions `.github/workflows/ios.yml` (chép khung từ Liveapp): test OnCore → IPA unsigned (artifact `On-unsigned`) → ảnh chụp simulator ở chế độ mock (sáng/tối) → video demo ngắn. `server.yml`: chạy `python -m unittest` cho server.

## Phong cách (tham khảo cảm giác app Claude, KHÔNG dùng logo/tên/hình của Claude)
- Nền giấy ấm: sáng `#F5F3EC`, mặt thẻ `#FFFFFF`, viền `#E6E1D6`; tối `#1F1E1B`, thẻ `#2A2925`, viền `#3A3832`.
- Mực: `#1F1E1B` / `#ECE9E1`; phụ 65 %, mờ 45 %.
- Một màu nhấn: đất nung `#C8643B` (tối `#D97A52`). Màu phụ chỉ cho trạng thái: đúng `#4E8A5B`, sai `#C2453D`, mức độ NB/TH/VD/VDC bốn sắc độ của màu nhấn.
- Chữ: lời của bot và tiêu đề lớn dùng **serif** hệ thống (New York, `.serif`); giao diện dùng SF. Số dùng `monospacedDigit`.
- Bố cục kiểu app Claude: màn chính là **chat** với lời chào serif lớn ở giữa khi trống, composer bo tròn ở đáy (nút +, chọn model, nút gửi tròn màu nhấn); **ngăn kéo trái** (vuốt từ mép/nút ≡) chứa: Luyện theo dạng, Ma trận đề, Đề của tôi, Nạp kiến thức, danh sách hội thoại gần đây, Cài đặt. Màn con đẩy (push) từ ngăn kéo.
- Biểu tượng riêng: một chữ "Ơ"/dấu mũ cách điệu hoặc nét parabol + chấm (tự vẽ bằng `Path`), không dùng hình tia/sao kiểu Claude.
- Haptics nhẹ khi: chọn đáp án, đúng/sai, gửi tin, job xong.

## Chuyển động (đa dạng, không rập khuôn)
Mọi animation dùng spring trong `Motion` tokens; tôn trọng Reduce Motion (thay bằng fade).
**Màn chào khi mở app** — chọn ngẫu nhiên có trọng số theo ngữ cảnh, không lặp lại lần trước:
1. *Nét mực*: parabol được vẽ dần bằng `trim`, đỉnh nảy thành chấm, lời chào serif hiện theo từng chữ.
2. *Đếm ngày*: số ngày còn lại tới 5/1/2027 lật kiểu bảng sân bay, dòng phụ "Hôm nay ôn C5 nhé".
3. *Vectơ*: các mũi tên bay vào ghép thành chữ "Ôn", rồi tan thành hạt.
4. *Ảnh Unsplash theo giờ*: sáng/chiều/tối/khuya, Ken Burns chậm + lớp mờ giấy, lời chào theo giờ.
5. *Chuỗi ngày học*: ngọn lửa/streak tăng số, các ô ngày trong tuần sáng lần lượt.
6. *Trục số*: điểm chạy trên trục, khoảng nghiệm tô dần.
Màn chào ≤ 1,6 s, chạm để bỏ qua; dữ liệu tải song song trong lúc đó.
Chuyển màn khác nhau theo ngữ cảnh: thẻ dạng → màn luyện bằng `matchedGeometryEffect`/zoom transition; đúng → vòng tròn lan + chấm xanh; sai → rung ngang nhẹ; hoàn thành bộ câu → confetti nhỏ bằng `Canvas`; ô ma trận đổi số → số lăn (`contentTransition(.numericText())`); job chạy → thanh tiến độ dạng "mực loang".

## Các màn
1. **Chat** (trang chủ). Lời chào theo giờ + 3 gợi ý (thẻ ngang) dựa trên tiến độ: "Ôn dạng yếu nhất: C5.3", "Làm đề tổng 90 phút", "Giải thích lại lỗi hôm qua". Tin bot render markdown + KaTeX trong một WKWebView transcript (`chat.html`, như Liveapp), chữ chảy đều (PROTOCOL §4). Thẻ `card` bấm mở câu/dạng/đề. Ảnh đính kèm (chụp đề hỏi bot). Chọn model trong composer. Đang ở màn luyện mà bấm "Hỏi bot" → mở chat kèm `boi_canh`.
2. **Luyện theo dạng**. Danh sách chương (header ảnh Unsplash mờ nhỏ + tên + vòng tiến độ + nhãn phạm vi "Trọng tâm"/"Cũ") → dạng (tên, số lần ra trong đề thật, độ thành thạo). Màn dạng gồm tab: *Kiến thức* (sơ đồ, cách làm, ví dụ, lỗi hay sai, tư duy — từ `kienthuc`), *Luyện* (bậc thang NB→VDC rồi câu trong ngân hàng luyện; câu TN chọn, Đ/S bật 4 ý, TLN nhập số bằng bàn phím số có dấu phẩy/âm; chấm tức thì + lời giải), *Đề thật* (câu thật cùng dạng, chỉ xem, có nút "Nhờ bot giải"). Nút "Sinh thêm câu" → job `luyen`.
3. **Ma trận đề**. Bảng chương × (TN, DS, TLN, TL) dạng heatmap theo tần suất đề thật, cột phạm vi; chạm hàng mở dạng. Nút **Tạo đề**: chọn chế độ *Ôn tổng* (khung CV 7991: 12 TN · 2 Đ/S · 4 TLN · 3 TL, 90 phút) hoặc *Theo dạng* (chọn nhiều dạng, số câu mỗi loại). Server lập khung tức thì; app hiện các ô, cho đổi dạng từng ô (kéo hoặc chọn), chọn model ra đề (Haiku high mặc định / Sonnet medium), bấm Sinh → theo dõi job.
4. **Đề của tôi**. Danh sách đề (đề mẫu + đề sinh), làm bài online có đồng hồ, bản đồ câu, nộp → chấm TN/DS/TLN tự động, TL tự chấm theo lời giải; kết quả theo dạng → gợi ý dạng cần ôn.
5. **Nạp kiến thức**. Chụp/chọn ảnh vở hoặc đề, chọn loại (vở/đề), ghi chú, model (Sonnet medium mặc định / Haiku xhigh) → job `nap`; xem tiến trình, kết quả tóm tắt. Mục "Mục lục kiến thức thi" xem văn bản server sinh (cái bot dùng).
6. **Cài đặt**. Host server, trạng thái box (RAM, Claude bận/rảnh), model mặc định từng việc, giao diện sáng/tối/hệ thống, tắt/bật màn chào, tín dụng ảnh Unsplash.

## Chế độ mock
App chạy với `-mock 1` dùng dữ liệu mẫu trong bundle (một phần bundle thật của Ontap) và transport giả (stream chữ giả) để CI chụp ảnh tất cả màn: `-mockScreen chat|dang|luyen|matran|taode|de|lambai|nap|caidat`, `-mockSplash 1..6`.
