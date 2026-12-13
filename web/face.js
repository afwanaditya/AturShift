// Modul pengenalan wajah AturShift.
//
// Library @vladmandic/face-api dan modelnya dimuat secara LAZY: baru diunduh
// saat aturFace.capture() pertama kali dipanggil, bukan saat aplikasi dibuka.
//
// API global:
//   aturFace.capture({ title, instruction })
//     -> Promise<{ descriptor: number[128], photo: string (data URL JPEG) } | null>
//     null = dibatalkan. Gagal = reject Error berpesan bahasa Indonesia
//     (pesan yang sama juga disimpan di aturFace.lastError).
//   aturFace.isSupported()      -> boolean
//   aturFace.unsupportedReason() -> string | null
(function () {
  'use strict';

  var VERSION = '1.7.15';
  var BASE = 'https://cdn.jsdelivr.net/npm/@vladmandic/face-api@' + VERSION;
  var LIB_URL = BASE + '/dist/face-api.js';
  var MODEL_URL = BASE + '/model/';
  var PHOTO_WIDTH = 480;

  var MSG = {
    insecure: 'Kamera hanya bisa dipakai lewat koneksi aman (HTTPS) atau localhost.',
    noApi: 'Browser ini tidak mendukung akses kamera. Coba gunakan Chrome, Edge, atau Safari terbaru.',
    denied: 'Izin kamera ditolak. Izinkan akses kamera untuk situs ini di pengaturan browser, lalu coba lagi.',
    notFound: 'Kamera tidak ditemukan di perangkat ini.',
    busy: 'Kamera sedang dipakai aplikasi lain. Tutup aplikasi tersebut lalu coba lagi.',
    camera: 'Kamera gagal dibuka. Coba lagi.',
    model: 'Model pengenalan wajah gagal dimuat. Periksa koneksi internet lalu coba lagi.',
    running: 'Kamera sedang dipakai. Selesaikan pengambilan wajah sebelumnya.',
    process: 'Wajah gagal diproses. Coba lagi.',
  };

  var api = { lastError: null };
  var modelsPromise = null;
  var active = false;

  function unsupportedReason() {
    if (!window.isSecureContext) return MSG.insecure;
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) return MSG.noApi;
    return null;
  }

  function loadScript(src) {
    return new Promise(function (resolve, reject) {
      var s = document.createElement('script');
      s.src = src;
      s.async = true;
      s.crossOrigin = 'anonymous';
      s.onload = function () { resolve(); };
      s.onerror = function () { s.remove(); reject(new Error(MSG.model)); };
      document.head.appendChild(s);
    });
  }

  // Muat library + 3 model sekali saja. Bila gagal, boleh dicoba lagi.
  function loadModels() {
    if (!modelsPromise) {
      modelsPromise = (window.faceapi ? Promise.resolve() : loadScript(LIB_URL))
        .then(function () {
          var fa = window.faceapi;
          if (!fa) throw new Error(MSG.model);
          return Promise.all([
            fa.nets.tinyFaceDetector.loadFromUri(MODEL_URL),
            fa.nets.faceLandmark68Net.loadFromUri(MODEL_URL),
            fa.nets.faceRecognitionNet.loadFromUri(MODEL_URL),
          ]);
        })
        .catch(function () {
          modelsPromise = null;
          throw new Error(MSG.model);
        });
    }
    return modelsPromise;
  }

  function cameraError(err) {
    var name = err && err.name;
    if (name === 'NotAllowedError' || name === 'SecurityError' || name === 'PermissionDeniedError') {
      return new Error(MSG.denied);
    }
    if (name === 'NotFoundError' || name === 'OverconstrainedError' || name === 'DevicesNotFoundError') {
      return new Error(MSG.notFound);
    }
    if (name === 'NotReadableError' || name === 'TrackStartError' || name === 'AbortError') {
      return new Error(MSG.busy);
    }
    return new Error(MSG.camera);
  }

  // ------------------------------------------------------------------
  // Overlay
  // ------------------------------------------------------------------

  var STYLE_ID = 'aturface-style';
  var CSS = [
    '.af-overlay{position:fixed;inset:0;z-index:2147483000;display:flex;align-items:center;justify-content:center;',
    'background:rgba(30,27,75,.88);font-family:Inter,system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;padding:16px;box-sizing:border-box}',
    '.af-card{background:#fff;border-radius:20px;width:100%;max-width:420px;max-height:100%;overflow:auto;padding:20px;box-sizing:border-box;',
    'box-shadow:0 20px 60px rgba(0,0,0,.35);color:#1E1B4B}',
    '.af-title{margin:0 0 4px;font-size:20px;font-weight:700}',
    '.af-instr{margin:0 0 14px;color:#475569;font-size:14px;line-height:1.45}',
    '.af-stage{position:relative;width:100%;aspect-ratio:3/4;background:#0f0d2a;border-radius:16px;overflow:hidden}',
    '.af-video{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;transform:scaleX(-1)}',
    '.af-oval{position:absolute;left:50%;top:47%;width:62%;height:70%;transform:translate(-50%,-50%);',
    'border:3px dashed rgba(255,255,255,.85);border-radius:50%;box-shadow:0 0 0 9999px rgba(15,13,42,.35);transition:border-color .2s}',
    '.af-oval.ok{border-style:solid;border-color:#22C55E}',
    '.af-status{margin:14px 0 0;padding:10px 12px;border-radius:12px;background:#E0E7FF;color:#4338CA;font-size:14px;font-weight:600;text-align:center}',
    '.af-status.warn{background:#FFF1EC;color:#9A3412}',
    '.af-status.ok{background:#DCFCE7;color:#166534}',
    '.af-actions{display:flex;gap:10px;margin-top:14px}',
    '.af-btn{flex:1;height:48px;border-radius:12px;font:600 15px Inter,system-ui,sans-serif;cursor:pointer;border:1px solid #E2E8F0;background:#fff;color:#1E1B4B}',
    '.af-btn.primary{background:#4338CA;border-color:#4338CA;color:#fff}',
    '.af-btn:disabled{opacity:.45;cursor:not-allowed}',
  ].join('');

  function ensureStyle() {
    if (document.getElementById(STYLE_ID)) return;
    var st = document.createElement('style');
    st.id = STYLE_ID;
    st.textContent = CSS;
    document.head.appendChild(st);
  }

  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text != null) e.textContent = text;
    return e;
  }

  function buildOverlay(title, instruction) {
    ensureStyle();
    var overlay = el('div', 'af-overlay');
    overlay.setAttribute('role', 'dialog');
    overlay.setAttribute('aria-modal', 'true');
    var card = el('div', 'af-card');
    var h = el('h2', 'af-title', title || 'Ambil foto wajah');
    var p = el('p', 'af-instr', instruction || 'Posisikan wajah di dalam bingkai, lalu tekan Ambil.');
    var stage = el('div', 'af-stage');
    var video = el('video', 'af-video');
    video.setAttribute('playsinline', '');
    video.setAttribute('autoplay', '');
    video.muted = true;
    var oval = el('div', 'af-oval');
    stage.appendChild(video);
    stage.appendChild(oval);
    var status = el('div', 'af-status', 'Membuka kamera…');
    var actions = el('div', 'af-actions');
    var cancel = el('button', 'af-btn', 'Batal');
    cancel.type = 'button';
    var take = el('button', 'af-btn primary', 'Ambil');
    take.type = 'button';
    take.disabled = true;
    actions.appendChild(cancel);
    actions.appendChild(take);
    card.appendChild(h);
    card.appendChild(p);
    card.appendChild(stage);
    card.appendChild(status);
    card.appendChild(actions);
    overlay.appendChild(card);

    // Jangan biarkan event sampai ke Flutter di bawahnya.
    ['pointerdown', 'pointerup', 'pointermove', 'wheel', 'touchstart', 'touchmove', 'keydown', 'keyup'].forEach(
      function (t) { overlay.addEventListener(t, function (e) { e.stopPropagation(); }); }
    );

    document.body.appendChild(overlay);
    return { overlay: overlay, video: video, oval: oval, status: status, cancel: cancel, take: take };
  }

  function setStatus(ui, text, kind) {
    ui.status.textContent = text;
    ui.status.className = 'af-status' + (kind ? ' ' + kind : '');
  }

  function grabPhoto(video) {
    var vw = video.videoWidth || 640;
    var vh = video.videoHeight || 480;
    var w = Math.min(PHOTO_WIDTH, vw);
    var h = Math.round(w * vh / vw);
    var canvas = document.createElement('canvas');
    canvas.width = w;
    canvas.height = h;
    canvas.getContext('2d').drawImage(video, 0, 0, w, h);
    return canvas.toDataURL('image/jpeg', 0.85);
  }

  // ------------------------------------------------------------------
  // capture()
  // ------------------------------------------------------------------

  function capture(options) {
    options = options || {};
    api.lastError = null;

    function fail(err) {
      api.lastError = (err && err.message) || MSG.process;
      return Promise.reject(new Error(api.lastError));
    }

    var reason = unsupportedReason();
    if (reason) return fail(new Error(reason));
    if (active) return fail(new Error(MSG.running));
    active = true;

    var ui = buildOverlay(options.title, options.instruction);
    var stream = null;
    var timer = null;
    var closed = false;
    var detecting = false;
    var ready = false;

    return new Promise(function (resolve, reject) {
      function cleanup() {
        closed = true;
        active = false;
        if (timer) clearTimeout(timer);
        if (stream) stream.getTracks().forEach(function (t) { t.stop(); });
        stream = null;
        try { ui.video.srcObject = null; } catch (e) { /* abaikan */ }
        ui.overlay.remove();
        document.removeEventListener('keydown', onKey, true);
      }

      function finish(result) {
        if (closed) return;
        cleanup();
        resolve(result);
      }

      function abort(err) {
        if (closed) return;
        cleanup();
        api.lastError = (err && err.message) || MSG.process;
        reject(new Error(api.lastError));
      }

      function onKey(e) {
        if (e.key === 'Escape') { e.stopPropagation(); finish(null); }
      }
      document.addEventListener('keydown', onKey, true);

      ui.cancel.addEventListener('click', function () { finish(null); });

      function detectorOptions() {
        return new window.faceapi.TinyFaceDetectorOptions({ inputSize: 320, scoreThreshold: 0.5 });
      }

      // Cek jumlah wajah berkala untuk mengaktifkan tombol Ambil.
      function loop() {
        if (closed) return;
        if (detecting || !ready || ui.video.readyState < 2) {
          timer = setTimeout(loop, 250);
          return;
        }
        detecting = true;
        window.faceapi.detectAllFaces(ui.video, detectorOptions())
          .then(function (faces) {
            if (closed) return;
            var n = faces.length;
            if (n === 1) {
              setStatus(ui, 'Tepat satu wajah terdeteksi', 'ok');
              ui.oval.classList.add('ok');
              ui.take.disabled = false;
            } else {
              setStatus(ui, n === 0 ? 'Wajah tidak terdeteksi' : 'Terdeteksi lebih dari satu wajah', 'warn');
              ui.oval.classList.remove('ok');
              ui.take.disabled = true;
            }
          })
          .catch(function () { /* frame berikutnya dicoba lagi */ })
          .then(function () {
            detecting = false;
            if (!closed) timer = setTimeout(loop, 300);
          });
      }

      ui.take.addEventListener('click', function () {
        if (closed || !ready) return;
        ui.take.disabled = true;
        setStatus(ui, 'Memproses wajah…');
        var photo = grabPhoto(ui.video);
        window.faceapi.detectAllFaces(ui.video, detectorOptions())
          .withFaceLandmarks()
          .withFaceDescriptors()
          .then(function (results) {
            if (closed) return;
            if (results.length !== 1) {
              setStatus(ui, results.length === 0
                ? 'Wajah tidak terdeteksi, coba lagi'
                : 'Terdeteksi lebih dari satu wajah', 'warn');
              return;
            }
            finish({
              descriptor: Array.from(results[0].descriptor),
              photo: photo,
            });
          })
          .catch(function () {
            if (!closed) setStatus(ui, 'Wajah gagal diproses, coba lagi', 'warn');
          });
      });

      navigator.mediaDevices
        .getUserMedia({
          audio: false,
          video: { facingMode: 'user', width: { ideal: 640 }, height: { ideal: 480 } },
        })
        .catch(function (err) { throw cameraError(err); })
        .then(function (s) {
          if (closed) { s.getTracks().forEach(function (t) { t.stop(); }); return; }
          stream = s;
          ui.video.srcObject = s;
          var playing = ui.video.play();
          if (playing && playing.catch) playing.catch(function () { /* autoplay sudah muted */ });
          setStatus(ui, 'Memuat model…');
          return loadModels();
        })
        .then(function () {
          if (closed) return;
          ready = true;
          setStatus(ui, 'Mencari wajah…');
          loop();
        })
        .catch(abort);
    });
  }

  api.capture = capture;
  api.isSupported = function () { return unsupportedReason() === null; };
  api.unsupportedReason = unsupportedReason;
  api.version = VERSION;

  window.aturFace = api;
})();
