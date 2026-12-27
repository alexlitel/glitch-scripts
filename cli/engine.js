'use strict';

// Unified zero-dependency pixel buffer glitch & generative art engine.
// Operates directly on flat RGBA Uint8Array/Buffer frames ({ width, height, data }).
// Shares core Channel Shifter primitives with the web app via ../core/channel-shifter.js.

const { createRng, applyHueShift, transformPlaneU8 } = require('../core/channel-shifter');

function clampByte(v) {
	return v < 0 ? 0 : v > 255 ? 255 : v | 0;
}

function hsvToRgb(h, s, v) {
	const c = v * s;
	const hh = ((h % 360) + 360) % 360 / 60;
	const x = c * (1 - Math.abs((hh % 2) - 1));
	let r = 0, g = 0, b = 0;
	if (hh < 1) { r = c; g = x; }
	else if (hh < 2) { r = x; g = c; }
	else if (hh < 3) { g = c; b = x; }
	else if (hh < 4) { g = x; b = c; }
	else if (hh < 5) { r = x; b = c; }
	else { r = c; b = x; }
	const m = v - c;
	return [
		clampByte(Math.round((r + m) * 255)),
		clampByte(Math.round((g + m) * 255)),
		clampByte(Math.round((b + m) * 255))
	];
}

function generateColor(rng, palette = 'random', brightnessBoost = false) {
	let r, g, b;
	switch (palette) {
	case 'neon':
		[r, g, b] = hsvToRgb(rng.float(0, 360), rng.float(0.85, 1.0), rng.float(0.85, 1.0));
		break;
	case 'pastel':
		[r, g, b] = hsvToRgb(rng.float(0, 360), rng.float(0.25, 0.5), rng.float(0.82, 0.98));
		break;
	case 'warm':
		[r, g, b] = hsvToRgb(rng.float(-30, 65), rng.float(0.65, 1.0), rng.float(0.55, 1.0));
		break;
	case 'cool':
		[r, g, b] = hsvToRgb(rng.float(165, 275), rng.float(0.6, 1.0), rng.float(0.45, 1.0));
		break;
	case 'cyber': {
		const stops = [
			[0, 255, 255], [255, 0, 128], [255, 20, 40],
			[160, 255, 0], [90, 0, 255], [255, 255, 255], [15, 15, 25]
		];
		const base = rng.pick(stops);
		r = clampByte(base[0] + rng.int(-20, 20));
		g = clampByte(base[1] + rng.int(-20, 20));
		b = clampByte(base[2] + rng.int(-20, 20));
		break;
	}
	case 'mono': {
		const l = rng.int(0, 255);
		r = l; g = l; b = l;
		break;
	}
	default:
		r = rng.int(0, 255);
		g = rng.int(0, 255);
		b = rng.int(0, 255);
		break;
	}

	if (brightnessBoost) {
		const col = [r, g, b];
		const avg = (r + g + b) / 3;
		const minVal = Math.min(r, g, b);
		const maxVal = Math.max(r, g, b);
		const minIdx = col.indexOf(minVal);
		if (avg < 130) {
			col[minIdx] = 180 + rng.int(0, 40);
		}
		if (maxVal - minVal < 25) {
			col[minIdx] = rng.int(0, Math.max(1, 255 - minVal));
		}
		return col;
	}
	return [r, g, b];
}

function createImage(width, height) {
	return {
		width,
		height,
		data: Buffer.alloc(width * height * 4)
	};
}

function cloneImage(img) {
	return {
		width: img.width,
		height: img.height,
		data: Buffer.from(img.data)
	};
}

function resizeCover(img, targetW, targetH) {
	if (img.width === targetW && img.height === targetH) return img;
	const out = createImage(targetW, targetH);
	const scale = Math.max(targetW / img.width, targetH / img.height);
	const scaledW = img.width * scale;
	const scaledH = img.height * scale;
	const offsetX = (scaledW - targetW) / 2;
	const offsetY = (scaledH - targetH) / 2;

	for (let y = 0; y < targetH; y++) {
		const sy = Math.min(img.height - 1, Math.max(0, Math.floor((y + offsetY) / scale)));
		const dstRow = y * targetW * 4;
		const srcRow = sy * img.width * 4;
		for (let x = 0; x < targetW; x++) {
			const sx = Math.min(img.width - 1, Math.max(0, Math.floor((x + offsetX) / scale)));
			const di = dstRow + x * 4;
			const si = srcRow + sx * 4;
			out.data[di] = img.data[si];
			out.data[di + 1] = img.data[si + 1];
			out.data[di + 2] = img.data[si + 2];
			out.data[di + 3] = 255;
		}
	}
	return out;
}

function transposeImage(img) {
	const out = createImage(img.height, img.width);
	const w = img.width;
	const h = img.height;
	const src = img.data;
	const dst = out.data;
	for (let y = 0; y < h; y++) {
		for (let x = 0; x < w; x++) {
			const si = (y * w + x) * 4;
			const di = (x * h + y) * 4;
			dst[di] = src[si];
			dst[di + 1] = src[si + 1];
			dst[di + 2] = src[si + 2];
			dst[di + 3] = src[si + 3];
		}
	}
	return out;
}

function blendChannel(a, b, mode) {
	switch (mode) {
	case 'multiply': return (a * b) / 255;
	case 'screen': return 255 - ((255 - a) * (255 - b)) / 255;
	case 'overlay': return a < 128 ? (2 * a * b) / 255 : 255 - (2 * (255 - a) * (255 - b)) / 255;
	case 'difference': return Math.abs(a - b);
	case 'exclusion': return a + b - (2 * a * b) / 255;
	case 'lighten': return a > b ? a : b;
	case 'darken': return a < b ? a : b;
	default: return b;
	}
}

function blendImages(base, top, opacity = 1, mode = 'normal') {
	if (!base) return top;
	const fitted = resizeCover(top, base.width, base.height);
	if (opacity >= 0.999 && mode === 'normal') return fitted;
	const out = createImage(base.width, base.height);
	const a = base.data;
	const b = fitted.data;
	const d = out.data;
	const inv = 1 - opacity;
	for (let i = 0; i < d.length; i += 4) {
		const br = blendChannel(a[i], b[i], mode);
		const bg = blendChannel(a[i + 1], b[i + 1], mode);
		const bb = blendChannel(a[i + 2], b[i + 2], mode);
		d[i] = clampByte(a[i] * inv + br * opacity);
		d[i + 1] = clampByte(a[i + 1] * inv + bg * opacity);
		d[i + 2] = clampByte(a[i + 2] * inv + bb * opacity);
		d[i + 3] = 255;
	}
	return out;
}

