/* Dựng HTML đề in (văn phong đề BGD, CV 7991) cho PDF A4, theo bố cục hethong/export_docx.py.
 *
 * deIn.render({ de: <De camelCase>, kieu: "de" | "dapAn" })
 *   -> post {type:"rendered"} khi KaTeX và phông đã nạp xong (Swift mới phân trang), hoặc {type:"error", message}.
 * Trang không tự đặt chủ đề tối: luôn chữ đen nền trắng. */
(function (global) {
  "use strict";
  var MON = { toan: "TOÁN", ly: "VẬT LÍ", hoa: "HÓA HỌC", anh: "TIẾNG ANH" };
  var LOAI = {
    TN: ["PHẦN I. Câu trắc nghiệm nhiều phương án lựa chọn", "Thí sinh trả lời {r}. Mỗi câu hỏi thí sinh chỉ chọn một phương án."],
    DS: ["PHẦN II. Câu trắc nghiệm đúng sai", "Thí sinh trả lời {r}. Trong mỗi ý a), b), c), d) ở mỗi câu, thí sinh chọn đúng hoặc sai."],
    TLN: ["PHẦN III. Câu trắc nghiệm trả lời ngắn", "Thí sinh trả lời {r}."],
    TL: ["PHẦN IV. Tự luận", "Thí sinh trình bày lời giải chi tiết {r}."]
  };
  var ORDER = ["TN", "DS", "TLN", "TL"];

  function post(m) {
    try { global.webkit.messageHandlers.on.postMessage(m); } catch (e) { /* ngoài app */ }
  }
  function esc(s) { return MD.esc(s); }
  function fd(n) { return String(n).replace(".", ","); }

  // Chỉ công thức $…$ / $$…$$ và xuống dòng (đề, phương án, ý Đ/S): giống add_text của export_docx.py.
  function mathText(s) {
    s = String(s == null ? "" : s);
    return s.split(/(\$\$[\s\S]+?\$\$|\$[^$\n]+?\$)/).map(function (p, i) {
      if (i % 2 === 0) return esc(p).replace(/\n/g, "<br>");
      var disp = p.slice(0, 2) === "$$";
      var src = disp ? p.slice(2, -2) : p.slice(1, -1);
      if (!disp && (/^\s|\s$/.test(src))) return esc(p);   // "5$ và 10$" là chữ, không phải công thức
      return MD.tex(src, disp);
    }).join("");
  }
  // Có thêm **đậm**, *nghiêng* (lời giải, giải thích ý).
  function mdText(s) { return MD.inline(String(s == null ? "" : s)).replace(/\n/g, "<br>"); }

  // Như math.js: mỗi dòng một đoạn, trừ dòng nằm trong khối $$…$$, \[…\] hoặc ```.
  function breakLines(t) {
    var ls = t.split("\n"), res = [], inMath = "", inFence = "";
    var LIST = /^\s*([-*+]|\d+[.)])\s/;
    ls.forEach(function (l, i) {
      var s = l.trim(), keep = !!(inMath || inFence);
      if (i > 0) res.push(keep ? "\n" : (LIST.test(l) && LIST.test(ls[i - 1]) ? "\n" : "\n\n"));
      res.push(l);
      if (inFence) { if (s.indexOf(inFence) === 0) inFence = ""; return; }
      var f = /^(```+|~~~+)/.exec(s);
      if (f && !inMath) { inFence = f[1]; return; }
      if (inMath) { if (s.indexOf(inMath) >= 0) inMath = ""; return; }
      if (s.slice(0, 2) === "$$" && s.indexOf("$$", 2) < 0) inMath = "$$";
      else if (s.slice(0, 2) === "\\[" && s.indexOf("\\]", 2) < 0) inMath = "\\]";
    });
    return res.join("");
  }
  function mdBlock(s) { return MD.block(breakLines(String(s == null ? "" : s)), { partial: false }); }

  function plain(s) { return String(s).replace(/\$|\\[a-zA-Z]+|[{}^_\\]/g, ""); }

  function group(cau) {
    var out = {};
    (cau || []).forEach(function (c) { (out[c.loai] = out[c.loai] || []).push(c); });
    return ORDER.filter(function (k) { return out[k]; }).map(function (k) { return { loai: k, qs: out[k] }; });
  }

  function diemPhan(de, loai) {
    var d = de.diem && de.diem[loai];
    if (d == null || loai === "TL") return "";
    return loai === "DS" ? "tối đa 1 điểm/câu" : fd(d) + " điểm/câu";
  }

  function header(de, answer) {
    var td = de.cauTruc ? "ĐỀ KIỂM TRA CUỐI KỲ I" : "ĐỀ ÔN TẬP CUỐI KỲ I";
    var h = '<div class="hdr"><div class="t1">' + (answer ? "ĐÁP ÁN VÀ LỜI GIẢI" : td) + "</div>" +
      '<div class="t2">Môn: ' + (MON[de.mon] || esc(String(de.mon || ""))) + " &nbsp;·&nbsp; " + esc(de.ten) + "</div>" +
      '<div class="t3">Thời gian làm bài: ' + de.thoiGian + " phút" + (answer ? "" : " (không kể thời gian phát đề)") + "</div></div>";
    if (!answer) {
      h += '<div class="who"><span class="lb">Họ và tên:</span><span class="fill"></span>' +
        '<span class="lb">SBD:</span><span class="fill s"></span>' +
        '<span class="lb">Lớp:</span><span class="fill s"></span>' +
        '<span class="lb">Điểm:</span><span class="fill s"></span></div>';
    }
    return h;
  }

  function options(pa) {
    var mx = 0;
    pa.forEach(function (x) { mx = Math.max(mx, plain(x).length); });
    var cols = mx <= 14 ? 4 : (mx <= 34 ? 2 : 1);
    return '<div class="opts c' + cols + '">' + pa.map(function (x, i) {
      return "<div><b>" + "ABCD".charAt(i) + ".</b> " + mathText(x) + "</div>";
    }).join("") + "</div>";
  }

  function cauDe(q) {
    var cap = "Câu " + q.id + ". ";
    if (q.loai === "TL" && q.diem) cap = "Câu " + q.id + ". (" + fd(q.diem) + " điểm) ";
    var h = '<div class="q"><div class="qt"><b>' + esc(cap) + "</b>" + mathText(q.de) + "</div>";
    if (q.loai === "TN") h += options(q.pa || []);
    else if (q.loai === "DS") (q.y || []).forEach(function (y) { h += '<div class="y">' + mathText(y.t) + "</div>"; });
    else if (q.loai === "TLN") h += '<div class="ans">Đáp số:<span class="fill"></span></div>';
    else for (var i = 0; i < 9; i++) h += '<div class="ln"></div>';
    return h + "</div>";
  }

  function dePart(de) {
    var h = header(de, false);
    group(de.cau).forEach(function (g) {
      var L = LOAI[g.loai], qs = g.qs;
      var r = qs.length > 1 ? "từ câu " + qs[0].id + " đến câu " + qs[qs.length - 1].id : "câu " + qs[0].id;
      var dp = diemPhan(de, g.loai);
      h += '<div class="phan-t">' + esc(L[0]) + ".</div>" +
        '<div class="phan-h">' + esc(L[1].replace("{r}", r)) + (dp ? " (" + dp + ")" : "") + "</div>";
      qs.forEach(function (q) { h += cauDe(q); });
    });
    return h + '<div class="het">— HẾT —</div>';
  }

  function dapAnText(q) {
    if (q.loai === "TN") return q.dapAn || "";
    if (q.loai === "DS") return (q.y || []).map(function (y, i) { return "abcd".charAt(i) + "-" + (y.d ? "Đ" : "S"); }).join(" ");
    if (q.loai === "TLN") return String(q.dapAn == null ? "" : q.dapAn);
    return "(xem lời giải)";
  }

  function dapPart(de) {
    var qs = de.cau || [];
    var h = header(de, true) + '<div class="h2">Bảng đáp án</div><table class="bang"><thead><tr><th>Câu</th><th>Loại</th><th>Đáp án</th><th>Dạng · mức</th></tr></thead><tbody>';
    qs.forEach(function (q) {
      h += "<tr><td>" + esc(q.id) + "</td><td>" + esc(q.loai) + "</td><td>" + mathText(dapAnText(q)) + "</td><td>" +
        esc(q.dang) + " · " + esc(q.muc) + "</td></tr>";
    });
    h += '</tbody></table><div class="h2" style="margin-top:12pt">Lời giải chi tiết</div>';
    qs.forEach(function (q) {
      h += '<div class="s"><div class="sh"><b>Câu ' + esc(q.id) + '</b> <span class="meta">[' + esc(q.dang) + " · " + esc(q.muc) + "]</span></div>" +
        '<div class="sq">' + mathText(q.de) + "</div>";
      if (q.loai === "TN") {
        h += '<div class="sp">' + (q.pa || []).map(function (x, i) { return "<b>" + "ABCD".charAt(i) + ".</b> " + mathText(x); }).join("&emsp;") + "</div>";
      }
      if (q.loai === "DS") {
        (q.y || []).forEach(function (y) {
          h += '<div class="sy">' + mathText(y.t) + " → " + '<span class="' + (y.d ? "dung" : "sai") + '">' + (y.d ? "ĐÚNG" : "SAI") + "</span>. " +
            mdText(y.gt || "") + (y.dang ? ' <span class="meta">[' + esc(y.dang) + "]</span>" : "") + "</div>";
        });
      }
      h += '<div class="sa">Đáp án: ' + mathText(dapAnText(q)) + "</div>";
      if (q.loiGiai) h += '<div class="sl">' + mdBlock(q.loiGiai) + "</div>";
      h += "</div>";
    });
    return h;
  }

  function settle(kieu) {
    var fonts = document.fonts, loads = [];
    // KaTeX chỉ nạp phông khi có chữ dùng tới: ép nạp hết (phông nằm trong gói, nhanh) rồi mới báo xong.
    if (fonts && fonts.forEach) fonts.forEach(function (f) { loads.push(f.load().catch(function () { /* bỏ qua phông lỗi */ })); });
    Promise.all(loads)
      .then(function () { return fonts && fonts.ready; })
      .then(function () {
        requestAnimationFrame(function () {
          requestAnimationFrame(function () {
            post({ type: "rendered", kieu: kieu, loiCongThuc: document.querySelectorAll(".katex-error").length });
          });
        });
      })
      .catch(function (e) { post({ type: "error", message: String((e && e.message) || e) }); });
  }

  global.deIn = {
    render: function (p) {
      try {
        var de = p.de;
        document.getElementById("doc").innerHTML = p.kieu === "dapAn" ? dapPart(de) : dePart(de);
        void document.body.offsetHeight;   // ép bố cục để phông được yêu cầu
        settle(p.kieu);
      } catch (e) {
        post({ type: "error", message: String((e && e.message) || e) });
      }
    }
  };
  setTimeout(function () { post({ type: "ready" }); }, 0);
})(window);
