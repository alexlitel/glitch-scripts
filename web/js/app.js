'use strict';

// ============================================================================
// CHANNEL SHIFTER — Studio UI, Dual-Res Preview, Theme & Export
// Depends on: core/channel-shifter.js, web/js/state.js, web/js/drift.js
// ============================================================================

const { scratchPool, renderChannelShifter } = window.ChannelShifterCore;
const { CHANNEL_DEFS, defaultState, PRESETS, describePipeline } = window.ChannelShifterState;

let state = defaultState();
let fullSourceCanvas = null;
let sharpImageData = null;
let sharpOutBuffer = null;
let sharpScale = 1.0;
let scrubImageData = null;
let scrubOutBuffer = null;
let scrubScale = 1.0;
let scrubOffCanvas = null;
let scrubOffCtx = null;

let sourceFileName = '';
let zoomMode = 'fit';
let rafPending = false;
let pendingFast = false;
let settleTimer = null;
let toastTimer = null;

const $ = (id) => document.getElementById(id);
const outputCanvas = $('outputCanvas');
const outputCtx = outputCanvas.getContext('2d', { alpha: false });

const drift = window.createDriftController({
  $,
  getState: () => state,
  getPreview: () => ({ imageData: sharpImageData, scale: sharpScale, outBuffer: sharpOutBuffer }),
  getOutputCanvas: () => outputCanvas,
  getOutputCtx: () => outputCtx,
  getZoomMode: () => zoomMode,
  hasFullSource: () => Boolean(fullSourceCanvas),
  applyZoom,
  syncUiFromState,
  scheduleRender,
  showToast
});

// ============================================================================
// Theme Management (Respects System Light / Dark Mode)
// ============================================================================

const colorSchemeMQ = window.matchMedia('(prefers-color-scheme: dark)');

function getEffectiveTheme() {
  const explicit = document.documentElement.getAttribute('data-theme');
  if (explicit === 'crt' || explicit === 'paper') return explicit;
  return colorSchemeMQ.matches ? 'crt' : 'paper';
}

function syncThemeButton() {
  const active = getEffectiveTheme();
  const btn = $('btnTheme');
  btn.textContent = active === 'crt' ? 'PAPER' : 'CRT';
  btn.setAttribute('aria-pressed', String(active === 'crt'));
  btn.title = active === 'crt' ? 'Switch to 1-Bit Paper (Light)' : 'Switch to 1-Bit CRT (Dark)';
}

function toggleTheme() {
  const next = getEffectiveTheme() === 'crt' ? 'paper' : 'crt';
  document.documentElement.setAttribute('data-theme', next);
  syncThemeButton();
  showToast(next === 'crt' ? 'THEME: 1-BIT CRT DARK' : 'THEME: 1-BIT RISO PAPER');
}

colorSchemeMQ.addEventListener('change', () => {
  if (!document.documentElement.hasAttribute('data-theme')) {
    syncThemeButton();
  }
});

function showToast(msg) {
  const el = $('toast');
  el.textContent = msg;
  el.hidden = false;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => { el.hidden = true; }, 2200);
}

function syncImageReadyButtons() {
  const hasImg = Boolean(fullSourceCanvas);
  $('btnCopyImg').disabled = !hasImg;
  $('btnDownloadJpg').disabled = !hasImg;
  $('btnDownloadPng').disabled = !hasImg;
  $('mCopyImg').disabled = !hasImg;
  $('mDownloadJpg').disabled = !hasImg;
  $('emptyDropBtn').hidden = hasImg;
  $('canvasFrame').hidden = !hasImg;
}

// ============================================================================
// Image Loading & Dual-Tier Preview Buffers
// ============================================================================

function makeScaledImageData(srcCanvas, maxDim) {
  let w = srcCanvas.width;
  let h = srcCanvas.height;
  let scale = 1.0;
  if (Math.max(w, h) > maxDim) {
    scale = maxDim / Math.max(w, h);
    w = Math.max(1, Math.round(w * scale));
    h = Math.max(1, Math.round(h * scale));
  }
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  const ctx = c.getContext('2d', { willReadFrequently: true });
  ctx.imageSmoothingEnabled = true;
  ctx.imageSmoothingQuality = 'high';
  ctx.drawImage(srcCanvas, 0, 0, w, h);
  const imgData = ctx.getImageData(0, 0, w, h);
  c.width = 0; c.height = 0;
  return { imgData, scale, w, h };
}