// ============================================================================
// 1. GENIMAGE — Color Grid & Gradient Bands (Improved from image-generate.js)
// ============================================================================
function effectGenImage(input, opts = {}, rng) {
	const width = Number(opts.width) || Number(opts.size) || (input ? input.width : 1200);
	const height = Number(opts.height) || Number(opts.size) || (input ? input.height : 1200);
	const count = Math.max(1, Number(opts.bands ?? opts.count ?? 20));
	const maxDiv = Math.max(1, Number(opts.maxColumns ?? opts.div ?? 25));
	const gradientStep = Number(opts.gradientStep ?? 1);
	const brightnessBoost = Boolean(opts.brightness ?? opts.brightnessBoost ?? false);
	const scanlines = Boolean(opts.scanlines ?? false);
	const palette = opts.palette || 'random';

	const out = createImage(width, height);
	const data = out.data;

	if (scanlines) {
		// Fixed shared-array bug from original image-generate.js scanlines mode
		const rows = Array.from({ length: count }, () => new Array(maxDiv));
		for (let colIdx = 0; colIdx < maxDiv; colIdx++) {
			for (let rowIdx = 0; rowIdx < count; rowIdx++) {
				if (colIdx === 0 || rowIdx % 2 === 0 || colIdx % 5 === 0 || colIdx % 8 === 0) {
					rows[rowIdx][colIdx] = generateColor(rng, palette, brightnessBoost);
				} else {
					rows[rowIdx][colIdx] = rowIdx > 0 ? rows[rowIdx - 1][colIdx] : rows[rowIdx][colIdx - 1];
				}
			}
		}

		const baseOrder = Array.from({ length: maxDiv }, (_, idx) => idx);
		let order = rng.shuffle(baseOrder);
		let val = 0;
		let solidMode = false;
		let solidColor = generateColor(rng, palette, brightnessBoost);
		const bandSwitch = Math.max(1, Math.floor(height / 50));
		const shuffleSwitch = Math.max(1, Math.floor(height / 4));
		const solidSwitch = Math.max(1, Math.floor(height / 100));

		for (let y = 0; y < height; y++) {
			if (y > 0 && y % bandSwitch === 0) {
				val = (val + 1) % rows.length;
			}
			if (y % shuffleSwitch === 0) {
				order = rng.shuffle(baseOrder);
			}
			if (y % solidSwitch === 0) {
				solidMode = !solidMode;
				if (solidMode) solidColor = generateColor(rng, palette, brightnessBoost);
			} else if (rng.chance(0.03)) {
				solidMode = !solidMode;
			}

			const paletteRow = rows[val];
			const rowOffset = y * width * 4;
			for (let x = 0; x < width; x++) {
				const cell = Math.min(maxDiv - 1, Math.floor((x * maxDiv) / width));
				const c = solidMode ? solidColor : paletteRow[order[cell]];
				const i = rowOffset + x * 4;
				data[i] = c[0];
				data[i + 1] = c[1];
				data[i + 2] = c[2];
				data[i + 3] = 255;
			}
		}
		return out;
	}

	// Gradient-block grid mode (30-50x faster direct byte-buffer fill)
	const bandHeight = height / count;
	for (let b = 0; b < count; b++) {
		const yStart = Math.floor(b * bandHeight);
		const yEnd = b === count - 1 ? height : Math.floor((b + 1) * bandHeight);
		const divCount = Math.max(1, rng.int(1, maxDiv));
		const colors = [];
		const rules = [];
		for (let c = 0; c < divCount; c++) {
			colors.push(generateColor(rng, palette, brightnessBoost));
			rules.push([0, 1, 2].map(() => {
				const n = rng.next();
				if (n > 0.7) return gradientStep;
				if (n < 0.15) return -gradientStep;
				return 0;
			}));
		}

		for (let y = yStart; y < yEnd; y++) {
			const dy = y - yStart;
			const rowOffset = y * width * 4;
			for (let c = 0; c < divCount; c++) {
				const xStart = Math.floor((c * width) / divCount);
				const xEnd = c === divCount - 1 ? width : Math.floor(((c + 1) * width) / divCount);
				const r = clampByte(colors[c][0] + rules[c][0] * dy);
				const g = clampByte(colors[c][1] + rules[c][1] * dy);
				const bl = clampByte(colors[c][2] + rules[c][2] * dy);
				for (let x = xStart; x < xEnd; x++) {
					const i = rowOffset + x * 4;
					data[i] = r;
					data[i + 1] = g;
					data[i + 2] = bl;
					data[i + 3] = 255;
				}
			}
		}
	}
	return out;
}

// ============================================================================
// 2. GENIMAGE2 — Chromatic Static Strata (Improved from image-generate_2.js)
// ============================================================================
function effectChromaticStatic(input, opts = {}, rng) {
	const width = Number(opts.width) || Number(opts.size) || (input ? input.width : 1200);
	const height = Number(opts.height) || Number(opts.size) || (input ? input.height : 1200);
	const stripeHeight = Math.max(1, Number(opts.stripeHeight ?? 1));
	const vertical = Boolean(opts.vertical ?? false);
	const colorDrift = Math.max(0, Math.min(1, Number(opts.colorDrift ?? 0)));
	const splitShift = Boolean(opts.splitShift ?? false);
	const palette = opts.palette || 'random';

	const out = createImage(width, height);
	const data = out.data;

	const primaryLen = vertical ? width : height;
	const secondaryLen = vertical ? height : width;
	const halfSec = Math.floor(secondaryLen / 2);

	let prevA = generateColor(rng, palette, false);
	let prevB = generateColor(rng, palette, false);

	for (let p = 0; p < primaryLen; p += stripeHeight) {
		let colA, colB;
		if (colorDrift > 0) {
			const delta = Math.round((1 - colorDrift) * 200 + 12);
			colA = prevA.map((ch) => clampByte(ch + rng.int(-delta, delta)));
			colB = splitShift ? prevB.map((ch) => clampByte(ch + rng.int(-delta, delta))) : colA;
		} else {
			colA = generateColor(rng, palette, false);
			colB = splitShift ? generateColor(rng, palette, false) : colA;
		}
		prevA = colA;
		prevB = colB;

		const pEnd = Math.min(primaryLen, p + stripeHeight);
		for (let pp = p; pp < pEnd; pp++) {
			for (let s = 0; s < secondaryLen; s++) {
				const c = (splitShift && s >= halfSec) ? colB : colA;
				const x = vertical ? pp : s;
				const y = vertical ? s : pp;
				const i = (y * width + x) * 4;
				data[i] = c[0];
				data[i + 1] = c[1];
				data[i + 2] = c[2];
				data[i + 3] = 255;
			}
		}
	}
	return out;
}

// ============================================================================
// 3. RANDOMLINES — Random Scanlines (Improved from random-lines.js)
// ============================================================================
function effectRandomLines(input, opts = {}, rng) {
	if (!input) throw new Error('randomlines requires an input image');
	const vertical = Boolean(opts.vertical ?? false);
	const srcImg = vertical ? transposeImage(input) : input;

	const w = srcImg.width;
	const h = srcImg.height;
	const src = srcImg.data;
	const out = createImage(w, h);
	const dst = out.data;

	const flipInterval = Math.max(1, Number(opts.flipInterval ?? rng.int(30, 140)));
	const jumpInterval = Math.max(1, Number(opts.jumpInterval ?? Math.max(flipInterval + 20, rng.int(40, 150))));
	const smearInterval = Math.max(1, Number(opts.smearInterval ?? 1));
	const reverseChance = Number(opts.reverseChance ?? 1.0);

	let reversed = false;
	let srcY = 0;

	for (let y = 0; y < h; y++) {
		const lineCount = y + 1;
		if (lineCount > 1 && lineCount % flipInterval === 0) {
			reversed = rng.chance(reverseChance) ? !reversed : false;
		}
		if (lineCount === 1 || lineCount % jumpInterval === 0) {
			srcY = rng.int(Math.min(50, Math.max(0, h - 1)), Math.max(0, h - 1));
		} else if (srcY + 1 < h && lineCount % smearInterval === 0) {
			srcY++;
		}

		const srcRow = srcY * w * 4;
		const dstRow = y * w * 4;
		if (!reversed) {
			src.copy(dst, dstRow, srcRow, srcRow + w * 4);
		} else {
			for (let x = 0; x < w; x++) {
				const si = srcRow + (w - 1 - x) * 4;
				const di = dstRow + x * 4;
				dst[di] = src[si];
				dst[di + 1] = src[si + 1];
				dst[di + 2] = src[si + 2];
				dst[di + 3] = 255;
			}
		}
	}

	return vertical ? transposeImage(out) : out;
}

