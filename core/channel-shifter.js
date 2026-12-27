'use strict';

// ============================================================================
// CHANNEL SHIFTER CORE — Zero-Dependency Shared Pixel Kernel (Node + Browser)
// Used directly by both cli/engine.js and web/js/app.js + web/js/drift.js.
// ============================================================================

(function (root, factory) {
  const api = factory();
  if (typeof module === 'object' && module.exports) {
    module.exports = api;
  }
  if (root) {
    root.ChannelShifterCore = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  function createRng(seed) {
    let s = (seed >>> 0) || 1;
    const next = () => {
      s |= 0;
      s = (s + 0x6d2b79f5) | 0;
      let t = Math.imul(s ^ (s >>> 15), 1 | s);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
    return {
      next,
      int(min, max) {
        if (max <= min) return min;
        return min + Math.floor(next() * (max - min + 1));
      },
      float(min, max) {
        return min + next() * (max - min);
      },
      chance(p) {
        return next() < p;
      },
      pick(arr) {
        return arr[Math.floor(next() * arr.length)];
      },
      shuffle(arr) {
        const out = arr.slice();
        for (let i = out.length - 1; i > 0; i--) {
          const j = Math.floor(next() * (i + 1));
          const tmp = out[i];
          out[i] = out[j];
          out[j] = tmp;
        }
        return out;
      }
    };
  }

  // Precomputed 255 / maxC lookup table (eliminates divisions in RGB -> CMYK)
  const INV_MAX_LUT = new Float32Array(256);
  for (let i = 1; i < 256; i++) INV_MAX_LUT[i] = 255 / i;
  const INV_255 = 1 / 255;

  // Reusable scratch pool to eliminate per-frame typed-array GC churn
  const scratchPool = {
    size: 0,
    p0: null, p1: null, p2: null, p3: null,
    d0: null, d1: null, d2: null, d3: null,
    ensure(count) {
      if (this.size >= count) return;
      this.size = count;
      this.p0 = new Uint8Array(count);
      this.p1 = new Uint8Array(count);
      this.p2 = new Uint8Array(count);
      this.p3 = new Uint8Array(count);
      this.d0 = new Uint8Array(count);
      this.d1 = new Uint8Array(count);
      this.d2 = new Uint8Array(count);
      this.d3 = new Uint8Array(count);
    },
    release() {
      this.size = 0;
      this.p0 = this.p1 = this.p2 = this.p3 = null;
      this.d0 = this.d1 = this.d2 = this.d3 = null;
    }
  };

  // W3C orthonormal 3x3 luminance-preserving Hue Rotation Matrix
  function applyHueShift(buf, count, deg) {
    const shift = ((deg % 360) + 360) % 360;
    if (shift < 0.5 || shift > 359.5) return;
    const rad = shift * 0.017453292519943295;
    const cos = Math.cos(rad);
    const sin = Math.sin(rad);

    const m00 = 0.213 + 0.787 * cos - 0.213 * sin;
    const m01 = 0.715 - 0.715 * cos - 0.715 * sin;
    const m02 = 0.072 - 0.072 * cos + 0.928 * sin;

    const m10 = 0.213 - 0.213 * cos + 0.143 * sin;
    const m11 = 0.715 + 0.285 * cos + 0.140 * sin;
    const m12 = 0.072 - 0.072 * cos - 0.283 * sin;

    const m20 = 0.213 - 0.213 * cos - 0.787 * sin;
    const m21 = 0.715 - 0.715 * cos + 0.715 * sin;
    const m22 = 0.072 + 0.928 * cos + 0.072 * sin;

    const len = count * 4;
    for (let i = 0; i < len; i += 4) {
      const r = buf[i];
      const g = buf[i + 1];
      const b = buf[i + 2];
      const nr = r * m00 + g * m01 + b * m02;
      const ng = r * m10 + g * m11 + b * m12;
      const nb = r * m20 + g * m21 + b * m22;
      buf[i] = nr <= 0 ? 0 : nr >= 255 ? 255 : (nr + 0.5) | 0;
      buf[i + 1] = ng <= 0 ? 0 : ng >= 255 ? 255 : (ng + 0.5) | 0;
      buf[i + 2] = nb <= 0 ? 0 : nb >= 255 ? 255 : (nb + 0.5) | 0;
    }
  }

  // Modulo-free, branch-hoisted wrap-around plane transform
  function transformPlaneU8(src, dst, w, h, dx, dy, mode, invert) {
    const shiftX = ((dx % w) + w) % w;
    const shiftY = ((dy % h) + h) % h;
    const flipH = (mode === 1 || mode === 2);
    const flipV = (mode === 1 || mode === 3);

    if (!flipH && !invert) {
      if (shiftX === 0) {
        for (let y = 0; y < h; y++) {
          let sy = y - shiftY;
          if (sy < 0) sy += h;
          if (flipV) sy = h - 1 - sy;
          const sOff = sy * w;
          dst.set(src.subarray(sOff, sOff + w), y * w);
        }
      } else {
        const rightLen = w - shiftX;
        for (let y = 0; y < h; y++) {
          let sy = y - shiftY;
          if (sy < 0) sy += h;
          if (flipV) sy = h - 1 - sy;
          const sOff = sy * w;
          const dOff = y * w;
          dst.set(src.subarray(sOff + rightLen, sOff + w), dOff);
          dst.set(src.subarray(sOff, sOff + rightLen), dOff + shiftX);
        }
      }
      return;
    }

    const rightLen = w - shiftX;
    if (!flipH && invert) {
      for (let y = 0; y < h; y++) {
        let sy = y - shiftY;
        if (sy < 0) sy += h;
        if (flipV) sy = h - 1 - sy;
        const sOff = sy * w;
        const dOff = y * w;
        for (let x = 0; x < shiftX; x++) {
          dst[dOff + x] = 255 - src[sOff + rightLen + x];
        }
        for (let x = 0; x < rightLen; x++) {
          dst[dOff + shiftX + x] = 255 - src[sOff + x];
        }
      }
      return;
    }

    if (!invert) {
      for (let y = 0; y < h; y++) {
        let sy = y - shiftY;
        if (sy < 0) sy += h;
        if (flipV) sy = h - 1 - sy;
        const sOff = sy * w;
        const dOff = y * w;
        for (let x = 0; x < shiftX; x++) {
          dst[dOff + x] = src[sOff + shiftX - 1 - x];
        }
        const base = sOff + w - 1;
        for (let k = 0; k < rightLen; k++) {
          dst[dOff + shiftX + k] = src[base - k];
        }
      }
    } else {
      for (let y = 0; y < h; y++) {
        let sy = y - shiftY;
        if (sy < 0) sy += h;
        if (flipV) sy = h - 1 - sy;
        const sOff = sy * w;
        const dOff = y * w;
        for (let x = 0; x < shiftX; x++) {
          dst[dOff + x] = 255 - src[sOff + shiftX - 1 - x];
        }
        const base = sOff + w - 1;
        for (let k = 0; k < rightLen; k++) {
          dst[dOff + shiftX + k] = 255 - src[base - k];
        }
      }
    }
  }

  function transformModeInt(name) {
    if (name === 'rotate180') return 1;
    if (name === 'flipH') return 2;
    if (name === 'flipV') return 3;
    return 0;
  }

  function pickAutoTransform(rng, rotChance, flipColorChance) {
    let mode = 0;
    if (rotChance > 0 && rng.chance(rotChance)) {
      const r = rng.next();
      mode = r < 0.6 ? 1 : (r < 0.8 ? 2 : 3);
    }
    return { mode, invert: flipColorChance > 0 && rng.chance(flipColorChance) };
  }

  const BLOCKIFY_PERMS = [
    [0, 1, 2], [0, 2, 1], [1, 0, 2],
    [1, 2, 0], [2, 0, 1], [2, 1, 0]
  ];

  function applyBlockify(out, w, h, grid, chaos, rng) {
    const n = Math.max(2, grid | 0);
    if (chaos <= 0.001) return;
    const total = n * n;
    const map = new Int32Array(total);
    for (let i = 0; i < total; i++) map[i] = i;
    for (let i = 0; i < total; i++) {
      if (rng.chance(chaos)) {
        const j = rng.int(0, total - 1);
        const tmp = map[i];
        map[i] = map[j];
        map[j] = tmp;
      }
    }

    const src = new Uint8ClampedArray(out);
    for (let r = 0; r < n; r++) {
      const y0 = Math.floor((r * h) / n);
      const y1 = r === n - 1 ? h : Math.floor(((r + 1) * h) / n);
      const tileH = y1 - y0;

      for (let c = 0; c < n; c++) {
        const x0 = Math.floor((c * w) / n);
        const x1 = c === n - 1 ? w : Math.floor(((c + 1) * w) / n);
        const tileW = x1 - x0;

        const srcIdx = map[r * n + c];
        const sr = Math.floor(srcIdx / n);
        const sc = srcIdx % n;
        const sy0 = Math.floor((sr * h) / n);
        const sx0 = Math.floor((sc * w) / n);

        const flipH = rng.chance(chaos * 0.45);
        const flipV = rng.chance(chaos * 0.30);
        const perm = rng.chance(chaos * 0.45) ? BLOCKIFY_PERMS[rng.int(0, 5)] : BLOCKIFY_PERMS[0];
        const p0 = perm[0], p1 = perm[1], p2 = perm[2];

        for (let ty = 0; ty < tileH; ty++) {
          const dy = y0 + ty;
          const sy = Math.min(h - 1, sy0 + (flipV ? (tileH - 1 - ty) : ty));
          const srcRow = sy * w;
          const dstRow = dy * w;
          for (let tx = 0; tx < tileW; tx++) {
            const dx = x0 + tx;
            const sx = Math.min(w - 1, sx0 + (flipH ? (tileW - 1 - tx) : tx));
            const si = (srcRow + sx) * 4;
            const di = (dstRow + dx) * 4;
            out[di] = src[si + p0];
            out[di + 1] = src[si + p1];
            out[di + 2] = src[si + p2];
            out[di + 3] = 255;
          }
        }
      }
    }
  }

  function renderChannelShifter(srcImageData, state, coordScale, reuseOutImageData = null) {
    const w = srcImageData.width;
    const h = srcImageData.height;
    const count = w * h;
    scratchPool.ensure(count);

    const outImg = (reuseOutImageData && reuseOutImageData.width === w && reuseOutImageData.height === h)
      ? reuseOutImageData
      : new ImageData(w, h);
    const out = outImg.data;
    out.set(srcImageData.data);

    if (state.blockify) {
      applyBlockify(out, w, h, state.blockifyGrid, state.blockifyChaos * 0.01, createRng((state.seed ^ 0x9e3779b9) >>> 0));
    }

    const rng = createRng(state.seed);
    const manual = state.manualChannels;
    const rotChance = state.rotate180Chance * 0.01;
    const flipChance = state.flipColorChance * 0.01;
    const blackMult = state.deleteBlack ? 0 : state.blackStrength * 0.01;
    const useAutoHue = !manual && state.randomHue;
    const h1 = state.hueShift1 + (useAutoHue ? rng.float(-state.hueJitter, state.hueJitter) : 0);
    const h2 = state.hueShift2 + (useAutoHue ? rng.float(-state.hueJitter, state.hueJitter) : 0);
    const h3 = state.hueShift3 + (useAutoHue ? rng.float(-state.hueJitter, state.hueJitter) : 0);

    const sc = (px) => Math.round(px * coordScale);
    const { p0, p1, p2, p3, d0, d1, d2, d3 } = scratchPool;

    const runRgbStage = (shiftPct, keys) => {
      const maxDx = Math.round(w * (shiftPct * 0.01));
      const maxDy = Math.round(h * (shiftPct * 0.01));
      for (let i = 0, p = 0; i < count; i++, p += 4) {
        p0[i] = out[p];
        p1[i] = out[p + 1];
        p2[i] = out[p + 2];
      }
      if (manual) {
        const a = state.channels[keys[0]];
        const b = state.channels[keys[1]];
        const c = state.channels[keys[2]];
        transformPlaneU8(p0, d0, w, h, sc(a.dx), sc(a.dy), transformModeInt(a.transform), a.invert);
        transformPlaneU8(p1, d1, w, h, sc(b.dx), sc(b.dy), transformModeInt(b.transform), b.invert);
        transformPlaneU8(p2, d2, w, h, sc(c.dx), sc(c.dy), transformModeInt(c.transform), c.invert);
      } else {
        const tR = pickAutoTransform(rng, rotChance, flipChance);
        const tG = pickAutoTransform(rng, rotChance, flipChance);
        const tB = pickAutoTransform(rng, rotChance, flipChance);
        transformPlaneU8(p0, d0, w, h, rng.int(-maxDx, maxDx), rng.int(-maxDy, maxDy), tR.mode, tR.invert);
        transformPlaneU8(p1, d1, w, h, rng.int(-maxDx, maxDx), rng.int(-maxDy, maxDy), tG.mode, tG.invert);
        transformPlaneU8(p2, d2, w, h, rng.int(-maxDx, maxDx), rng.int(-maxDy, maxDy), tB.mode, tB.invert);
      }
      for (let i = 0, p = 0; i < count; i++, p += 4) {
        out[p] = d0[i];
        out[p + 1] = d1[i];
        out[p + 2] = d2[i];
        out[p + 3] = 255;
      }
    };

    if (state.rgbPass) {
      runRgbStage(state.rgbShift, ['r', 'g', 'b']);
      applyHueShift(out, count, h1);
    }

    if (state.cmykPass) {
      const maxDx = Math.round(w * (state.cmykShift * 0.01));
      const maxDy = Math.round(h * (state.cmykShift * 0.01));
      const keepK = blackMult > 0.001;

      for (let i = 0, p = 0; i < count; i++, p += 4) {
        const r = out[p];
        const g = out[p + 1];
        const b = out[p + 2];
        const maxC = r > g ? (r > b ? r : b) : (g > b ? g : b);
        p3[i] = 255 - maxC;
        if (maxC === 0) {
          p0[i] = 0; p1[i] = 0; p2[i] = 0;
        } else {
          const inv = INV_MAX_LUT[maxC];
          p0[i] = ((maxC - r) * inv + 0.5) | 0;
          p1[i] = ((maxC - g) * inv + 0.5) | 0;
          p2[i] = ((maxC - b) * inv + 0.5) | 0;
        }
      }

      if (manual) {
        const chC = state.channels.c;
        const chM = state.channels.m;
        const chY = state.channels.y;
        const chK = state.channels.k;
        transformPlaneU8(p0, d0, w, h, sc(chC.dx), sc(chC.dy), transformModeInt(chC.transform), chC.invert);
        transformPlaneU8(p1, d1, w, h, sc(chM.dx), sc(chM.dy), transformModeInt(chM.transform), chM.invert);
        transformPlaneU8(p2, d2, w, h, sc(chY.dx), sc(chY.dy), transformModeInt(chY.transform), chY.invert);
        if (keepK) {
          transformPlaneU8(p3, d3, w, h, sc(chK.dx), sc(chK.dy), transformModeInt(chK.transform), chK.invert);
        }
      } else {
        const tC = pickAutoTransform(rng, rotChance, flipChance);
        const tM = pickAutoTransform(rng, rotChance, flipChance);
        const tY = pickAutoTransform(rng, rotChance, flipChance);
        const tK = pickAutoTransform(rng, rotChance, flipChance);
        transformPlaneU8(p0, d0, w, h, rng.int(-maxDx, maxDx), rng.int(-maxDy, maxDy), tC.mode, tC.invert);
        transformPlaneU8(p1, d1, w, h, rng.int(-maxDx, maxDx), rng.int(-maxDy, maxDy), tM.mode, tM.invert);
        transformPlaneU8(p2, d2, w, h, rng.int(-maxDx, maxDx), rng.int(-maxDy, maxDy), tY.mode, tY.invert);
        if (keepK) {
          transformPlaneU8(p3, d3, w, h, rng.int(-maxDx, maxDx), rng.int(-maxDy, maxDy), tK.mode, tK.invert);
        }
      }

      if (!keepK) {
        for (let i = 0, p = 0; i < count; i++, p += 4) {
          out[p] = 255 - d0[i];
          out[p + 1] = 255 - d1[i];
          out[p + 2] = 255 - d2[i];
          out[p + 3] = 255;
        }
      } else {
        for (let i = 0, p = 0; i < count; i++, p += 4) {
          let kv = (d3[i] * blackMult + 0.5) | 0;
          if (kv > 255) kv = 255;
          const omk = (255 - kv) * INV_255;
          out[p] = ((255 - d0[i]) * omk + 0.5) | 0;
          out[p + 1] = ((255 - d1[i]) * omk + 0.5) | 0;
          out[p + 2] = ((255 - d2[i]) * omk + 0.5) | 0;
          out[p + 3] = 255;
        }
      }
      applyHueShift(out, count, h2);
    }

    if (state.rgb2Pass) {
      runRgbStage(state.rgb2Shift, ['r2', 'g2', 'b2']);
      applyHueShift(out, count, h3);
    }

    return outImg;
  }

  return {
    createRng,
    scratchPool,
    applyHueShift,
    transformPlaneU8,
    transformModeInt,
    pickAutoTransform,
    applyBlockify,
    renderChannelShifter
  };
});
