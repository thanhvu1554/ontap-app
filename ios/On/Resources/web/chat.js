/* Transcript chat của app Ôn. Swift giữ trạng thái và nhả chữ theo khung hình (StreamPacer); trang này chỉ vẽ.
 *
 * chat.setTheme("light"|"dark")
 * chat.load([{id, role:"user"|"bot", text, images:[{src?}], cards:[{kind,id,title}]}])   lịch sử, không hiệu ứng
 * chat.addUser({id, text, images})
 * chat.bot(id, text, partial)        tạo hoặc cập nhật lời bot (markdown + LaTeX), partial = còn đang chảy
 * chat.addCard(id, {kind, id, title})
 * chat.finish(id, {error?, stopped?})
 * chat.think(text|null)              chip "Đang nghĩ"
 * chat.clear()
 * chat.setInsets(top, bottom)        px chừa cho thanh trên / composer
 * chat.scrollToBottom(smooth)
 * -> {type:"ready"} · {type:"card", kind, id} · {type:"copy", id, text} · {type:"open_url", url}
 */
(function (global) {
  "use strict";
  var LABELS = { copy: "Chép", copied: "Đã chép", bottom: "Xuống cuối", image: "Ảnh", thinking: "Đang nghĩ", stopped: "Đã dừng" };
  var KIND = { cau: "Câu hỏi", de: "Đề", dang: "Dạng", xuat: "Tải đề: PDF, Word", tai: "Tải file Word", luyen: "Ra thêm câu luyện", mo: "Mở" };
  var ICON = {
    copy: '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linejoin="round"><rect x="7" y="7" width="10" height="10" rx="2.2"/><path d="M13 7V5.2A2.2 2.2 0 0 0 10.8 3H5.2A2.2 2.2 0 0 0 3 5.2v5.6A2.2 2.2 0 0 0 5.2 13H7"/></svg>',
    check: '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="m4.5 10.5 3.5 3.5 7.5-8"/></svg>',
    down: '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="M8 3v10M3.5 8.5 8 13l4.5-4.5"/></svg>',
    go: '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="m6 3 5 5-5 5"/></svg>',
    image: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linejoin="round"><rect x="3" y="4" width="18" height="16" rx="3"/><circle cx="9" cy="10" r="1.8"/><path d="m4 17 5-4.5 4 3.5 3-2.5 4 3.5"/></svg>',
    cau: '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><circle cx="10" cy="10" r="7.2"/><path d="M7.9 8a2.2 2.2 0 1 1 3.1 2c-.7.4-1 .8-1 1.5M10 14.2v.1"/></svg>',
    de: '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M5 2.8h7l3.5 3.5V16a1.2 1.2 0 0 1-1.2 1.2H5A1.2 1.2 0 0 1 3.8 16V4A1.2 1.2 0 0 1 5 2.8Z"/><path d="M7 10h6M7 13h4"/></svg>',
    xuat: '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M10 3v9M6.5 8.5 10 12l3.5-3.5"/><path d="M4 13.5V16a1.2 1.2 0 0 0 1.2 1.2h9.6A1.2 1.2 0 0 0 16 16v-2.5"/></svg>',
    tai: '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M10 3v9M6.5 8.5 10 12l3.5-3.5"/><path d="M4 13.5V16a1.2 1.2 0 0 0 1.2 1.2h9.6A1.2 1.2 0 0 0 16 16v-2.5"/></svg>',
    luyen: '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M10 3v14M3 10h14"/></svg>',
    mo: '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="14" height="14" rx="3"/><path d="M8 7h5v5M13 7l-6 6"/></svg>',
    dang: '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="M3.5 4c1.5 7 4 11 6.5 11s5-4 6.5-11"/><circle cx="10" cy="9.5" r="1.1" fill="currentColor" stroke="none"/></svg>'
  };

  function h(tag, cls, html) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (html != null) e.innerHTML = html;
    return e;
  }
  function post(msg) {
    try { global.webkit.messageHandlers.on.postMessage(msg); } catch (e) { /* ngoài app */ }
  }
  function esc(s) { return MD.esc(s); }

  document.addEventListener("click", function (e) {
    var a = e.target.closest && e.target.closest("a[href]");
    if (a) {
      e.preventDefault();
      var url = a.getAttribute("data-href") || a.getAttribute("href");
      if (/^https?:/i.test(url)) post({ type: "open_url", url: url });
      return;
    }
    var btn = e.target.closest && e.target.closest("[data-copy]");
    if (btn) {
      var pre = btn.closest(".md-code").querySelector("pre");
      post({ type: "copy", id: "", text: pre ? pre.textContent : "" });
      var old = btn.textContent;
      btn.textContent = LABELS.copied; btn.classList.add("done");
      setTimeout(function () { btn.textContent = old; btn.classList.remove("done"); }, 1400);
    }
  });

  var scroller = h("div", "scroller");
  var log = h("div", "log");
  var thinkEl = h("div", "think", '<span class="dots3"><i></i><i></i><i></i></span><span class="tx"></span>');
  var toBottom = h("button", "to-bottom", ICON.down);
  toBottom.type = "button";
  scroller.appendChild(log);
  document.body.appendChild(scroller);
  document.body.appendChild(toBottom);
  log.appendChild(thinkEl);

  var msgs = {};           // id -> {el, body, md, text, cards, actions}
  var restoring = false;
  var stick = true, gliding = false, loop = 0, lastFrame = 0, touching = false, userUntil = 0;
  var reduceMotion = !!(global.matchMedia && global.matchMedia("(prefers-reduced-motion: reduce)").matches);

  /* ---------- cuộn ---------- */
  function atBottom() { return scroller.scrollHeight - scroller.scrollTop - scroller.clientHeight < 64; }
  function kick() {
    if (loop) return;
    lastFrame = 0;
    loop = requestAnimationFrame(frame);
  }
  function frame(now) {
    loop = 0;
    var dt = lastFrame ? Math.min(50, now - lastFrame) : 16;
    lastFrame = now;
    if (gliding) {
      if (!stick || touching) { gliding = false; }
      else {
        var target = scroller.scrollHeight - scroller.clientHeight;
        var diff = target - scroller.scrollTop;
        if (diff <= 0.5 || reduceMotion) { if (diff > 0) scroller.scrollTop = target; gliding = false; }
        else scroller.scrollTop = scroller.scrollTop + Math.max(0.5, diff * Math.min(1, dt / 90));
      }
    }
    if (gliding) loop = requestAnimationFrame(frame);
  }
  function follow() { if (stick) { gliding = true; kick(); } updateToBottom(); }
  function updateToBottom() { toBottom.classList.toggle("show", !stick && scroller.scrollHeight > scroller.clientHeight + 40); }
  scroller.addEventListener("touchstart", function () { touching = true; gliding = false; userUntil = Date.now() + 2000; }, { passive: true });
  scroller.addEventListener("touchmove", function () { userUntil = Date.now() + 2000; }, { passive: true });
  scroller.addEventListener("touchend", function () { touching = false; userUntil = Date.now() + 1200; }, { passive: true });
  scroller.addEventListener("touchcancel", function () { touching = false; userUntil = Date.now() + 600; }, { passive: true });
  scroller.addEventListener("scroll", function () {
    if (touching || Date.now() < userUntil) stick = atBottom();
    updateToBottom();
  }, { passive: true });
  toBottom.addEventListener("click", function () { stick = true; follow(); });
  if (global.ResizeObserver) new ResizeObserver(function () { follow(); }).observe(log);

  /* ---------- vá HTML: giữ phần tử không đổi để chữ chảy không nháy ---------- */
  function patch(el, html) {
    var tmp = document.createElement("div");
    tmp.innerHTML = html;
    var next = tmp.children, i;
    for (i = 0; i < next.length; i++) {
      var cur = el.children[i], nx = next[i];
      if (cur && cur.tagName === nx.tagName && cur.className.replace(/\s*fresh\b/, "") === nx.className) {
        if (cur.innerHTML !== nx.innerHTML) cur.innerHTML = nx.innerHTML;
        continue;
      }
      var clone = nx.cloneNode(true);
      if (cur) el.replaceChild(clone, cur);
      else { if (!restoring) clone.classList.add("fresh"); el.appendChild(clone); }
    }
    while (el.children.length > next.length) el.removeChild(el.lastChild);
  }

  function before(node) { log.insertBefore(node, thinkEl); }

  function botMsg(id) {
    var m = msgs[id];
    if (m) return m;
    var el = h("div", "msg bot" + (restoring ? " still" : ""));
    el.setAttribute("data-id", id);
    var body = h("div", "seg md");
    el.appendChild(body);
    before(el);
    m = msgs[id] = { el: el, body: body, text: "", cards: null, actions: null };
    return m;
  }

  function addUser(u) {
    var el = h("div", "msg user" + (restoring ? " still" : ""));
    el.setAttribute("data-id", u.id || "");
    var imgs = u.images || [];
    if (imgs.length) {
      var row = h("div", "files" + (imgs.length === 1 ? " one" : ""));
      imgs.forEach(function (im) {
        var t = h("div", "thumb");
        t.setAttribute("aria-label", LABELS.image);
        if (im.src) { var img = document.createElement("img"); img.src = im.src; img.alt = ""; t.appendChild(img); }
        else t.innerHTML = ICON.image;
        row.appendChild(t);
      });
      el.appendChild(row);
    }
    if (u.text) {
      var b = h("div", "bubble");
      b.appendChild(document.createTextNode(u.text));
      el.appendChild(b);
    }
    before(el);
    stick = true;
    follow();
  }

  function addCard(id, c) {
    var m = botMsg(id);
    if (!m.cards) { m.cards = h("div", "cards"); m.el.insertBefore(m.cards, m.actions); }
    var b = h("button", "card");
    b.type = "button";
    var k = c.kind || "";
    b.innerHTML = '<span class="ico">' + (ICON[k] || ICON.dang) + '</span><span class="tx"><div class="k">' + esc(KIND[k] || k) +
      '</div><div class="t"></div></span><span class="go">' + ICON.go + "</span>";
    b.querySelector(".t").textContent = c.title || c.id || "";
    b.addEventListener("click", function () { post({ type: "card", kind: k, id: c.id }); });
    if (!restoring) b.classList.add("fresh");
    m.cards.appendChild(b);
    follow();
  }

  function addActions(m, id) {
    if (m.actions) return;
    var row = h("div", "actions");
    var copy = h("button", "act", ICON.copy);
    copy.type = "button"; copy.setAttribute("aria-label", LABELS.copy);
    copy.addEventListener("click", function () {
      post({ type: "copy", id: id, text: m.text });
      copy.innerHTML = ICON.check; copy.classList.add("done");
      setTimeout(function () { copy.innerHTML = ICON.copy; copy.classList.remove("done"); }, 1400);
    });
    row.appendChild(copy);
    m.el.appendChild(row);
    m.actions = row;
  }

  var chat = {
    setTheme: function (t) {
      if (t === "dark" || t === "light") document.documentElement.setAttribute("data-theme", t);
      else document.documentElement.removeAttribute("data-theme");
    },
    clear: function () {
      msgs = {};
      while (log.firstChild) log.removeChild(log.firstChild);
      log.appendChild(thinkEl);
      thinkEl.classList.remove("on");
      stick = true; updateToBottom();
    },
    load: function (items) {
      chat.clear();
      restoring = true;
      log.classList.add("still");
      try {
        (items || []).forEach(function (it) {
          if (it.role === "user") addUser(it);
          else {
            var m = botMsg(it.id);
            m.text = it.text || "";
            patch(m.body, MD.block(m.text));
            (it.cards || []).forEach(function (c) { addCard(it.id, c); });
            addActions(m, it.id);
          }
        });
      } finally { restoring = false; log.classList.remove("still"); }
      stick = true;
      scroller.scrollTop = scroller.scrollHeight;
      updateToBottom();
    },
    addUser: addUser,
    bot: function (id, text, partial) {
      var m = botMsg(id);
      thinkEl.classList.remove("on");
      m.text = text;
      patch(m.body, MD.block(text, { partial: !!partial }));
      follow();
    },
    addCard: addCard,
    finish: function (id, info) {
      var m = msgs[id];
      if (!m) return;
      info = info || {};
      thinkEl.classList.remove("on");
      patch(m.body, MD.block(m.text));
      if (info.error) m.el.insertBefore(h("div", "err", esc(info.error)), m.actions);
      if (info.stopped) m.el.insertBefore(h("div", "stopped", esc(LABELS.stopped)), m.actions);
      addActions(m, id);
      follow();
    },
    think: function (text) {
      if (text == null) { thinkEl.classList.remove("on"); return; }
      thinkEl.querySelector(".tx").textContent = text || LABELS.thinking;
      thinkEl.classList.add("on");
      log.appendChild(thinkEl);
      follow();
    },
    setInsets: function (top, bottom) {
      var st = document.documentElement.style;
      if (top != null) st.setProperty("--top", Math.max(0, +top || 0) + "px");
      if (bottom != null) st.setProperty("--bottom", Math.max(0, +bottom || 0) + "px");
      follow();
    },
    scrollToBottom: function (smooth) {
      stick = true;
      if (smooth && !reduceMotion) { gliding = true; kick(); } else scroller.scrollTop = scroller.scrollHeight;
      updateToBottom();
    }
  };
  toBottom.setAttribute("aria-label", LABELS.bottom);
  global.chat = chat;
  setTimeout(function () { post({ type: "ready" }); }, 0);
})(window);