function loadSourceCanvas(canvas, name, silent = false) {
  if (fullSourceCanvas) {
    fullSourceCanvas.width = 0;
    fullSourceCanvas.height = 0;
  }
  fullSourceCanvas = canvas;
  sourceFileName = name || 'image.png';

  const isCompact = window.innerWidth <= 940;
  const sharp = makeScaledImageData(canvas, isCompact ? 860 : 1200);
  sharpImageData = sharp.imgData;
  sharpScale = sharp.scale;
  sharpOutBuffer = new ImageData(sharp.w, sharp.h);

  const scrub = makeScaledImageData(canvas, isCompact ? 480 : 680);
  scrubImageData = scrub.imgData;
  scrubScale = scrub.scale;
  scrubOutBuffer = new ImageData(scrub.w, scrub.h);

  if (!scrubOffCanvas) {
    scrubOffCanvas = document.createElement('canvas');
    scrubOffCtx = scrubOffCanvas.getContext('2d', { alpha: false });
  }
  scrubOffCanvas.width = scrub.w;
  scrubOffCanvas.height = scrub.h;

  outputCanvas.width = sharp.w;
  outputCanvas.height = sharp.h;

  syncImageReadyButtons();
  buildManualChannelUI();
  if (drift.active) {
    drift.start();
  } else {
    scheduleRender(true, false);
  }
  if (!silent) showToast(`LOADED ${sourceFileName.toUpperCase()} (${canvas.width}×${canvas.height})`);
}

function loadImageFile(file) {
  if (!file || !file.type.startsWith('image/')) {
    showToast('NOT AN IMAGE FILE');
    return;
  }
  const url = URL.createObjectURL(file);
  const img = new Image();
  img.onload = () => {
    const c = document.createElement('canvas');
    c.width = img.naturalWidth;
    c.height = img.naturalHeight;
    const ctx = c.getContext('2d', { willReadFrequently: true });
    ctx.drawImage(img, 0, 0);
    URL.revokeObjectURL(url);
    loadSourceCanvas(c, file.name);
  };
  img.onerror = () => {
    URL.revokeObjectURL(url);
    showToast('DECODE FAILED');
  };
  img.src = url;
}

// ============================================================================
// Adaptive Rendering & Full-Res Export
// ============================================================================

function scheduleRender(immediate = false, fastScrub = false) {
  clearTimeout(settleTimer);
  if (immediate) {
    renderNow(false);
    return;
  }
  pendingFast = fastScrub;
  if (!rafPending) {
    rafPending = true;
    requestAnimationFrame(() => {
      rafPending = false;
      const useFast = pendingFast;
      renderNow(useFast);
      if (useFast) {
        clearTimeout(settleTimer);
        settleTimer = setTimeout(() => renderNow(false), 120);
      }
    });
  }
}

function renderNow(useFastScrub) {
  $('hudPipeline').textContent = describePipeline(state);
  if (!sharpImageData) return;

  const t0 = performance.now();
  if (useFastScrub && scrubImageData && scrubScale < sharpScale) {
    renderChannelShifter(scrubImageData, state, scrubScale, scrubOutBuffer);
    scrubOffCtx.putImageData(scrubOutBuffer, 0, 0);
    outputCtx.imageSmoothingEnabled = true;
    outputCtx.drawImage(scrubOffCanvas, 0, 0, outputCanvas.width, outputCanvas.height);
  } else {
    renderChannelShifter(sharpImageData, state, sharpScale, sharpOutBuffer);
    outputCtx.putImageData(sharpOutBuffer, 0, 0);
  }
  const ms = (performance.now() - t0).toFixed(1);

  $('hudFile').textContent = sourceFileName.toUpperCase();
  $('hudDims').textContent = `${fullSourceCanvas.width}×${fullSourceCanvas.height}`;
  $('hudTime').textContent = `${ms} MS`;
}

function renderFullResCanvas() {
  const w = fullSourceCanvas.width;
  const h = fullSourceCanvas.height;
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  const ctx = c.getContext('2d', { alpha: false });
  const srcCtx = fullSourceCanvas.getContext('2d', { willReadFrequently: true });
  const fullData = srcCtx.getImageData(0, 0, w, h);
  const out = renderChannelShifter(fullData, state, 1.0);
  ctx.putImageData(out, 0, 0);
  if (sharpImageData && scratchPool.size > sharpImageData.width * sharpImageData.height * 2) {
    scratchPool.release();
  }
  return c;
}

// ============================================================================
// Randomization
// ============================================================================