// ============================================================================
// 4. GLITCHSHAPES — Glitch Shapes & Byte-Phase Bands (Improved glitch-shapes.js)
// ============================================================================
function effectGlitchShapes(input, opts = {}, rng) {
	if (!input) throw new Error('glitchshapes requires an input image');
	const w = input.width;
	const h = input.height;
	const lineWidth = w * 4;
	const src = input.data;
	const out = createImage(w, h);
	const dst = out.data;

	const mode = opts.lines ? 'lines' : (opts.mode || 'channelDrift');
	const div = Math.max(2, Number(opts.divisions ?? opts.div ?? 13));
	let limOne, limTwo, limThree;
	if (typeof opts.limits === 'string' && opts.limits.includes(',')) {
		const parts = opts.limits.split(',').map(Number);
		limOne = Math.max(1, parts[0] || 120);
		limTwo = Math.max(1, parts[1] || 160);
		limThree = Math.max(1, parts[2] || 80);
	} else {
		limOne = Math.max(1, Number(opts.flipInterval ?? (mode === 'lines' ? rng.int(30, 140) : 180)));
		limTwo = Math.max(1, Number(opts.jumpInterval ?? (mode === 'lines' ? rng.int(40, 150) : 240)));
		limThree = Math.max(1, Number(opts.smearInterval ?? (mode === 'lines' ? 1 : 120)));
	}
	const byteShift = Math.max(0, Math.min(3, Number(opts.byteShift ?? (mode === 'channelDrift' ? 1 : 0))));

	let val = false;
	let srcY = rng.int(Math.min(50, h - 1), h - 1);
	let order = rng.shuffle(Array.from({ length: div }, (_, idx) => idx));

	for (let y = 0; y < h; y++) {
		const lineCount = y + 1;
		if (lineCount > 1 && lineCount % limOne === 0) {
			val = !val;
		}
		if (lineCount === 1 || lineCount % limTwo === 0) {
			srcY = rng.int(Math.min(50, Math.max(0, h - 1)), Math.max(0, h - 1));
			order = rng.shuffle(Array.from({ length: div }, (_, idx) => idx));
		} else if (srcY + 1 < h && lineCount % limThree === 0) {
			srcY++;
		}

		const srcRow = srcY * lineWidth;
		const dstRow = y * lineWidth;

		if (mode === 'lines') {
			// Fixed chunk-shuffled horizontal bands
			const chunkPx = Math.max(1, Math.floor(w / div));
			for (let x = 0; x < w; x++) {
				const seg = Math.min(div - 1, Math.floor(x / chunkPx));
				const mappedSeg = order[seg];
				const within = x - seg * chunkPx;
				const sx = (mappedSeg * chunkPx + (val ? (chunkPx - 1 - within) : within)) % w;
				const si = srcRow + Math.max(0, sx) * 4;
				const di = dstRow + x * 4;
				dst[di] = src[(si + byteShift) % (srcRow + lineWidth)];
				dst[di + 1] = src[(si + 1 + byteShift) % (srcRow + lineWidth)];
				dst[di + 2] = src[(si + 2 + byteShift) % (srcRow + lineWidth)];
				dst[di + 3] = 255;
			}
		} else if (mode === 'channelDrift') {
			// Faithful, fast recreation of the iconic cyan/red/white RGBA byte-phase glitch!
			for (let x = 0; x < w; x++) {
				const di = dstRow + x * 4;
				if (!val) {
					const si = srcRow + x * 4;
					const shift = byteShift;
					dst[di] = src[srcRow + ((x * 4 + shift) % lineWidth)];
					dst[di + 1] = src[srcRow + ((x * 4 + 1 + shift) % lineWidth)];
					dst[di + 2] = src[srcRow + ((x * 4 + 2 + shift) % lineWidth)];
					dst[di + 3] = 255;
				} else {
					// Reversed byte-strided slice: shifts alpha (0xFF) into R/G/B for cyan/red/white bands
					const revByteBase = (lineWidth - 4 - x * 4 + lineWidth) % lineWidth;
					const phase = (y + byteShift) % 4;
					const b0 = src[srcRow + ((revByteBase + phase) % lineWidth)];
					const b1 = src[srcRow + ((revByteBase + phase + 1) % lineWidth)];
					const b2 = src[srcRow + ((revByteBase + phase + 2) % lineWidth)];
					dst[di] = phase === 1 ? 255 : b0;
					dst[di + 1] = phase === 2 ? 255 : b1;
					dst[di + 2] = phase === 3 ? 255 : b2;
					dst[di + 3] = 255;
				}
			}
		} else {
			// Clean 'shapes' mode: pixel-accurate slit-smear + mirrored bands
			for (let x = 0; x < w; x++) {
				const sx = val ? (w - 1 - x) : x;
				const si = srcRow + sx * 4;
				const di = dstRow + x * 4;
				dst[di] = src[si];
				dst[di + 1] = src[si + 1];
				dst[di + 2] = src[si + 2];
				dst[di + 3] = 255;
			}
		}
	}
	return out;
}

// ============================================================================
// 5. SLITSCANSHAPES — Slitscan Stripes & Squares (Improved slitscan-shapes.js)
// ============================================================================
function effectSlitscanShapes(input, opts = {}, rng) {
	if (!input) throw new Error('slitscanshapes requires an input image');
	const w = input.width;
	const h = input.height;
	const lineWidth = w * 4;
	const src = input.data;
	const out = createImage(w, h);
	const dst = out.data;

	const mode = opts.squares ? 'squares' : (opts.mode || 'strips');
	const div = Math.max(2, Number(opts.divisions ?? opts.div ?? 40));
	const freezeScanline = Boolean(opts.freezeScanline ?? false);
	const unalignedBytes = Boolean(opts.unalignedBytes ?? true);
	const flipInterval = Math.max(1, Number(opts.flipInterval ?? rng.int(40, 140)));
	const jumpInterval = Math.max(1, Number(opts.jumpInterval ?? rng.int(60, 220)));
	const smearInterval = Math.max(1, Number(opts.smearInterval ?? rng.int(20, 120)));

	// Byte chunk size: unaligned preserves the iconic psychedelic RGBA channel-phase barcode!
	const exactDiv = unalignedBytes
		? Math.max(1, Math.floor(lineWidth / div))
		: Math.max(4, Math.floor(w / div) * 4);

	let srcY = rng.int(Math.min(50, Math.max(0, h - 1)), Math.max(0, h - 1));
	let order = rng.shuffle(Array.from({ length: div }, (_, idx) => idx));
	let reversed = false;

	for (let y = 0; y < h; y++) {
		const lineCount = y + 1;
		if (!freezeScanline) {
			if (lineCount > 1 && lineCount % flipInterval === 0) {
				reversed = !reversed;
			}
			if (lineCount > 1 && lineCount % jumpInterval === 0) {
				srcY = rng.int(Math.min(50, Math.max(0, h - 1)), Math.max(0, h - 1));
				order = rng.shuffle(Array.from({ length: div }, (_, idx) => idx));
			} else if (srcY + 1 < h && lineCount % smearInterval === 0) {
				srcY++;
			}
		}

		const srcRow = srcY * lineWidth;
		const dstRow = y * lineWidth;

		for (let byteX = 0; byteX < lineWidth; byteX++) {
			const seg = Math.floor(byteX / exactDiv);
			const within = byteX - seg * exactDiv;
			let startByte;
			if (mode === 'squares') {
				// Repeats a single selected tile across the scanline
				const tileIdx = order[0] % div;
				startByte = tileIdx * exactDiv;
			} else {
				const mapped = order[seg % order.length];
				startByte = mapped * exactDiv;
			}
			const readPos = reversed
				? (startByte + exactDiv - 1 - within)
				: (startByte + within);
			const clampedPos = ((readPos % lineWidth) + lineWidth) % lineWidth;
			dst[dstRow + byteX] = (byteX % 4 === 3) ? 255 : src[srcRow + clampedPos];
		}
	}
	return out;
}

// ============================================================================
// 6. INTERLACE — Multi-Image Interlace (Fixed & expanded multiimage-interlace.js)
// ============================================================================
function effectInterlace(input, opts = {}, rng, secondaryInput = null) {
	if (!input) throw new Error('interlace requires an input image');
	const w = input.width;
	const h = input.height;
	const imgA = input;
	let imgB;
	if (secondaryInput) {
		imgB = resizeCover(secondaryInput, w, h);
	} else {
		// Self-interlace fallback: shifted + horizontally flipped copy
		imgB = createImage(w, h);
		const shiftY = Math.floor(h * 0.37);
		for (let y = 0; y < h; y++) {
			const sy = (y + shiftY) % h;
			for (let x = 0; x < w; x++) {
				const si = (sy * w + (w - 1 - x)) * 4;
				const di = (y * w + x) * 4;
				imgB.data[di] = imgA.data[si];
				imgB.data[di + 1] = imgA.data[si + 1];
				imgB.data[di + 2] = imgA.data[si + 2];
				imgB.data[di + 3] = 255;
			}
		}
	}

	const pattern = opts.pattern || 'bands';
	const bandHeight = Math.max(1, Number(opts.bandHeight ?? 24));
	const flipSecond = Boolean(opts.flipSecond ?? false);
	const offsetY = Number(opts.offsetY ?? 0);
	const mixRatio = Math.max(0.05, Math.min(0.95, Number(opts.mixRatio ?? 0.5)));

	const out = createImage(w, h);
	const a = imgA.data;
	const b = imgB.data;
	const d = out.data;

	let useB = false;
	let jumpY = 0;
	let nextSwitch = bandHeight;

	for (let y = 0; y < h; y++) {
		if (pattern === 'scanlines') {
			useB = (y % Math.max(2, bandHeight * 2)) >= Math.max(1, Math.round(bandHeight * 2 * (1 - mixRatio)));
		} else if (pattern === 'bands' || pattern === 'glitchJump') {
			if (y >= nextSwitch) {
				useB = rng.chance(mixRatio);
				nextSwitch = y + Math.max(2, rng.int(Math.floor(bandHeight * 0.4), Math.ceil(bandHeight * 2.2)));
				if (pattern === 'glitchJump') {
					jumpY = rng.int(0, h - 1);
				}
			} else if (pattern === 'glitchJump') {
				jumpY = (jumpY + 1) % h;
			}
		}

		const rowOffset = y * w * 4;
		if (pattern === 'checker') {
			const tileY = Math.floor(y / bandHeight);
			const tileW = Math.max(4, bandHeight);
			for (let x = 0; x < w; x++) {
				const tileX = Math.floor(x / tileW);
				const pickB = ((tileX + tileY) % 2) === 1;
				const sy = ((y + (pickB ? offsetY : 0)) % h + h) % h;
				const sx = (pickB && flipSecond) ? (w - 1 - x) : x;
				const srcBuf = pickB ? b : a;
				const si = (sy * w + sx) * 4;
				const di = rowOffset + x * 4;
				d[di] = srcBuf[si];
				d[di + 1] = srcBuf[si + 1];
				d[di + 2] = srcBuf[si + 2];
				d[di + 3] = 255;
			}
		} else {
			const sy = pattern === 'glitchJump'
				? jumpY
				: (((y + (useB ? offsetY : 0)) % h) + h) % h;
			const srcBuf = useB ? b : a;
			const srcRow = sy * w * 4;
			if (useB && flipSecond) {
				for (let x = 0; x < w; x++) {
					const si = srcRow + (w - 1 - x) * 4;
					const di = rowOffset + x * 4;
					d[di] = srcBuf[si];
					d[di + 1] = srcBuf[si + 1];
					d[di + 2] = srcBuf[si + 2];
					d[di + 3] = 255;
				}
			} else {
				srcBuf.copy(d, rowOffset, srcRow, srcRow + w * 4);
			}
		}
	}
	return out;
}

