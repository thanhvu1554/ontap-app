/* Trang tự đo chiều cao cho MathView: markdown + LaTeX (md.js, KaTeX), vài hộp nhấn.
 *
 * math.setTheme("light"|"dark")
 * math.set(markdown, {font:"sans"|"serif", size:"body"|"small"|"large", steps:bool, breaks:bool, muted:bool,
 *                     cards:bool, scale:number})
 *   steps  : danh sách đánh số vẽ thành các bước tròn màu nhấn
 *   breaks : mỗi xuống dòng thành một đoạn (lời giải viết từng dòng); khối $$…$$ và ``` nhiều dòng giữ nguyên
 *   cards  : mỗi đoạn/công thức cấp cao nhất là một thẻ công thức
 *   scale  : hệ số Dynamic Type (1 = cỡ mặc định)
 *   dòng bắt đầu bằng "@tip ", "@trap ", "@note ", "@key " (liên tiếp) thành hộp nhấn có nhãn
 * -> {type:"ready"} · {type:"height", h, wide}
 *   wide: còn công thức rộng hơn màn sau khi đã thu nhỏ, cần cuộn ngang (app bật chạm cho khối này)
 *
 * Công thức rộng: thu cỡ tới 72 % (công thức trình bày) hoặc 80 % (trong dòng) cho vừa; vẫn rộng thì cuộn ngang.
 */