function rollChannelsIntoSliders() {
  const refW = fullSourceCanvas ? fullSourceCanvas.width : 1200;
  const refH = fullSourceCanvas ? fullSourceCanvas.height : 900;
  const rotC = state.rotate180Chance * 0.01;
  const invC = state.flipColorChance * 0.01;

  const makeOp = (shiftPct) => {
    const maxDx = Math.max(16, Math.round(refW * Math.max(0.05, shiftPct * 0.01)));
    const maxDy = Math.max(16, Math.round(refH * Math.max(0.05, shiftPct * 0.01)));
    let tr = 'none';
    if (rotC > 0 && Math.random() < rotC) {
      const r = Math.random();
      tr = r < 0.6 ? 'rotate180' : (r < 0.8 ? 'flipH' : 'flipV');
    }
    return {
      dx: Math.floor(Math.random() * (maxDx * 2 + 1)) - maxDx,
      dy: Math.floor(Math.random() * (maxDy * 2 + 1)) - maxDy,
      transform: tr,
      invert: invC > 0 && Math.random() < invC
    };
  };

  state.channels.r = makeOp(state.rgbShift);
  state.channels.g = makeOp(state.rgbShift);
  state.channels.b = makeOp(state.rgbShift);
  state.channels.c = makeOp(state.cmykShift);
  state.channels.m = makeOp(state.cmykShift);
  state.channels.y = makeOp(state.cmykShift);
  state.channels.k = makeOp(state.cmykShift);
  state.channels.r2 = makeOp(state.rgb2Shift);
  state.channels.g2 = makeOp(state.rgb2Shift);
  state.channels.b2 = makeOp(state.rgb2Shift);

  const j = Math.max(15, state.hueJitter);
  state.hueShift1 = Math.floor(Math.random() * (j * 2 + 1)) - j;
  state.hueShift2 = Math.floor(Math.random() * (j * 2 + 1)) - j;
  state.hueShift3 = Math.floor(Math.random() * (j * 2 + 1)) - j;

  state.manualChannels = true;
  syncUiFromState();
  scheduleRender(true, false);
}

function randomizeParamsOnly() {
  state.rgbPass = Math.random() < 0.9;
  state.cmykPass = Math.random() < 0.95;
  state.rgb2Pass = Math.random() < 0.75;
  state.rgbShift = 5 + Math.floor(Math.random() * 34);
  state.cmykShift = 5 + Math.floor(Math.random() * 34);
  state.rgb2Shift = 3 + Math.floor(Math.random() * 25);
  state.deleteBlack = Math.random() < 0.65;
  state.blackStrength = state.deleteBlack ? 0 : (25 + Math.floor(Math.random() * 100));
  state.rotate180Chance = Math.floor(Math.random() * 55);
  state.flipColorChance = Math.floor(Math.random() * 35);
  state.randomHue = Math.random() < 0.7;
  state.hueJitter = 15 + Math.floor(Math.random() * 125);
  state.hueShift1 = state.randomHue ? 0 : (Math.floor(Math.random() * 361) - 180);
  state.hueShift2 = state.randomHue ? 0 : (Math.floor(Math.random() * 361) - 180);
  state.hueShift3 = state.randomHue ? 0 : (Math.floor(Math.random() * 361) - 180);
  if (state.manualChannels) {
    rollChannelsIntoSliders();
  } else {
    syncUiFromState();
    scheduleRender(true, false);
  }
  showToast(`ROLLED PARAMS // SEED #${state.seed} KEPT`);
}

function rollSeedOnly() {
  state.seed = 1 + Math.floor(Math.random() * 5_000_000);
  syncUiFromState();
  scheduleRender(true, false);
  showToast(`ROLLED SEED #${state.seed}`);
}

function randomizeBoth() {
  state.seed = 1 + Math.floor(Math.random() * 5_000_000);
  randomizeParamsOnly();
  showToast(`ROLLED PARAMS + SEED #${state.seed}`);
}

// ============================================================================
// UI Builders & Sync
// ============================================================================

function fmtPx(v) {
  return `${v > 0 ? '+' : ''}${v}px`;
}

function armSliderSettle(el) {
  el.addEventListener('change', () => scheduleRender(true, false));
}