// ============================================================================
// 7. PIXELSORT — Thresholded Span Pixel Sorting (NEW!)
// ============================================================================
function pixelMetric(r, g, b, metric) {
	switch (metric) {
	case 'red': return r / 255;
	case 'green': return g / 255;
	case 'blue': return b / 255;
	case 'saturation': {
		const max = Math.max(r, g, b);
		const min = Math.min(r, g, b);
		return max === 0 ? 0 : (max - min) / max;
	}
	case 'hue': {
		const max = Math.max(r, g, b);
		const min = Math.min(r, g, b);
		const d = max - min;
		if (d === 0) return 0;
		let h;
		if (max === r) h = ((g - b) / d + (g < b ? 6 : 0)) / 6;
		else if (max === g) h = ((b - r) / d + 2) / 6;
		else h = ((r - g) / d + 4) / 6;
		return h;
	}
	default: // brightness (luma)
		return (0.299 * r + 0.587 * g + 0.114 * b) / 255;
	}
}

function effectPixelSort(input, opts = {}) {
	if (!input) throw new Error('pixelsort requires an input image');
	const vertical = Boolean(opts.vertical ?? false);
	const metric = opts.metric || 'brightness';
	const low = Math.max(0, Math.min(1, Number(opts.lowThreshold ?? 0.2)));
	const high = Math.max(low, Math.min(1, Number(opts.highThreshold ?? 0.85)));
	const reverse = Boolean(opts.reverse ?? false);

	const srcImg = vertical ? transposeImage(input) : cloneImage(input);
	const w = srcImg.width;
	const h = srcImg.height;
	const data = srcImg.data;
	const metrics = new Float32Array(w);
	const indices = new Int32Array(w);
	const rowCopy = new Uint8Array(w * 4);

	for (let y = 0; y < h; y++) {
		const rowOff = y * w * 4;
		for (let x = 0; x < w; x++) {
			const i = rowOff + x * 4;
			metrics[x] = pixelMetric(data[i], data[i + 1], data[i + 2], metric);
		}

		let x = 0;
		while (x < w) {
			while (x < w && (metrics[x] < low || metrics[x] > high)) x++;
			const start = x;
			while (x < w && metrics[x] >= low && metrics[x] <= high) x++;
			const end = x;
			const len = end - start;
			if (len > 1) {
				const span = [];
				for (let k = start; k < end; k++) span.push(k);
				span.sort((aIdx, bIdx) => reverse ? (metrics[bIdx] - metrics[aIdx]) : (metrics[aIdx] - metrics[bIdx]));
				for (let k = start; k < end; k++) {
					const srcOff = rowOff + k * 4;
					const copyOff = k * 4;
					rowCopy[copyOff] = data[srcOff];
					rowCopy[copyOff + 1] = data[srcOff + 1];
					rowCopy[copyOff + 2] = data[srcOff + 2];
					rowCopy[copyOff + 3] = 255;
				}
				for (let j = 0; j < len; j++) {
					const dstOff = rowOff + (start + j) * 4;
					const srcOff = span[j] * 4;
					data[dstOff] = rowCopy[srcOff];
					data[dstOff + 1] = rowCopy[srcOff + 1];
					data[dstOff + 2] = rowCopy[srcOff + 2];
					data[dstOff + 3] = 255;
				}
			}
		}
	}

	return vertical ? transposeImage(srcImg) : srcImg;
}

// ============================================================================
// 8. RGBSPLIT — Chromatic Channel Split & VHS Band Drift (NEW!)
// ============================================================================
function effectRgbSplit(input, opts = {}, rng) {
	if (!input) throw new Error('rgbsplit requires an input image');
	const w = input.width;
	const h = input.height;
	const src = input.data;
	const out = createImage(w, h);
	const dst = out.data;

	const rx = Math.round(Number(opts.redX ?? 18));
	const ry = Math.round(Number(opts.redY ?? 0));
	const gx = Math.round(Number(opts.greenX ?? 0));
	const gy = Math.round(Number(opts.greenY ?? 0));
	const bx = Math.round(Number(opts.blueX ?? -18));
	const by = Math.round(Number(opts.blueY ?? 0));
	const jitter = Math.round(Number(opts.bandJitter ?? 12));
	const bandSize = Math.max(2, Math.round(Number(opts.bandSize ?? 28)));

	let bandShift = 0;
	for (let y = 0; y < h; y++) {
		if (y % bandSize === 0) {
			bandShift = jitter > 0 && rng.chance(0.45) ? rng.int(-jitter, jitter) : 0;
		}
		const rY = ((y + ry) % h + h) % h;
		const gY = ((y + gy) % h + h) % h;
		const bY = ((y + by) % h + h) % h;
		const dstRow = y * w * 4;

		for (let x = 0; x < w; x++) {
			const rX = ((x + rx + bandShift) % w + w) % w;
			const gX = ((x + gx) % w + w) % w;
			const bX = ((x + bx - bandShift) % w + w) % w;
			const di = dstRow + x * 4;
			dst[di] = src[(rY * w + rX) * 4];
			dst[di + 1] = src[(gY * w + gX) * 4 + 1];
			dst[di + 2] = src[(bY * w + bX) * 4 + 2];
			dst[di + 3] = 255;
		}
	}
	return out;
}

// ============================================================================
// 9. BITCRUSH — Raw RGBA Byte-Phase, Posterize & XOR Corruption (NEW!)
// ============================================================================
function effectBitcrush(input, opts = {}, rng) {
	if (!input) throw new Error('bitcrush requires an input image');
	const w = input.width;
	const h = input.height;
	const src = input.data;
	const out = createImage(w, h);
	const dst = out.data;

	const bytePhase = Math.max(0, Math.min(3, Math.round(Number(opts.bytePhase ?? 1))));
	const bitDepth = Math.max(1, Math.min(8, Math.round(Number(opts.bitDepth ?? 4))));
	const xorMask = Math.max(0, Math.min(255, Math.round(Number(opts.xorMask ?? 0))));
	const tearAmount = Math.max(0, Math.min(1, Number(opts.tearAmount ?? 0.25)));

	const shift = 8 - bitDepth;
	const lineWidth = w * 4;
	let rowByteOffset = 0;
	let tearLeft = 0;

	for (let y = 0; y < h; y++) {
		if (tearLeft <= 0) {
			if (tearAmount > 0 && rng.chance(tearAmount * 0.15)) {
				rowByteOffset = rng.int(1, Math.max(4, Math.floor(lineWidth * 0.25)));
				tearLeft = rng.int(4, Math.max(8, Math.floor(h * 0.06)));
			} else {
				rowByteOffset = 0;
			}
		} else {
			tearLeft--;
		}

		const srcRow = y * lineWidth;
		const dstRow = y * lineWidth;
		for (let x = 0; x < w; x++) {
			const base = x * 4 + bytePhase + rowByteOffset;
			const di = dstRow + x * 4;
			for (let c = 0; c < 3; c++) {
				let v = src[srcRow + ((base + c) % lineWidth)];
				if (bitDepth < 8) v = ((v >> shift) << shift);
				if (xorMask > 0) v = (v ^ xorMask) & 0xff;
				dst[di + c] = v;
			}
			dst[di + 3] = 255;
		}
	}
	return out;
}

