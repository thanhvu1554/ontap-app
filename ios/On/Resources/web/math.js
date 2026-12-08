/* Trang tự đo chiều cao cho MathView: markdown + LaTeX (md.js, KaTeX), vài hộp nhấn.
 *
 * math.setTheme("light"|"dark")
 * math.set(markdown, {font:"sans"|"serif", size:"body"|"small"|"large", steps:bool, breaks:bool, muted:bool})
 *   steps  : danh sách đánh số vẽ thành các bước tròn màu nhấn
 *   breaks : mỗi xuống dòng thành một đoạn (lời giải viết từng dòng)
 *   dòng bắt đầu bằng "@tip ", "@trap ", "@note ", "@key " (liên tiếp) thành hộp nhấn có nhãn
 * -> {type:"ready"} · {type:"height", h}
 */
(function (global) {
  "use strict";
  var root = document.getElementById("root");
  var last = -1;
  var LABEL = { tip: "Mẹo", trap: "Bẫy", note: "Lưu ý", key: "Cốt lõi" };
  var CALL = /^@(tip|trap|note|key) ?(.*)$/;
  var LISTLINE = /^\s*([-*+]|\d+[.)])\s/;

  function post(m) {
    try { global.webkit.messageHandlers.on.postMessage(m); } catch (e) { /* ngoài app */ }
  }
  function report() {
    var h = Math.ceil(root.getBoundingClientRect().height);
    if (h !== last) { last = h; post({ type: "height", h: h }); }
  }
  function breakLines(t) {
    var ls = t.split("\n"), res = [];
    ls.forEach(function (l, i) {
      if (i > 0) res.push(LISTLINE.test(l) && LISTLINE.test(ls[i - 1]) ? "\n" : "\n\n");
      res.push(l);
    });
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

  if (global.ResizeObserver) new ResizeObserver(report).observe(root);

  // Dính dấu câu đứng ngay sau công thức vào công thức để không rớt dòng một mình.
  function glue() {
    var ks = root.querySelectorAll("span.katex:not(.katex-display span)");
    for (var i = 0; i < ks.length; i++) {
      var k = ks[i], n = k.nextSibling;
      if (!n || n.nodeType !== 3) continue;
      var m = /^[.,;:!?)…]+/.exec(n.nodeValue);
      if (!m) continue;
      var w = document.createElement("span");
      w.style.whiteSpace = "nowrap";
      k.parentNode.insertBefore(w, k);
      w.appendChild(k);
      w.appendChild(document.createTextNode(m[0]));
      n.nodeValue = n.nodeValue.slice(m[0].length);
    }
  }

  global.math = {
    setTheme: function (t) {
      if (t === "dark" || t === "light") document.documentElement.setAttribute("data-theme", t);
      else document.documentElement.removeAttribute("data-theme");
    },
    set: function (md, o) {
      o = o || {};
      root.className = "md " + (o.font === "serif" ? "serif" : "sans") + " s-" + (o.size || "body") +
        (o.steps ? " steps" : "") + (o.muted ? " muted" : "");
      root.innerHTML = build(md, o);
      glue();
      report();
    }
  };
  setTimeout(function () { post({ type: "ready" }); }, 0);
})(window);