function buildManualChannelUI() {
  const maxX = Math.max(120, Math.round((fullSourceCanvas ? fullSourceCanvas.width : 1200) / 2));
  const maxY = Math.max(120, Math.round((fullSourceCanvas ? fullSourceCanvas.height : 900) / 2));

  const mountGroup = (containerId, defs) => {
    const host = $(containerId);
    host.innerHTML = '';
    for (const def of defs) {
      const op = state.channels[def.key];
      const card = document.createElement('div');
      card.className = 'ch-card';
      card.dataset.channelKey = def.key;
      card.innerHTML = `
        <div class="ch-top">
          <span class="ch-swatch" style="background:${def.color}"></span>
          <span class="ch-name">${def.name}</span>
          <select class="ch-select" data-prop="transform" aria-label="${def.name} transform">
            <option value="none">NONE</option>
            <option value="rotate180">180°</option>
            <option value="flipH">FLIP H</option>
            <option value="flipV">FLIP V</option>
          </select>
          <label class="ch-inv"><input type="checkbox" data-prop="invert" aria-label="Invert ${def.name}" />INV</label>
          <button type="button" class="ch-zero" aria-label="Reset ${def.name} to zero" title="Zero out ${def.name}">0</button>
        </div>
        <div class="ch-axis">
          <span>X</span>
          <input type="range" data-prop="dx" aria-label="${def.name} horizontal shift in pixels" min="${-maxX}" max="${maxX}" step="1" value="${op.dx}" />
          <output data-out="dx">${fmtPx(op.dx)}</output>
        </div>
        <div class="ch-axis">
          <span>Y</span>
          <input type="range" data-prop="dy" aria-label="${def.name} vertical shift in pixels" min="${-maxY}" max="${maxY}" step="1" value="${op.dy}" />
          <output data-out="dy">${fmtPx(op.dy)}</output>
        </div>
      `;

      const sel = card.querySelector('select[data-prop="transform"]');
      const inv = card.querySelector('input[data-prop="invert"]');
      const dxIn = card.querySelector('input[data-prop="dx"]');
      const dyIn = card.querySelector('input[data-prop="dy"]');
      const dxOut = card.querySelector('output[data-out="dx"]');
      const dyOut = card.querySelector('output[data-out="dy"]');
      const zeroBtn = card.querySelector('.ch-zero');

      sel.value = op.transform;
      inv.checked = op.invert;
      armSliderSettle(dxIn);
      armSliderSettle(dyIn);

      sel.addEventListener('change', () => {
        state.channels[def.key].transform = sel.value;
        scheduleRender(true, false);
      });
      inv.addEventListener('change', () => {
        state.channels[def.key].invert = inv.checked;
        scheduleRender(true, false);
      });
      dxIn.addEventListener('input', () => {
        const v = Number(dxIn.value);
        state.channels[def.key].dx = v;
        dxOut.textContent = fmtPx(v);
        scheduleRender(false, true);
      });
      dyIn.addEventListener('input', () => {
        const v = Number(dyIn.value);
        state.channels[def.key].dy = v;
        dyOut.textContent = fmtPx(v);
        scheduleRender(false, true);
      });
      dxIn.addEventListener('dblclick', () => {
        state.channels[def.key].dx = 0;
        dxIn.value = 0;
        dxOut.textContent = fmtPx(0);
        scheduleRender(true, false);
      });
      dyIn.addEventListener('dblclick', () => {
        state.channels[def.key].dy = 0;
        dyIn.value = 0;
        dyOut.textContent = fmtPx(0);
        scheduleRender(true, false);
      });
      zeroBtn.addEventListener('click', () => {
        state.channels[def.key] = { dx: 0, dy: 0, transform: 'none', invert: false };
        syncManualChannelValues();
        scheduleRender(true, false);
      });

      host.appendChild(card);
    }
  };

  mountGroup('manualRgbChannels', CHANNEL_DEFS.rgb);
  mountGroup('manualCmykChannels', CHANNEL_DEFS.cmyk);
  mountGroup('manualRgb2Channels', CHANNEL_DEFS.rgb2);
}

function syncManualChannelValues() {
  document.querySelectorAll('.ch-card').forEach((card) => {
    const key = card.dataset.channelKey;
    const op = state.channels[key];
    if (!op) return;
    card.querySelector('select[data-prop="transform"]').value = op.transform;
    card.querySelector('input[data-prop="invert"]').checked = op.invert;
    card.querySelector('input[data-prop="dx"]').value = op.dx;
    card.querySelector('input[data-prop="dy"]').value = op.dy;
    card.querySelector('output[data-out="dx"]').textContent = fmtPx(op.dx);
    card.querySelector('output[data-out="dy"]').textContent = fmtPx(op.dy);
    if (key === 'k') card.hidden = state.deleteBlack;
  });
}