// ============================================================================
// 10. WAVESHEAR — Scanline Wave Displacement & Shear (NEW!)
// ============================================================================
function effectWaveShear(input, opts = {}, rng) {
	if (!input) throw new Error('waveshear requires an input image');
	const vertical = Boolean(opts.vertical ?? false);
	const srcImg = vertical ? transposeImage(input) : input;
	const w = srcImg.width;
	const h = srcImg.height;
	const src = srcImg.data;
	const out = createImage(w, h);
	const dst = out.data;

	const waveform = opts.waveform || 'sine';
	const amplitude = Number(opts.amplitude ?? 60);
	const frequency = Number(opts.frequency ?? 8);
	const phase = Number(opts.phase ?? 0);
	const edgeMode = opts.edgeMode || 'wrap';

	for (let y = 0; y < h; y++) {
		const t = (y / h) * frequency + phase;
		let wave = 0;
		switch (waveform) {
		case 'triangle':
			wave = 4 * Math.abs((t % 1 + 1) % 1 - 0.5) - 1;
			break;
		case 'square':
			wave = Math.sin(t * Math.PI * 2) >= 0 ? 1 : -1;
			break;
		case 'sawtooth':
			wave = 2 * ((t % 1 + 1) % 1) - 1;
			break;
		case 'noise':
			wave = rng.float(-1, 1);
			break;
		default:
			wave = Math.sin(t * Math.PI * 2);
			break;
		}
		const shift = Math.round(wave * amplitude);
		const srcRow = y * w * 4;
		const dstRow = y * w * 4;

		for (let x = 0; x < w; x++) {
			let sx = x + shift;
			if (edgeMode === 'clamp') {
				sx = sx < 0 ? 0 : sx >= w ? w - 1 : sx;
			} else {
				sx = ((sx % w) + w) % w;
			}
			const si = srcRow + sx * 4;
			const di = dstRow + x * 4;
			dst[di] = src[si];
			dst[di + 1] = src[si + 1];
			dst[di + 2] = src[si + 2];
			dst[di + 3] = 255;
		}
	}
	return vertical ? transposeImage(out) : out;
}

// ============================================================================
// 11. BLOCKSCRAMBLE — Grid Tile Scrambler & Channel-Swap Mosaic (NEW!)
// ============================================================================
function effectBlockScramble(input, opts = {}, rng) {
	if (!input) throw new Error('blockscramble requires an input image');
	const w = input.width;
	const h = input.height;
	const src = input.data;
	const out = createImage(w, h);
	const dst = out.data;

	const cols = Math.max(2, Math.round(Number(opts.cols ?? 10)));
	const rows = Math.max(2, Math.round(Number(opts.rows ?? 10)));
	const chaos = Math.max(0, Math.min(1, Number(opts.chaos ?? 0.65)));
	const allowFlip = Boolean(opts.allowFlip ?? true);
	const channelSwap = Boolean(opts.channelSwap ?? true);

	const total = cols * rows;
	const map = Array.from({ length: total }, (_, idx) => idx);
	// Shuffle only a subset proportional to chaos
	for (let i = 0; i < total; i++) {
		if (rng.chance(chaos)) {
			const j = rng.int(0, total - 1);
			const tmp = map[i];
			map[i] = map[j];
			map[j] = tmp;
		}
	}

	const perms = [
		[0, 1, 2], [0, 2, 1], [1, 0, 2],
		[1, 2, 0], [2, 0, 1], [2, 1, 0]
	];

	for (let r = 0; r < rows; r++) {
		const y0 = Math.floor((r * h) / rows);
		const y1 = r === rows - 1 ? h : Math.floor(((r + 1) * h) / rows);
		const tileH = y1 - y0;

		for (let c = 0; c < cols; c++) {
			const x0 = Math.floor((c * w) / cols);
			const x1 = c === cols - 1 ? w : Math.floor(((c + 1) * w) / cols);
			const tileW = x1 - x0;

			const srcIdx = map[r * cols + c];
			const sr = Math.floor(srcIdx / cols);
			const sc = srcIdx % cols;
			const sy0 = Math.floor((sr * h) / rows);
			const sx0 = Math.floor((sc * w) / cols);

			const flipH = allowFlip && rng.chance(chaos * 0.45);
			const flipV = allowFlip && rng.chance(chaos * 0.3);
			const perm = (channelSwap && rng.chance(chaos * 0.45)) ? rng.pick(perms) : perms[0];

			for (let ty = 0; ty < tileH; ty++) {
				const dy = y0 + ty;
				const sy = Math.min(h - 1, sy0 + (flipV ? (tileH - 1 - ty) : ty));
				for (let tx = 0; tx < tileW; tx++) {
					const dx = x0 + tx;
					const sx = Math.min(w - 1, sx0 + (flipH ? (tileW - 1 - tx) : tx));
					const si = (sy * w + sx) * 4;
					const di = (dy * w + dx) * 4;
					dst[di] = src[si + perm[0]];
					dst[di + 1] = src[si + perm[1]];
					dst[di + 2] = src[si + perm[2]];
					dst[di + 3] = 255;
				}
			}
		}
	}
	return out;
}

// ============================================================================
// 12. DATABEND — Scanline Feedback Echo & Slit-Drift (NEW!)
// ============================================================================
function effectDatabend(input, opts = {}, rng) {
	if (!input) throw new Error('databend requires an input image');
	const w = input.width;
	const h = input.height;
	const src = input.data;
	const out = createImage(w, h);
	const dst = out.data;

	const echoOffsetX = Math.round(Number(opts.echoOffsetX ?? 14));
	const echoOffsetY = Math.max(1, Math.round(Number(opts.echoOffsetY ?? 6)));
	const feedback = Math.max(0, Math.min(0.95, Number(opts.feedback ?? 0.65)));
	const mode = opts.mode || 'screen';
	const smearChance = Math.max(0, Math.min(1, Number(opts.smearChance ?? 0.15)));

	let frozenY = -1;
	let freezeLeft = 0;

	for (let y = 0; y < h; y++) {
		if (freezeLeft <= 0) {
			if (smearChance > 0 && rng.chance(smearChance * 0.12)) {
				frozenY = y;
				freezeLeft = rng.int(6, Math.max(10, Math.floor(h * 0.05)));
			} else {
				frozenY = -1;
			}
		} else {
			freezeLeft--;
		}

		const activeY = frozenY >= 0 ? frozenY : y;
		const srcRow = activeY * w * 4;
		const dstRow = y * w * 4;
		const hasEcho = y >= echoOffsetY;
		const echoRow = hasEcho ? (y - echoOffsetY) * w * 4 : srcRow;

		for (let x = 0; x < w; x++) {
			const si = srcRow + x * 4;
			const di = dstRow + x * 4;
			const r = src[si];
			const g = src[si + 1];
			const b = src[si + 2];

			if (!hasEcho) {
				dst[di] = r;
				dst[di + 1] = g;
				dst[di + 2] = b;
				dst[di + 3] = 255;
			} else {
				const ex = ((x - echoOffsetX) % w + w) % w;
				const ei = echoRow + ex * 4;
				const er = dst[ei];
				const eg = dst[ei + 1];
				const eb = dst[ei + 2];
				let rr, gg, bb;
				if (mode === 'xor') {
					rr = r * (1 - feedback) + ((r ^ er) & 0xff) * feedback;
					gg = g * (1 - feedback) + ((g ^ eg) & 0xff) * feedback;
					bb = b * (1 - feedback) + ((b ^ eb) & 0xff) * feedback;
				} else if (mode === 'difference') {
					rr = r * (1 - feedback) + Math.abs(r - er) * feedback;
					gg = g * (1 - feedback) + Math.abs(g - eg) * feedback;
					bb = b * (1 - feedback) + Math.abs(b - eb) * feedback;
				} else if (mode === 'max') {
					rr = r * (1 - feedback) + Math.max(r, er) * feedback;
					gg = g * (1 - feedback) + Math.max(g, eg) * feedback;
					bb = b * (1 - feedback) + Math.max(b, eb) * feedback;
				} else {
					// screen / trails
					rr = r * (1 - feedback) + (255 - ((255 - r) * (255 - er)) / 255) * feedback;
					gg = g * (1 - feedback) + (255 - ((255 - g) * (255 - eg)) / 255) * feedback;
					bb = b * (1 - feedback) + (255 - ((255 - b) * (255 - eb)) / 255) * feedback;
				}
				dst[di] = clampByte(rr);
				dst[di + 1] = clampByte(gg);
				dst[di + 2] = clampByte(bb);
				dst[di + 3] = 255;
			}
		}
	}
	return out;
}