(function (global) {
  "use strict";
  var root = document.getElementById("root");
  var last = -1, lastWide = null, lastW = 0;
  var cur = null; // {md, o} vừa vẽ, để vẽ lại khi bề ngang đổi
  var LABEL = { tip: "Mẹo", trap: "Bẫy", note: "Lưu ý", key: "Cốt lõi" };
  var BASE = { body: 17, small: 15, large: 19 };
  var CALL = /^@(tip|trap|note|key) ?(.*)$/;
  var LISTLINE = /^\s*([-*+]|\d+[.)])\s/;

  function post(m) {
    try { global.webkit.messageHandlers.on.postMessage(m); } catch (e) { /* ngoài app */ }
  }
  function report() {
    // Chưa có bề ngang (WebView chưa được đặt khung): đo lúc này ra chiều cao sai, chờ ResizeObserver.
    if (root.clientWidth < 8) return;
    var h = Math.ceil(root.getBoundingClientRect().height);
    var wide = !!root.querySelector(".k-wide, .md-math.wide");
    if (h !== last || wide !== lastWide) { last = h; lastWide = wide; post({ type: "height", h: h, wide: wide }); }
  }

  // breaks: mỗi dòng một đoạn, trừ dòng nằm trong khối $$…$$, \[…\] hoặc ``` (tách ra sẽ vỡ công thức/mã).
  function breakLines(t) {
    var ls = t.split("\n"), res = [], inMath = "", inFence = "";
    ls.forEach(function (l, i) {
      var s = l.trim(), keep = !!(inMath || inFence);
      if (i > 0) res.push(keep ? "\n" : (LISTLINE.test(l) && LISTLINE.test(ls[i - 1]) ? "\n" : "\n\n"));
      res.push(l);
      if (inFence) { if (s.indexOf(inFence) === 0) inFence = ""; return; }
      var f = /^(```+|~~~+)/.exec(s);
      if (f && !inMath) { inFence = f[1]; return; }
      if (inMath) { if (s.indexOf(inMath) >= 0) inMath = ""; return; }
      if (s.slice(0, 2) === "$$" && s.indexOf("$$", 2) < 0) inMath = "$$";
      else if (s.slice(0, 2) === "\\[" && s.indexOf("\\]", 2) < 0) inMath = "\\]";
    });
    // Dòng ngay sau khối đóng cũng cần tách đoạn: khối tự là một khối nên không sao.
    return res.join("");
  }

  function build(md, o) {
    var lines = String(md == null ? "" : md).replace(/\r/g, "").split("\n");
    var out = [], buf = [], kind = "";
    function flush() {
      if (!buf.length) return;
      var t = buf.join("\n");
      if (o.breaks) t = breakLines(t);
      var html = MD.block(t, { partial: false });
      if (kind) html = '<div class="callout ' + kind + '"><div class="cl-label">' + LABEL[kind] + '</div><div class="cl-body">' + html + "</div></div>";
      out.push(html);
      buf = [];
    }
    lines.forEach(function (l) {
      var m = CALL.exec(l);
      var k = m ? m[1] : "";
      if (k !== kind) { flush(); kind = k; }
      buf.push(m ? m[2] : l);
    });
    flush();
    return out.join("");
  }

  // Dính dấu câu đứng ngay sau công thức vào công thức để không rớt dòng một mình.
  function glue() {
    var ks = root.querySelectorAll("span.katex:not(.katex-display span)");
    for (var i = 0; i < ks.length; i++) {
      var k = ks[i], n = k.nextSibling;
      if (!n || n.nodeType !== 3) continue;
      var m = /^[.,;:!?)…]+/.exec(n.nodeValue);
      if (!m) continue;
      var w = document.createElement("span");
      w.className = "k-glue";
      k.parentNode.insertBefore(w, k);
      w.appendChild(k);
      w.appendChild(document.createTextNode(m[0]));
      n.nodeValue = n.nodeValue.slice(m[0].length);
    }
  }

  // Bề rộng lớn nhất của một mẩu không ngắt được (.base) trong công thức trong dòng.
  function widestBase(k) {
    var bs = k.querySelectorAll(".katex-html > .base"), w = 0;
    for (var i = 0; i < bs.length; i++) w = Math.max(w, bs[i].getBoundingClientRect().width);
    return w;
  }

  // Bề rộng nội dung của khối gần nhất chứa phần tử (phần tử inline có clientWidth = 0).
  function blockWidth(el) {
    var p = el.parentElement;
    while (p && p !== root && getComputedStyle(p).display.indexOf("inline") === 0) p = p.parentElement;
    p = p || root;
    var cs = getComputedStyle(p);
    return p.clientWidth - (parseFloat(cs.paddingLeft) || 0) - (parseFloat(cs.paddingRight) || 0);
  }

  // Công thức rộng hơn chỗ chứa: thu cỡ cho vừa (có sàn), còn rộng thì cho cuộn ngang.
  function fit() {
    var ds = root.querySelectorAll(".md-math");
    for (var i = 0; i < ds.length; i++) {
      var box = ds[i], k = box.querySelector(".katex-display > .katex");
      if (!k) continue;
      var avail = box.clientWidth, need = k.scrollWidth;
      if (avail < 8 || need <= avail + 0.5) continue;
      var s = Math.max(0.72, avail / need);
      k.style.fontSize = (s * 1.12).toFixed(3) + "em"; // 1.12em là cỡ gốc của công thức trình bày (math.css)
      if (k.scrollWidth > box.clientWidth + 0.5) box.classList.add("wide");
    }
    var ks = root.querySelectorAll("span.katex:not(.katex-display span)");
    for (var j = 0; j < ks.length; j++) {
      var ki = ks[j], avail2 = blockWidth(ki);
      var w = widestBase(ki);
      if (avail2 < 8 || w <= avail2 + 0.5) continue;
      var s2 = Math.max(0.8, avail2 / w);
      ki.style.fontSize = (s2 * 1.06).toFixed(3) + "em";
      if (widestBase(ki) > avail2 + 0.5) {
        var wrap = document.createElement("span");
        wrap.className = "k-wide";
        ki.parentNode.insertBefore(wrap, ki);
        wrap.appendChild(ki);
      }
    }
  }

  function render() {
    if (!cur) return;
    var o = cur.o;
    var size = BASE[o.size] ? o.size : "body";
    var scale = typeof o.scale === "number" && o.scale > 0 ? Math.min(2.2, Math.max(0.8, o.scale)) : 1;
    root.className = "md " + (o.font === "serif" ? "serif" : "sans") + " s-" + size +
      (o.steps ? " steps" : "") + (o.muted ? " muted" : "") + (o.cards ? " cards" : "");
    root.style.fontSize = (BASE[size] * scale).toFixed(2) + "px";
    root.innerHTML = build(cur.md, o);
    lastW = root.clientWidth;
    glue();
    fit();
    report();
  }

  if (global.ResizeObserver) {
    new ResizeObserver(function () {
      // Bề ngang đổi (lần đầu đặt khung, xoay máy): vẽ lại để thu cỡ công thức theo bề ngang mới.
      if (cur && Math.abs(root.clientWidth - lastW) > 0.5) render();
      else report();
    }).observe(root);
  }
  // Phông KaTeX nạp xong thì kích thước công thức đổi: đo lại.
  if (document.fonts && document.fonts.ready) {
    document.fonts.ready.then(function () { if (cur) render(); });
  }

  global.math = {
    setTheme: function (t) {
      if (t === "dark" || t === "light") document.documentElement.setAttribute("data-theme", t);
      else document.documentElement.removeAttribute("data-theme");
    },
    set: function (md, o) {
      cur = { md: md, o: o || {} };
      last = -1; lastWide = null;
      render();
    }
  };
  setTimeout(function () { post({ type: "ready" }); }, 0);
})(window);