function syncUiFromState() {
  document.querySelectorAll('.seg-btn').forEach((btn) => {
    const isManualBtn = btn.dataset.mode === 'manual';
    const active = isManualBtn === state.manualChannels;
    btn.classList.toggle('active', active);
    btn.setAttribute('aria-checked', String(active));
  });
  document.querySelectorAll('.auto-only').forEach((el) => { el.hidden = state.manualChannels; });
  document.querySelectorAll('.manual-only').forEach((el) => { el.hidden = !state.manualChannels; });
  $('btnRollIntoSliders').hidden = !state.manualChannels;

  $('seedInput').value = state.seed;
  $('rgbPass').checked = state.rgbPass;
  $('cmykPass').checked = state.cmykPass;
  $('rgb2Pass').checked = state.rgb2Pass;
  $('blockify').checked = state.blockify;

  $('cardRgb').classList.toggle('is-bypassed', !state.rgbPass);
  $('cardCmyk').classList.toggle('is-bypassed', !state.cmykPass);
  $('cardRgb2').classList.toggle('is-bypassed', !state.rgb2Pass);
  $('cardBlockify').classList.toggle('is-bypassed', !state.blockify);

  $('blockifyGrid').value = state.blockifyGrid;
  $('blockifyGridOut').textContent = `${state.blockifyGrid}×${state.blockifyGrid}`;
  $('blockifyChaos').value = state.blockifyChaos;
  $('blockifyChaosOut').textContent = `${state.blockifyChaos}%`;

  $('rgbShift').value = state.rgbShift; $('rgbShiftOut').textContent = `${state.rgbShift}%`;
  $('cmykShift').value = state.cmykShift; $('cmykShiftOut').textContent = `${state.cmykShift}%`;
  $('rgb2Shift').value = state.rgb2Shift; $('rgb2ShiftOut').textContent = `${state.rgb2Shift}%`;

  $('deleteBlack').checked = state.deleteBlack;
  $('blackStrengthRow').hidden = state.deleteBlack;
  $('blackStrength').value = state.blackStrength; $('blackStrengthOut').textContent = `${state.blackStrength}%`;

  $('rotate180Chance').value = state.rotate180Chance; $('rotate180ChanceOut').textContent = `${state.rotate180Chance}%`;
  $('flipColorChance').value = state.flipColorChance; $('flipColorChanceOut').textContent = `${state.flipColorChance}%`;
  $('randomHue').checked = state.randomHue;
  $('hueJitterRow').hidden = !state.randomHue;
  $('fixedHueRows').hidden = state.randomHue;
  $('hueJitter').value = state.hueJitter; $('hueJitterOut').textContent = `±${state.hueJitter}°`;

  ['1', '2', '3'].forEach((n) => {
    const val = state[`hueShift${n}`];
    $(`hueShift${n}`).value = val; $(`hueShift${n}Out`).textContent = `${val}°`;
    $(`hueShift${n}Manual`).value = val; $(`hueShift${n}ManualOut`).textContent = `${val}°`;
  });

  syncManualChannelValues();
}

function getFitScale() {
  const well = outputCanvas.closest('.canvas-well');
  if (!well || !outputCanvas.width || !outputCanvas.height) return 1;
  const cs = getComputedStyle(well);
  const padX = (parseFloat(cs.paddingLeft) || 0) + (parseFloat(cs.paddingRight) || 0) + 4;
  const padY = (parseFloat(cs.paddingTop) || 0) + (parseFloat(cs.paddingBottom) || 0) + 4;
  const availW = Math.max(1, well.clientWidth - padX);
  const availH = Math.max(1, well.clientHeight - padY);
  return Math.min(availW / outputCanvas.width, availH / outputCanvas.height);
}

function applyZoom() {
  if (!outputCanvas.width || !outputCanvas.height) return;
  if (zoomMode === 'fit') {
    const scale = getFitScale();
    outputCanvas.style.maxWidth = 'none';
    outputCanvas.style.maxHeight = 'none';
    outputCanvas.style.width = `${Math.max(1, Math.floor(outputCanvas.width * scale))}px`;
    outputCanvas.style.height = `${Math.max(1, Math.floor(outputCanvas.height * scale))}px`;
    $('btnZoomReset').textContent = 'FIT';
    $('btnZoomReset').title = `Fit to screen (${Math.round(scale * 100)}%)`;
  } else {
    outputCanvas.style.maxWidth = 'none';
    outputCanvas.style.maxHeight = 'none';
    outputCanvas.style.width = `${Math.round(outputCanvas.width * zoomMode)}px`;
    outputCanvas.style.height = `${Math.round(outputCanvas.height * zoomMode)}px`;
    $('btnZoomReset').textContent = `${Math.round(zoomMode * 100)}%`;
    $('btnZoomReset').title = 'Click to return to FIT';
  }
}