// ============================================================================
// 13. CHANNELALCHEMY — Photoshop RGB <-> CMYK Multi-Pass Channel Offset Ritual
// ============================================================================
// 13. CHANNELSHIFTER / CHANNELALCHEMY — Fast Zero-Alloc RGB <-> CMYK Ritual
// ============================================================================
const INV_MAX_LUT = new Float32Array(256);
for (let i = 1; i < 256; i++) INV_MAX_LUT[i] = 255 / i;
const INV_255 = 1 / 255;

const alchemyScratch = {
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
	}
};

// Reuse shared W3C orthonormal 3x3 Hue Rotation Matrix from core/channel-shifter.js
function applyHueShiftInPlace(buf, w, h, deg) {
	applyHueShift(buf, w * h, deg);
}

function pickChannelTransform(rng, rotateChance, flipColorChance) {
	// mode: 0 = none, 1 = rotate180, 2 = flipH, 3 = flipV
	let mode = 0;
	if (rotateChance > 0 && rng.chance(rotateChance)) {
		const roll = rng.next();
		mode = roll < 0.6 ? 1 : (roll < 0.8 ? 2 : 3);
	}
	const invert = flipColorChance > 0 && rng.chance(flipColorChance);
	return { mode, invert };
}

function parseChannelTransformMode(val) {
	if (val === 1 || val === 'rotate180' || val === '180') return 1;
	if (val === 2 || val === 'flipH') return 2;
	if (val === 3 || val === 'flipV') return 3;
	return 0;
}

function resolveChannelOp(opts, prefix, maxDx, maxDy, rng, rotateChance, flipColorChance, manual) {
	if (manual) {
		return {
			dx: Math.round(Number(opts[`${prefix}X`] ?? 0)),
			dy: Math.round(Number(opts[`${prefix}Y`] ?? 0)),
			mode: parseChannelTransformMode(opts[`${prefix}Transform`]),
			invert: Boolean(opts[`${prefix}Invert`] ?? false)
		};
	}
	const autoT = pickChannelTransform(rng, rotateChance, flipColorChance);
	return {
		dx: opts[`${prefix}X`] !== undefined ? Math.round(Number(opts[`${prefix}X`])) : rng.int(-maxDx, maxDx),
		dy: opts[`${prefix}Y`] !== undefined ? Math.round(Number(opts[`${prefix}Y`])) : rng.int(-maxDy, maxDy),
		mode: opts[`${prefix}Transform`] !== undefined ? parseChannelTransformMode(opts[`${prefix}Transform`]) : autoT.mode,
		invert: opts[`${prefix}Invert`] !== undefined ? Boolean(opts[`${prefix}Invert`]) : autoT.invert
	};
}

function runAlchemyOnPatch(patchData, w, h, opts, rng) {
	const out = Buffer.from(patchData);
	const count = w * h;
	alchemyScratch.ensure(count);
	const { p0, p1, p2, p3, d0, d1, d2, d3 } = alchemyScratch;

	const manual = Boolean(opts.manualChannels ?? false);
	const rgbPass = opts.rgbPass !== false;
	const cmykPass = opts.cmykPass !== false;
	const rgb2Pass = opts.rgb2Pass !== false;
	const rgbShift = Math.max(0, Math.min(0.5, Number(opts.rgbShift ?? 0.18)));
	const cmykShift = Math.max(0, Math.min(0.5, Number(opts.cmykShift ?? 0.20)));
	const rgb2Shift = Math.max(0, Math.min(0.5, Number(opts.rgb2Shift ?? 0.12)));
	const deleteBlack = opts.deleteBlack !== undefined ? Boolean(opts.deleteBlack) : true;
	const blackStrength = deleteBlack ? 0 : Math.max(0, Math.min(1.5, Number(opts.blackStrength ?? 1.0)));
	const rotateChance = Math.max(0, Math.min(1, Number(opts.rotate180Chance ?? 0.25)));
	const flipColorChance = Math.max(0, Math.min(1, Number(opts.flipColorChance ?? 0.15)));
	const randomHue = opts.randomHue !== undefined ? Boolean(opts.randomHue) : !manual;
	const hueJitter = Math.max(0, Math.min(180, Number(opts.hueJitter ?? 45)));
	const hueShift1 = Number(opts.hueShift1 ?? 0) + (randomHue ? rng.float(-hueJitter, hueJitter) : 0);
	const hueShift2 = Number(opts.hueShift2 ?? 0) + (randomHue ? rng.float(-hueJitter, hueJitter) : 0);
	const hueShift3 = Number(opts.hueShift3 ?? 0) + (randomHue ? rng.float(-hueJitter, hueJitter) : 0);

	const runRgbStage = (shiftAmt, prefixes) => {
		const maxDx = Math.round(w * shiftAmt);
		const maxDy = Math.round(h * shiftAmt);
		for (let i = 0, p = 0; i < count; i++, p += 4) {
			p0[i] = out[p];
			p1[i] = out[p + 1];
			p2[i] = out[p + 2];
		}
		const opR = resolveChannelOp(opts, prefixes[0], maxDx, maxDy, rng, rotateChance, flipColorChance, manual);
		const opG = resolveChannelOp(opts, prefixes[1], maxDx, maxDy, rng, rotateChance, flipColorChance, manual);
		const opB = resolveChannelOp(opts, prefixes[2], maxDx, maxDy, rng, rotateChance, flipColorChance, manual);
		transformPlaneU8(p0, d0, w, h, opR.dx, opR.dy, opR.mode, opR.invert);
		transformPlaneU8(p1, d1, w, h, opG.dx, opG.dy, opG.mode, opG.invert);
		transformPlaneU8(p2, d2, w, h, opB.dx, opB.dy, opB.mode, opB.invert);
		for (let i = 0, p = 0; i < count; i++, p += 4) {
			out[p] = d0[i];
			out[p + 1] = d1[i];
			out[p + 2] = d2[i];
			out[p + 3] = 255;
		}
	};

	if (rgbPass) {
		runRgbStage(rgbShift, ['r', 'g', 'b']);
		applyHueShiftInPlace(out, w, h, hueShift1);
	}

	if (cmykPass) {
		const maxDx = Math.round(w * cmykShift);
		const maxDy = Math.round(h * cmykShift);
		const keepK = blackStrength > 0.001;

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

		const opC = resolveChannelOp(opts, 'c', maxDx, maxDy, rng, rotateChance, flipColorChance, manual);
		const opM = resolveChannelOp(opts, 'm', maxDx, maxDy, rng, rotateChance, flipColorChance, manual);
		const opY = resolveChannelOp(opts, 'y', maxDx, maxDy, rng, rotateChance, flipColorChance, manual);
		const opK = resolveChannelOp(opts, 'k', maxDx, maxDy, rng, rotateChance, flipColorChance, manual);

		transformPlaneU8(p0, d0, w, h, opC.dx, opC.dy, opC.mode, opC.invert);
		transformPlaneU8(p1, d1, w, h, opM.dx, opM.dy, opM.mode, opM.invert);
		transformPlaneU8(p2, d2, w, h, opY.dx, opY.dy, opY.mode, opY.invert);
		if (keepK) {
			transformPlaneU8(p3, d3, w, h, opK.dx, opK.dy, opK.mode, opK.invert);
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
				let kv = (d3[i] * blackStrength + 0.5) | 0;
				if (kv > 255) kv = 255;
				const omk = (255 - kv) * INV_255;
				out[p] = ((255 - d0[i]) * omk + 0.5) | 0;
				out[p + 1] = ((255 - d1[i]) * omk + 0.5) | 0;
				out[p + 2] = ((255 - d2[i]) * omk + 0.5) | 0;
				out[p + 3] = 255;
			}
		}
		applyHueShiftInPlace(out, w, h, hueShift2);
	}

	if (rgb2Pass) {
		runRgbStage(rgb2Shift, ['r2', 'g2', 'b2']);
		applyHueShiftInPlace(out, w, h, hueShift3);
	}

	return out;
}

