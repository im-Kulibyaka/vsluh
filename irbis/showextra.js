/* krisa37™ — наложение на экран показа: сообщение, таймер обратного отсчёта и будильник.
 * Общий модуль для /show/, /sp/, /pad/. Экран: SE.screenInit() один раз, SE.screenHandle(d) в обработчике команд,
 * SE.unlock() по первому касанию (чтобы браузер разрешил звук). Сигнал — через WebAudio, файл не нужен (работает офлайн).
 * Команды: {t:'msg',x} {t:'msgclear'} {t:'timer',sec,label} {t:'timerstop'} {t:'alarm',hhmm,label} {t:'alarmstop'}
 *   {t:'vol',v} {t:'color',c} {t:'colorstop'} {t:'flash',c} {t:'strobe',c,hz} {t:'strobestop'} {t:'clock'} {t:'clockstop'} {t:'emoji',x} */
(function (global) {
  var ov, msgEl, bigEl, ac, alarmT = null, tickT = null, flashT = null, strobeT = null, clockT = null, reactT = null;

  function injectCss() {
    if (document.getElementById('se-css')) return;
    var s = document.createElement('style'); s.id = 'se-css';
    s.textContent =
      '.se-ov{position:fixed;inset:0;z-index:60;display:none;flex-direction:column;align-items:center;justify-content:center;gap:4vh;pointer-events:none;text-align:center;padding:4vw}' +
      '.se-ov.on{display:flex}' +
      '.se-ov.scrim{background:rgba(0,0,0,.6)}' +
      '.se-ov.solid{background:#000}' +
      '.se-msg{display:none;max-width:94vw;font-weight:700;font-size:8.5vw;line-height:1.2;color:#fff;text-shadow:0 2px 14px #000;white-space:pre-wrap;word-break:break-word}' +
      '.se-big{display:none;flex-direction:column;align-items:center}' +
      '.se-lab{font-size:5.5vw;color:#fff;opacity:.85;margin-bottom:1.5vh;text-shadow:0 2px 10px #000;max-width:92vw;word-break:break-word}' +
      '.se-num{font-size:26vw;line-height:1;font-weight:700;color:#fff;text-shadow:0 2px 18px #000;font-variant-numeric:tabular-nums}' +
      '.se-ring{font-size:16vw;line-height:1.1;font-weight:700;color:#fff;text-shadow:0 2px 18px #000}' +
      '@media(min-aspect-ratio:1/1){.se-msg{font-size:5.5vw}.se-num{font-size:20vh;font-size:min(20vh,30vw)}.se-ring{font-size:12vw}}';
    document.head.appendChild(s);
  }

  function audio() {
    try { if (!ac) ac = new (global.AudioContext || global.webkitAudioContext)(); if (ac.state === 'suspended') ac.resume(); } catch (e) {}
    return ac;
  }
  function beep(times) {
    var a = audio(); if (!a || SE.vol <= 0) return; var t0 = a.currentTime, peak = Math.max(0.0001, 0.6 * SE.vol);
    for (var i = 0; i < (times || 6); i++) {
      var o = a.createOscillator(), g = a.createGain();
      o.type = 'square'; o.frequency.value = (i % 2) ? 988 : 660;
      var s = t0 + i * 0.32; o.connect(g); g.connect(a.destination);
      g.gain.setValueAtTime(0.0001, s);
      g.gain.exponentialRampToValueAtTime(peak, s + 0.02);
      g.gain.exponentialRampToValueAtTime(0.0001, s + 0.3);
      o.start(s); o.stop(s + 0.32);
    }
  }
  function flash(ms) {
    clearInterval(flashT); var on = false, n = 0;
    flashT = setInterval(function () {
      on = !on; ov.style.background = on ? '#e01f1f' : '#000';
      if (++n > Math.round((ms || 7000) / 350)) stopFlash();
    }, 350);
  }
  function stopFlash() { clearInterval(flashT); flashT = null; ov.style.background = ''; }

  function clsReset() { ov.className = 'se-ov'; ov.style.background = ''; }
  function show(mode) { // mode: 'scrim' (сообщение) или 'solid' (таймер/будильник)
    ov.className = 'se-ov on ' + mode;
  }
  function hideAll() {
    clearInterval(tickT); tickT = null; clearTimeout(alarmT); alarmT = null;
    clearInterval(strobeT); strobeT = null; clearInterval(clockT); clockT = null;
    clearTimeout(reactT); reactT = null; stopFlash();
    msgEl.style.display = 'none'; bigEl.style.display = 'none'; clsReset();
  }

  function showMsg(x) {
    if (!x) { if (msgEl.style.display !== 'none') hideAll(); return; }
    clearInterval(tickT); clearTimeout(alarmT); stopFlash();
    bigEl.style.display = 'none'; msgEl.textContent = x; msgEl.style.display = 'block'; show('scrim');
  }
  function fmt(sec) { var m = Math.floor(sec / 60), s = sec % 60; return m + ':' + (s < 10 ? '0' : '') + s; }
  function setBig(lab, num, ring) {
    msgEl.style.display = 'none';
    bigEl.innerHTML = (lab ? '<div class="se-lab">' + esc(lab) + '</div>' : '') +
      (ring ? '<div class="se-ring">' + esc(ring) + '</div>' : '<div class="se-num">' + esc(num) + '</div>');
    bigEl.style.display = 'flex'; show('solid');
  }
  function esc(s) { return String(s).replace(/[&<>]/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;' }[c]; }); }

  function fire(label) { stopFlash(); setBig(label || '', null, '⏰ ' + (label || 'Время!')); beep(8); flash(8000); }

  function startTimer(sec, label) {
    clearInterval(tickT); clearTimeout(alarmT); stopFlash();
    sec = Math.max(1, Math.round(sec || 0)); var end = Date.now() + sec * 1000;
    function tick() {
      var left = Math.round((end - Date.now()) / 1000);
      if (left <= 0) { clearInterval(tickT); tickT = null; fire(label); return; }
      setBig(label, fmt(left));
    }
    tick(); tickT = setInterval(tick, 250);
  }
  function setAlarm(hhmm, label) {
    clearInterval(tickT); clearTimeout(alarmT); stopFlash();
    if (!/^\d{1,2}:\d{2}$/.test(hhmm || '')) return;
    setBig(label || 'будильник', null, '⏰ ' + hhmm);
    function check() {
      var n = new Date(), cur = ('0' + n.getHours()).slice(-2) + ':' + ('0' + n.getMinutes()).slice(-2);
      if (cur === hhmm && n.getSeconds() < 2) { fire(label || ('Будильник ' + hhmm)); return; }
      alarmT = setTimeout(check, 1000);
    }
    check();
  }

  // заливка экрана ровным цветом (свет/фон)
  function showColor(c) {
    clearInterval(tickT); clearTimeout(alarmT); clearInterval(strobeT); clearInterval(clockT); clearTimeout(reactT); stopFlash();
    msgEl.style.display = 'none'; bigEl.style.display = 'none';
    ov.className = 'se-ov on'; ov.style.background = c || '#ffffff';
  }
  // короткая вспышка и возврат к прежнему
  function oneFlash(c) {
    msgEl.style.display = 'none'; bigEl.style.display = 'none';
    ov.className = 'se-ov on'; ov.style.background = c || '#ffffff';
    clearTimeout(reactT); reactT = setTimeout(function () { ov.className = 'se-ov'; ov.style.background = ''; }, 200);
  }
  // строб: мигание цвет/чёрный, частота 1..8 Гц, авто-стоп ~6 с
  function strobe(c, hz) {
    clearInterval(strobeT); clearInterval(tickT); clearTimeout(alarmT); clearInterval(clockT); stopFlash();
    msgEl.style.display = 'none'; bigEl.style.display = 'none'; ov.className = 'se-ov on';
    var rate = Math.min(8, Math.max(1, +hz || 4)), on = false, n = 0, max = Math.round(6 * rate);
    strobeT = setInterval(function () {
      on = !on; ov.style.background = on ? (c || '#ffffff') : '#000';
      if (++n > max) hideAll();
    }, Math.round(500 / rate));
  }
  // часы на весь экран
  function showClock() {
    clearInterval(tickT); clearTimeout(alarmT); clearInterval(strobeT); clearTimeout(reactT); stopFlash();
    function t() { var n = new Date(); setBig('', ('0' + n.getHours()).slice(-2) + ':' + ('0' + n.getMinutes()).slice(-2)); }
    t(); clearInterval(clockT); clockT = setInterval(t, 1000);
  }
  // крупная реакция-эмодзи на пару секунд
  function react(x) {
    if (!x) return;
    clearInterval(tickT); clearTimeout(alarmT); clearInterval(strobeT); clearInterval(clockT); stopFlash();
    bigEl.innerHTML = '<div class="se-num" style="font-size:42vw;line-height:1">' + esc(String(x).slice(0, 8)) + '</div>';
    msgEl.style.display = 'none'; bigEl.style.display = 'flex'; show('scrim');
    clearTimeout(reactT); reactT = setTimeout(hideAll, 2600);
  }

  var SE = {
    vol: 1,          // громкость экрана 0..1 (звуки и сигнал)
    onVol: null,     // страница ставит сюда свою функцию, чтобы применить громкость к уже играющим звукам
    setVol: function (v) { v = Math.max(0, Math.min(1, +v || 0)); SE.vol = v; if (SE.onVol) try { SE.onVol(v); } catch (e) {} },
    screenInit: function () {
      injectCss();
      ov = document.createElement('div'); ov.className = 'se-ov';
      msgEl = document.createElement('div'); msgEl.className = 'se-msg';
      bigEl = document.createElement('div'); bigEl.className = 'se-big';
      ov.appendChild(msgEl); ov.appendChild(bigEl); document.body.appendChild(ov);
    },
    unlock: function () { audio(); },
    stopAll: hideAll,
    tapDismiss: function () { if (ov) { ov.style.pointerEvents = 'auto'; ov.addEventListener('click', function () { audio(); hideAll(); }); } },
    screenHandle: function (d) {
      if (!d || !d.t || !ov) return false;
      switch (d.t) {
        case 'msg': showMsg(d.x); return true;
        case 'msgclear': showMsg(''); return true;
        case 'timer': startTimer(d.sec, d.label); return true;
        case 'timerstop': hideAll(); return true;
        case 'alarm': setAlarm(d.hhmm, d.label); return true;
        case 'alarmstop': hideAll(); return true;
        case 'vol': SE.setVol(d.v); return true;
        case 'color': showColor(d.c); return true;
        case 'colorstop': hideAll(); return true;
        case 'flash': oneFlash(d.c); return true;
        case 'strobe': strobe(d.c, d.hz); return true;
        case 'strobestop': hideAll(); return true;
        case 'clock': showClock(); return true;
        case 'clockstop': hideAll(); return true;
        case 'emoji': react(d.x); return true;
      }
      return false;
    }
  };
  global.SE = SE;
})(window);