function initCanvasFitObserver() {
  const well = outputCanvas.closest('.canvas-well');
  if (!well || typeof ResizeObserver === 'undefined') return;
  const observer = new ResizeObserver(() => {
    if (zoomMode === 'fit' && fullSourceCanvas) applyZoom();
  });
  observer.observe(well);
}

// ============================================================================
// Clipboard & Export
// ============================================================================

async function pasteFromClipboard() {
  try {
    const items = await navigator.clipboard.read();
    for (const item of items) {
      const imgType = item.types.find((t) => t.startsWith('image/'));
      if (imgType) {
        const blob = await item.getType(imgType);
        loadImageFile(new File([blob], 'pasted.png', { type: imgType }));
        return;
      }
    }
    showToast('NO IMAGE ON CLIPBOARD');
  } catch {
    showToast('PRESS ⌘V / CTRL+V TO PASTE');
  }
}

function downloadCanvas(mime, ext) {
  if (!fullSourceCanvas) return;
  showToast(`RENDERING FULL-RES ${ext.toUpperCase()}...`);
  requestAnimationFrame(() => {
    setTimeout(() => {
      const full = renderFullResCanvas();
      const fw = full.width, fh = full.height;
      full.toBlob((blob) => {
        full.width = 0; full.height = 0;
        if (!blob) { showToast('EXPORT FAILED'); return; }
        const a = document.createElement('a');
        a.href = URL.createObjectURL(blob);
        a.download = `channel-shifter_s${state.seed}.${ext}`;
        a.click();
        setTimeout(() => URL.revokeObjectURL(a.href), 2000);
        showToast(`EXPORTED ${fw}×${fh} ${ext.toUpperCase()}`);
      }, mime, 0.95);
    }, 16);
  });
}

function copyOutputPng() {
  if (!fullSourceCanvas) return;
  showToast('RENDERING FULL-RES PNG...');
  requestAnimationFrame(() => {
    setTimeout(() => {
      const full = renderFullResCanvas();
      const fw = full.width, fh = full.height;
      full.toBlob(async (blob) => {
        full.width = 0; full.height = 0;
        if (!blob) { showToast('COPY FAILED'); return; }
        try {
          await navigator.clipboard.write([new ClipboardItem({ 'image/png': blob })]);
          showToast(`COPIED ${fw}×${fh} PNG`);
        } catch {
          showToast('CLIPBOARD REQUIRES HTTPS/LOCALHOST');
        }
      }, 'image/png');
    }, 16);
  });
}

// ============================================================================
// Init
// ============================================================================