function extractPatch(src, imgW, rx, ry, rw, rh) {
	const patch = Buffer.alloc(rw * rh * 4);
	for (let y = 0; y < rh; y++) {
		const srcOff = ((ry + y) * imgW + rx) * 4;
		src.copy(patch, y * rw * 4, srcOff, srcOff + rw * 4);
	}
	return patch;
}

function compositePatch(dst, imgW, patch, rx, ry, rw, rh, featherPx) {
	for (let y = 0; y < rh; y++) {
		const fy = featherPx > 0 ? Math.min(1, Math.min(y + 1, rh - y) / featherPx) : 1;
		for (let x = 0; x < rw; x++) {
			const fx = featherPx > 0 ? Math.min(1, Math.min(x + 1, rw - x) / featherPx) : 1;
			const a = fx * fy;
			const si = (y * rw + x) * 4;
			const di = ((ry + y) * imgW + (rx + x)) * 4;
			if (a >= 0.999) {
				dst[di] = patch[si];
				dst[di + 1] = patch[si + 1];
				dst[di + 2] = patch[si + 2];
				dst[di + 3] = 255;
			} else {
				const inv = 1 - a;
				dst[di] = clampByte(dst[di] * inv + patch[si] * a);
				dst[di + 1] = clampByte(dst[di + 1] * inv + patch[si + 1] * a);
				dst[di + 2] = clampByte(dst[di + 2] * inv + patch[si + 2] * a);
				dst[di + 3] = 255;
			}
		}
	}
}

function effectChannelAlchemy(input, opts = {}, rng) {
	if (!input) throw new Error('channelalchemy requires an input image');
	const w = input.width;
	const h = input.height;
	const regionMode = opts.regionMode || 'full';
	const feather = Math.max(0, Math.min(0.25, Number(opts.regionFeather ?? 0)));
	const featherPx = Math.round(Math.min(w, h) * feather);
	const invertRegion = Boolean(opts.invertRegion ?? false);

	if (regionMode === 'full') {
		return {
			width: w,
			height: h,
			data: runAlchemyOnPatch(input.data, w, h, opts, rng)
		};
	}

	// Local Photoshop marquee selection modes (wraps & rotates inside each selection box!)
	if (regionMode === 'rect' && !invertRegion) {
		const rx = Math.max(0, Math.min(w - 2, Math.round(Number(opts.regionX ?? 0.15) * w)));
		const ry = Math.max(0, Math.min(h - 2, Math.round(Number(opts.regionY ?? 0.15) * h)));
		const rw = Math.max(2, Math.min(w - rx, Math.round(Number(opts.regionW ?? 0.7) * w)));
		const rh = Math.max(2, Math.min(h - ry, Math.round(Number(opts.regionH ?? 0.7) * h)));
		const out = cloneImage(input);
		const patch = extractPatch(input.data, w, rx, ry, rw, rh);
		const transformed = runAlchemyOnPatch(patch, rw, rh, opts, rng);
		compositePatch(out.data, w, transformed, rx, ry, rw, rh, featherPx);
		return out;
	}

	if (regionMode === 'multiRect' && !invertRegion) {
		const count = Math.max(1, Math.min(12, Math.round(Number(opts.regionCount ?? 4))));
		const out = cloneImage(input);
		for (let k = 0; k < count; k++) {
			const rw = Math.max(16, Math.round(rng.float(0.18, 0.58) * w));
			const rh = Math.max(16, Math.round(rng.float(0.18, 0.58) * h));
			const rx = rng.int(0, Math.max(0, w - rw));
			const ry = rng.int(0, Math.max(0, h - rh));
			const patch = extractPatch(out.data, w, rx, ry, rw, rh);
			const transformed = runAlchemyOnPatch(patch, rw, rh, opts, rng);
			compositePatch(out.data, w, transformed, rx, ry, rw, rh, featherPx);
		}
		return out;
	}

	// Masked composite modes: ellipse, strips, or inverted rect/multiRect
	const fullTransformed = runAlchemyOnPatch(input.data, w, h, opts, rng);
	const out = cloneImage(input);
	const src = input.data;
	const dst = out.data;

	const rxNorm = Number(opts.regionX ?? 0.15);
	const ryNorm = Number(opts.regionY ?? 0.15);
	const rwNorm = Math.max(0.05, Number(opts.regionW ?? 0.7));
	const rhNorm = Math.max(0.05, Number(opts.regionH ?? 0.7));
	const cx = (rxNorm + rwNorm * 0.5) * w;
	const cy = (ryNorm + rhNorm * 0.5) * h;
	const radX = Math.max(1, rwNorm * w * 0.5);
	const radY = Math.max(1, rhNorm * h * 0.5);

	let stripRanges = [];
	let boxes = [];
	if (regionMode === 'strips') {
		const count = Math.max(1, Math.min(12, Math.round(Number(opts.regionCount ?? 4))));
		for (let k = 0; k < count; k++) {
			const start = rng.float(0, 0.85);
			const size = rng.float(0.05, 0.22);
			stripRanges.push([start * h, Math.min(h, (start + size) * h)]);
		}
	} else if (regionMode === 'multiRect') {
		const count = Math.max(1, Math.min(12, Math.round(Number(opts.regionCount ?? 4))));
		for (let k = 0; k < count; k++) {
			const bw = rng.float(0.18, 0.55) * w;
			const bh = rng.float(0.18, 0.55) * h;
			const bx = rng.float(0, Math.max(1, w - bw));
			const by = rng.float(0, Math.max(1, h - bh));
			boxes.push([bx, by, bx + bw, by + bh]);
		}
	}

	for (let y = 0; y < h; y++) {
		for (let x = 0; x < w; x++) {
			let mask = 0;
			if (regionMode === 'ellipse') {
				const dx = (x - cx) / radX;
				const dy = (y - cy) / radY;
				const dist = Math.sqrt(dx * dx + dy * dy);
				if (feather > 0.001) {
					const edge = Math.max(0.01, feather * 2);
					mask = Math.max(0, Math.min(1, (1 - dist) / edge + 0.5));
				} else {
					mask = dist <= 1 ? 1 : 0;
				}
			} else if (regionMode === 'rect') {
				const x0 = rxNorm * w, y0 = ryNorm * h;
				const x1 = (rxNorm + rwNorm) * w, y1 = (ryNorm + rhNorm) * h;
				mask = (x >= x0 && x <= x1 && y >= y0 && y <= y1) ? 1 : 0;
			} else if (regionMode === 'strips') {
				for (const [s0, s1] of stripRanges) {
					if (y >= s0 && y <= s1) { mask = 1; break; }
				}
			} else if (regionMode === 'multiRect') {
				for (const [x0, y0, x1, y1] of boxes) {
					if (x >= x0 && x <= x1 && y >= y0 && y <= y1) { mask = 1; break; }
				}
			}
			if (invertRegion) mask = 1 - mask;
			if (mask > 0.001) {
				const i = (y * w + x) * 4;
				const inv = 1 - mask;
				dst[i] = clampByte(src[i] * inv + fullTransformed[i] * mask);
				dst[i + 1] = clampByte(src[i + 1] * inv + fullTransformed[i + 1] * mask);
				dst[i + 2] = clampByte(src[i + 2] * inv + fullTransformed[i + 2] * mask);
				dst[i + 3] = 255;
			}
		}
	}
	return out;
}

const EFFECTS = {
	genimage: {
		name: 'Color Grid',
		category: 'generator',
		description: 'Vertical/horizontal gradient color blocks & scanline bands (evolved genimage)',
		fn: effectGenImage
	},
	genimage2: {
		name: 'Chromatic Static',
		category: 'generator',
		description: 'High-energy random color strata & split-band static (evolved genimage2)',
		fn: effectChromaticStatic
	},
	randomlines: {
		name: 'Random Scanlines',
		category: 'original',
		description: 'Jumped, smeared & horizontally mirrored scanline strata',
		fn: effectRandomLines
	},
	glitchshapes: {
		name: 'Glitch Shapes',
		category: 'original',
		description: 'RGBA byte-phase channel drift, cyan/red/white bands & shuffled lines',
		fn: effectGlitchShapes
	},
	slitscanshapes: {
		name: 'Slitscan Shapes',
		category: 'original',
		description: 'Slit-scanned vertical ribbons, neon unaligned barcodes & tiled squares',
		fn: effectSlitscanShapes
	},
	interlace: {
		name: 'Multi-Image Interlace',
		category: 'original',
		description: 'Bands, scanline combs, woven checker & glitch-jump interlace of two images',
		fn: effectInterlace
	},
	pixelsort: {
		name: 'Pixel Sort',
		category: 'new',
		description: 'Thresholded span sorting by brightness, hue, saturation or RGB channel',
		fn: effectPixelSort
	},
	rgbsplit: {
		name: 'RGB Split & VHS Drift',
		category: 'new',
		description: 'Independent R/G/B plane offsets with random horizontal band jitter',
		fn: effectRgbSplit
	},
	bitcrush: {
		name: 'Byte-Phase & Bitcrush',
		category: 'new',
		description: 'Intentional RGBA byte rotation, bit-depth crush, XOR masks & byte tears',
		fn: effectBitcrush
	},
	waveshear: {
		name: 'Wave Shear',
		category: 'new',
		description: 'Sine, triangle, square, sawtooth or noise scanline displacement',
		fn: effectWaveShear
	},
	blockscramble: {
		name: 'Block Scrambler',
		category: 'new',
		description: 'Grid tile shuffling with per-tile mirroring and RGB channel permutation',
		fn: effectBlockScramble
	},
	databend: {
		name: 'Databend Echo',
		category: 'new',
		description: 'Scanline feedback trails (screen/XOR/diff/max) with random freeze bursts',
		fn: effectDatabend
	},
	channelshifter: {
		name: 'Channel Shifter',
		category: 'new',
		description: 'Photoshop RGB->CMYK(delete K)->RGB wrap-offset, 180/flip/invert, W3C hue shift & marquee regions',
		fn: effectChannelAlchemy
	},
	channelalchemy: {
		name: 'Channel Shifter (alias)',
		category: 'new',
		description: 'Alias for channelshifter (RGB->CMYK->RGB wrap-offset)',
		fn: effectChannelAlchemy
	}
};

const PRESETS = {
	'cmyk-no-black': {
		description: 'RGB -> CMYK (drop K) -> RGB wrap + mid-pass hue',
		steps: [{ effect: 'channelshifter', options: { rgbPass: true, cmykPass: true, rgb2Pass: true, rgbShift: 0.18, cmykShift: 0.22, rgb2Shift: 0.10, deleteBlack: true, rotate180Chance: 0.25, flipColorChance: 0.12, randomHue: true, hueJitter: 45 } }]
	},
	'riso-misprint': {
		description: 'Tight risograph CMY plate misregistration (no Black)',
		steps: [{ effect: 'channelshifter', options: { rgbPass: false, cmykPass: true, rgb2Pass: false, cmykShift: 0.06, deleteBlack: true, rotate180Chance: 0, flipColorChance: 0, randomHue: true, hueJitter: 20 } }]
	},
	'180-ghost': {
		description: 'High 180-degree channel flip double-exposure ghosting',
		steps: [{ effect: 'channelshifter', options: { rgbPass: true, cmykPass: true, rgb2Pass: true, rgbShift: 0.20, cmykShift: 0.24, rgb2Shift: 0.14, deleteBlack: true, rotate180Chance: 0.65, flipColorChance: 0.20, randomHue: true, hueJitter: 70 } }]
	},
	'acid-offset': {
		description: 'Wide wrap-around offsets + heavy color inversion + wild hue jitter',
		steps: [{ effect: 'channelshifter', options: { rgbPass: true, cmykPass: true, rgb2Pass: true, rgbShift: 0.34, cmykShift: 0.36, rgb2Shift: 0.22, deleteBlack: true, rotate180Chance: 0.35, flipColorChance: 0.30, randomHue: true, hueJitter: 140 } }]
	},
	'manual-nudge': {
		description: 'Manual per-channel pixel offset starter (RGB + CMYK no Black)',
		steps: [{ effect: 'channelshifter', options: { manualChannels: true, rgbPass: true, cmykPass: true, rgb2Pass: false, deleteBlack: true, rX: 45, rY: -20, gX: -30, gY: 25, bX: 15, bY: -40, cX: -55, cY: 15, mX: 40, mY: 35, yX: -25, yY: -50, hueShift2: 18 } }]
	},
	'solarized-k': {
		description: 'Heavy color-plate inversion with K (Black) plate kept at 95%',
		steps: [{ effect: 'channelshifter', options: { rgbPass: true, cmykPass: true, rgb2Pass: true, rgbShift: 0.14, cmykShift: 0.18, rgb2Shift: 0.08, deleteBlack: false, blackStrength: 0.95, rotate180Chance: 0.15, flipColorChance: 0.55, randomHue: true, hueJitter: 110 } }]
	},
	'ink-portal': {
		description: 'Multi-marquee overlapping CMYK no-black portals',
		steps: [{ effect: 'channelshifter', options: { rgbPass: true, cmykPass: true, rgb2Pass: true, rgbShift: 0.24, cmykShift: 0.26, rgb2Shift: 0.14, deleteBlack: true, rotate180Chance: 0.45, flipColorChance: 0.20, randomHue: true, hueJitter: 75, regionMode: 'multiRect', regionCount: 4 } }]
	},
	'neon-barcode': {
		description: 'Classic unaligned slitscan vertical barcode freeze',
		steps: [{ effect: 'slitscanshapes', options: { divisions: 48, freezeScanline: true, unalignedBytes: true } }]
	},
	'cyan-red-tear': {
		description: 'Original glitchshapes RGBA byte-phase cyan/red/white tear',
		steps: [{ effect: 'glitchshapes', options: { mode: 'channelDrift', flipInterval: 95, jumpInterval: 155, smearInterval: 70, byteShift: 1 } }]
	},
	'vhs-meltdown': {
		description: 'Wave shear + RGB VHS drift + databend screen echo',
		steps: [
			{ effect: 'waveshear', options: { waveform: 'sine', amplitude: 45, frequency: 9 } },
			{ effect: 'rgbsplit', options: { redX: 24, blueX: -24, bandJitter: 22, bandSize: 18 } },
			{ effect: 'databend', options: { echoOffsetX: 14, echoOffsetY: 5, feedback: 0.55, mode: 'screen' }, opacity: 0.75, blendMode: 'screen' }
		]
	}
};

function randomChannelShifterParams(rng) {
	const rgbPass = rng.chance(0.9);
	let cmykPass = rng.chance(0.95);
	const rgb2Pass = rng.chance(0.75);
	if (!rgbPass && !cmykPass && !rgb2Pass) cmykPass = true;
	const deleteBlack = rng.chance(0.65);
	const randomHue = rng.chance(0.7);
	return {
		rgbPass,
		cmykPass,
		rgb2Pass,
		rgbShift: rng.int(5, 38) / 100,
		cmykShift: rng.int(5, 38) / 100,
		rgb2Shift: rng.int(3, 27) / 100,
		deleteBlack,
		blackStrength: deleteBlack ? 0 : rng.int(25, 125) / 100,
		rotate180Chance: rng.int(0, 54) / 100,
		flipColorChance: rng.int(0, 34) / 100,
		randomHue,
		hueJitter: rng.int(15, 140),
		hueShift1: randomHue ? 0 : rng.int(-180, 180),
		hueShift2: randomHue ? 0 : rng.int(-180, 180),
		hueShift3: randomHue ? 0 : rng.int(-180, 180)
	};
}

function runEffect(effectName, input, opts = {}, secondaryInput = null) {
	const entry = EFFECTS[effectName];
	if (!entry) {
		throw new Error(`Unknown effect "${effectName}". Available: ${Object.keys(EFFECTS).join(', ')}`);
	}
	const seed = opts.seed !== undefined ? Number(opts.seed) : Math.floor(Math.random() * 0xffffffff);
	const rng = createRng(seed);
	return entry.fn(input, opts, rng, secondaryInput);
}

function runPipeline(initialImage, steps, secondaryImage = null) {
	let current = initialImage;
	for (const step of steps) {
		if (step.enabled === false) continue;
		const result = runEffect(step.effect, current, step.options || {}, secondaryImage);
		const opacity = step.opacity !== undefined ? Number(step.opacity) : 1;
		const blendMode = step.blendMode || 'normal';
		current = current ? blendImages(current, result, opacity, blendMode) : result;
	}
	return current;
}

module.exports = {
	EFFECTS,
	PRESETS,
	randomChannelShifterParams,
	createRng,
	createImage,
	cloneImage,
	resizeCover,
	blendImages,
	runEffect,
	runPipeline
};