function init() {
  syncThemeButton();
  initCanvasFitObserver();

  const grid = $('presetGrid');
  PRESETS.forEach((preset) => {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'preset-btn';
    btn.innerHTML = `<span class="preset-name">${preset.name}</span><span class="preset-desc">${preset.desc}</span>`;
    btn.addEventListener('click', () => {
      Object.assign(state, preset.patch);
      syncUiFromState();
      scheduleRender(true, false);
      showToast(`PRESET: ${preset.name}`);
    });
    grid.appendChild(btn);
  });

  $('btnTheme').addEventListener('click', toggleTheme);
  $('btnUpload').addEventListener('click', () => $('fileInput').click());
  $('emptyDropBtn').addEventListener('click', () => $('fileInput').click());
  $('fileInput').addEventListener('change', (e) => {
    if (e.target.files && e.target.files[0]) loadImageFile(e.target.files[0]);
    e.target.value = '';
  });

  $('btnPaste').addEventListener('click', pasteFromClipboard);
  $('mPaste').addEventListener('click', pasteFromClipboard);

  window.addEventListener('paste', (e) => {
    const item = Array.from(e.clipboardData?.items || []).find((i) => i.type.startsWith('image/'));
    if (item) {
      const file = item.getAsFile();
      if (file) loadImageFile(file);
    }
  });

  let dragDepth = 0;
  window.addEventListener('dragenter', (e) => {
    if (e.dataTransfer?.types?.includes('Files')) {
      dragDepth++;
      $('dropOverlay').hidden = false;
    }
  });
  window.addEventListener('dragleave', () => {
    dragDepth = Math.max(0, dragDepth - 1);
    if (dragDepth === 0) $('dropOverlay').hidden = true;
  });
  window.addEventListener('dragover', (e) => e.preventDefault());
  window.addEventListener('drop', (e) => {
    e.preventDefault();
    dragDepth = 0;
    $('dropOverlay').hidden = true;
    const file = e.dataTransfer?.files?.[0];
    if (file) loadImageFile(file);
  });

  $('btnRollSeed').addEventListener('click', rollSeedOnly);
  $('mRollSeed').addEventListener('click', rollSeedOnly);
  $('btnSeedInline').addEventListener('click', rollSeedOnly);
  $('btnRollParams').addEventListener('click', randomizeParamsOnly);
  $('mRollParams').addEventListener('click', randomizeParamsOnly);
  $('btnRollBoth').addEventListener('click', randomizeBoth);
  $('mRollBoth').addEventListener('click', randomizeBoth);

  $('btnRollIntoSliders').addEventListener('click', () => {
    rollChannelsIntoSliders();
    showToast('ROLLED OFFSETS INTO SLIDERS');
  });

  $('btnResetAll').addEventListener('click', () => {
    state = defaultState();
    syncUiFromState();
    scheduleRender(true, false);
    showToast('RESET ALL');
  });

  $('btnExpandPreview').addEventListener('click', () => {
    const expanded = $('workspace').classList.toggle('preview-expanded');
    $('btnExpandPreview').setAttribute('aria-pressed', String(expanded));
    $('btnExpandPreview').textContent = expanded ? 'MIN' : 'MAX';
    $('canvasStage').scrollTop = 0;
    $('canvasStage').scrollLeft = 0;
  });

  const mToggle = $('mToggleInspector');
  if (mToggle) {
    mToggle.addEventListener('click', () => {
      const open = $('workspace').classList.toggle('controls-open');
      mToggle.setAttribute('aria-expanded', String(open));
      mToggle.setAttribute('aria-pressed', String(open));
      mToggle.textContent = open ? '− LESS' : '+ MORE';
      if (!open) {
        $('workspace').classList.remove('preview-expanded');
        $('btnExpandPreview').setAttribute('aria-pressed', 'false');
        $('btnExpandPreview').textContent = 'MAX';
      }
    });
  }

  document.querySelectorAll('.seg-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      const nextManual = btn.dataset.mode === 'manual';
      if (state.manualChannels === nextManual) return;
      state.manualChannels = nextManual;
      syncUiFromState();
      scheduleRender(true, false);
    });
  });

  const bindRange = (id, key, defaultVal = 0) => {
    const el = $(id);
    armSliderSettle(el);
    el.addEventListener('input', (e) => {
      state[key] = Number(e.target.value);
      syncUiFromState();
      scheduleRender(false, true);
    });
    el.addEventListener('dblclick', () => {
      state[key] = defaultVal;
      syncUiFromState();
      scheduleRender(true, false);
    });
  };
  const bindCheck = (id, key) => {
    $(id).addEventListener('change', (e) => {
      state[key] = e.target.checked;
      syncUiFromState();
      scheduleRender(true, false);
    });
  };

  $('seedInput').addEventListener('change', (e) => {
    state.seed = Math.min(5_000_000, Math.max(1, Number(e.target.value) || 1));
    $('seedInput').value = state.seed;
    scheduleRender(true, false);
  });

  bindCheck('rgbPass', 'rgbPass');
  bindCheck('cmykPass', 'cmykPass');
  bindCheck('rgb2Pass', 'rgb2Pass');
  bindCheck('deleteBlack', 'deleteBlack');
  bindCheck('randomHue', 'randomHue');
  bindCheck('blockify', 'blockify');

  bindRange('blockifyGrid', 'blockifyGrid', 8);
  bindRange('blockifyChaos', 'blockifyChaos', 65);
  bindRange('rgbShift', 'rgbShift', 18);
  bindRange('cmykShift', 'cmykShift', 20);
  bindRange('rgb2Shift', 'rgb2Shift', 12);
  bindRange('blackStrength', 'blackStrength', 100);
  bindRange('rotate180Chance', 'rotate180Chance', 0);
  bindRange('flipColorChance', 'flipColorChance', 0);
  bindRange('hueJitter', 'hueJitter', 45);
  bindRange('hueShift1', 'hueShift1', 0);
  bindRange('hueShift2', 'hueShift2', 0);
  bindRange('hueShift3', 'hueShift3', 0);
  bindRange('hueShift1Manual', 'hueShift1', 0);
  bindRange('hueShift2Manual', 'hueShift2', 0);
  bindRange('hueShift3Manual', 'hueShift3', 0);

  $('btnZoomIn').addEventListener('click', () => {
    if (!fullSourceCanvas) return;
    const current = zoomMode === 'fit' ? getFitScale() : zoomMode;
    zoomMode = Math.min(4, (Math.floor(current * 4) + 1) / 4);
    applyZoom();
  });
  $('btnZoomOut').addEventListener('click', () => {
    if (!fullSourceCanvas) return;
    const current = zoomMode === 'fit' ? getFitScale() : zoomMode;
    zoomMode = Math.max(0.25, (Math.ceil(current * 4) - 1) / 4);
    applyZoom();
  });
  $('btnZoomReset').addEventListener('click', () => {
    zoomMode = 'fit';
    applyZoom();
  });

  $('btnDownloadPng').addEventListener('click', () => downloadCanvas('image/png', 'png'));
  $('btnDownloadJpg').addEventListener('click', () => downloadCanvas('image/jpeg', 'jpg'));
  $('mDownloadJpg').addEventListener('click', () => downloadCanvas('image/jpeg', 'jpg'));
  $('btnCopyImg').addEventListener('click', copyOutputPng);
  $('mCopyImg').addEventListener('click', copyOutputPng);

  // Auto Drift controls
  $('btnAutoMode').addEventListener('click', () => drift.toggle());
  $('driftPlayPause').addEventListener('click', () => drift.togglePause());
  $('driftNext').addEventListener('click', () => drift.next(false));
  $('driftPrev').addEventListener('click', () => drift.prev());
  $('driftLockSeed').addEventListener('click', () => {
    drift.shiftSeed = !drift.shiftSeed;
    drift._syncUi();
    if (drift.shiftSeed) drift._scheduleNext();
    showToast(drift.shiftSeed ? 'DRIFT: SEED ON' : 'DRIFT: SEED LOCKED');
  });
  $('driftLockParams').addEventListener('click', () => {
    drift.shiftParams = !drift.shiftParams;
    drift._syncUi();
    if (drift.shiftParams) drift._scheduleNext();
    showToast(drift.shiftParams ? 'DRIFT: PARAMS ON' : 'DRIFT: PARAMS LOCKED');
  });
  $('driftHold').addEventListener('input', (e) => {
    const val = Number(e.target.value);
    drift.holdDuration = val;
    $('driftHoldOut').textContent = `${val.toFixed(1)}s`;
    if (drift.active && !drift.isTransitioning) {
      if (drift._holdTimer !== null) { clearTimeout(drift._holdTimer); drift._holdTimer = null; }
      drift._scheduleNext();
    }
  });
  $('driftFitFill').addEventListener('click', () => drift.toggleFitMode());
  $('driftToggleControls').addEventListener('click', () => drift.toggleControls());
  $('driftFullscreen').addEventListener('click', () => drift.toggleFullscreen());
  $('driftExitFullscreen').addEventListener('click', () => drift.setFullscreen(false));
  document.addEventListener('fullscreenchange', () => {
    if (!document.fullscreenElement && drift.isFullscreen) {
      drift.isFullscreen = false;
      drift.controlsHidden = false;
      drift._syncUi();
      if (zoomMode === 'fit' && fullSourceCanvas) requestAnimationFrame(() => applyZoom());
    }
  });
  $('driftFade').addEventListener('input', (e) => {
    const val = Number(e.target.value);
    drift.fadeDuration = val;
    $('driftFadeOut').textContent = val <= 0.05 ? 'CUT' : `${val.toFixed(1)}s`;
  });

  window.addEventListener('keydown', (e) => {
    if (e.target.tagName === 'INPUT' || e.target.tagName === 'SELECT') return;
    if (e.metaKey || e.ctrlKey || e.altKey) return;
    const key = e.key.toLowerCase();
    if (key === 'a') {
      drift.toggle();
    } else if (drift.active && key === 'f') {
      e.preventDefault();
      drift.toggleFullscreen();
    } else if (drift.active && drift.isFullscreen && key === 'h') {
      e.preventDefault();
      drift.toggleControls();
    } else if (drift.active && drift.isFullscreen && e.key === 'Escape') {
      e.preventDefault();
      drift.setFullscreen(false);
    } else if (drift.active && e.key === ' ') {
      e.preventDefault();
      drift.togglePause();
    } else if (drift.active && e.key === 'ArrowRight') {
      e.preventDefault();
      drift.next(false);
    } else if (drift.active && e.key === 'ArrowLeft') {
      e.preventDefault();
      drift.prev();
    } else if (key === 'r') {
      rollSeedOnly();
    } else if (key === 'p') {
      randomizeParamsOnly();
    } else if (key === 'b') {
      randomizeBoth();
    }
  });

  buildManualChannelUI();
  syncImageReadyButtons();
  syncUiFromState();
  renderNow(false);
}

init();
