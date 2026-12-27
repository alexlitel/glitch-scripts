#!/usr/bin/env node
'use strict';

const fs = require('node:fs');
const path = require('node:path');
const jpeg = require('jpeg-js');
const { EFFECTS, PRESETS, createRng, randomChannelShifterParams, runEffect, runPipeline } = require('./engine');

const INPUT_DIR = path.join(__dirname, '../input');
const OUTPUT_DIR = path.join(__dirname, '../output');

function printHelp() {
	console.log(`
GlitchLab CLI — Unified, fast glitch & generative image engine (1 npm dep: jpeg-js)

Usage:
  node src/app.js --process=<effect> [options]
  node src/app.js --preset=<preset> --file=demo.jpg [options]
  node src/app.js --pipeline="slitscanshapes|rgbsplit|databend" --file=demo.jpg [options]
  node src/app.js --list

Core Options:
  --process=<name>     Effect to run (default: genimage)
  --preset=<name>      Run a named preset (see --list)
  --pipeline=<a|b|c>   Chain multiple effects in sequence (pipe-separated)
  --file=<name>        Input JPEG (path or filename in input/)
  --fileOne=<name>     Primary image for interlace (alias for --file)
  --fileTwo=<name>     Secondary image for interlace
  --out=<path>         Explicit output JPEG path
  --quality=<1-100>    JPEG quality (default: 95)
  --seed=<int>         Deterministic PRNG seed (1..5000000)
  --randomizeParams    Randomize Channel Shifter params per batch item
  --batch=<n>          Generate N variations with incrementing seeds (default: 1)
  --list               List all effects & presets and exit
  --help               Show this help

Common Effect Options:
  genimage:        --size --width --height --count/--bands --div/--maxColumns --scanlines --brightness --gradientStep --palette
  genimage2:       --size --width --height --stripeHeight --vertical --colorDrift --splitShift --palette
  randomlines:     --flipInterval --jumpInterval --smearInterval --reverseChance --vertical
  glitchshapes:    --mode=channelDrift|lines|shapes --lines --div --limits=a,b,c --byteShift=0..3
  slitscanshapes:  --mode=strips|squares --squares --div --freezeScanline --unalignedBytes
  interlace:       --fileOne --fileTwo --pattern=bands|scanlines|checker|glitchJump --bandHeight --flipSecond --offsetY --mixRatio
  pixelsort:       --metric=brightness|hue|saturation|red|green|blue --lowThreshold --highThreshold --reverse --vertical
  rgbsplit:        --redX --redY --greenX --greenY --blueX --blueY --bandJitter --bandSize
  bitcrush:        --bytePhase=0..3 --bitDepth=1..8 --xorMask=0..255 --tearAmount=0..1
  waveshear:       --waveform=sine|triangle|square|sawtooth|noise --amplitude --frequency --phase --edgeMode=wrap|clamp --vertical
  blockscramble:   --cols --rows --chaos=0..1 --allowFlip --channelSwap
  databend:        --echoOffsetX --echoOffsetY --feedback=0..0.95 --mode=screen|xor|difference|max --smearChance=0..1
  channelshifter:  --manualChannels --rX/rY --gX/gY --bX/bY --cX/cY --mX/mY --yX/yY --kX/kY --r2X/r2Y --g2X/g2Y --b2X/b2Y --<ch>Transform=none|rotate180|flipH|flipV --<ch>Invert --rgbPass --cmykPass --rgb2Pass --rgbShift --cmykShift --rgb2Shift --deleteBlack --blackStrength --rotate180Chance --flipColorChance --randomHue --hueJitter --hueShift1/2/3 --regionMode=full|rect|ellipse|strips|multiRect --regionX/Y/W/H --regionCount --regionFeather --invertRegion (alias: channelalchemy)
`);
}

function resolveInputPath(fileArg) {
	if (!fileArg) return null;
	if (fs.existsSync(fileArg)) return fileArg;
	const inInput = path.join(INPUT_DIR, fileArg);
	if (fs.existsSync(inInput)) return inInput;
	throw new Error(`Input file not found: "${fileArg}" (checked direct path and ${INPUT_DIR})`);
}

function loadJpeg(filePath) {
	const buf = fs.readFileSync(filePath);
	return jpeg.decode(buf, { useTArray: false });
}

function parseLooseArgs(argv) {
	const opts = {};
	for (let i = 0; i < argv.length; i++) {
		const token = argv[i];
		if (!token.startsWith('--')) continue;
		const stripped = token.slice(2);
		const eqIdx = stripped.indexOf('=');
		let key, rawVal;
		if (eqIdx !== -1) {
			key = stripped.slice(0, eqIdx);
			rawVal = stripped.slice(eqIdx + 1);
		} else {
			key = stripped;
			const next = argv[i + 1];
			if (next !== undefined && !next.startsWith('--')) {
				rawVal = next;
				i++;
			} else {
				rawVal = 'true';
			}
		}
		if (rawVal === 'true') opts[key] = true;
		else if (rawVal === 'false') opts[key] = false;
		else if (rawVal !== '' && !Number.isNaN(Number(rawVal)) && !key.toLowerCase().includes('file') && key !== 'out' && key !== 'limits') {
			opts[key] = Number(rawVal);
		} else {
			opts[key] = rawVal;
		}
	}
	return opts;
}

function main() {
	const args = parseLooseArgs(process.argv.slice(2));

	if (args.help || args.h) {
		printHelp();
		return;
	}

	if (args.list) {
		console.log('\nAvailable GlitchLab Effects:\n');
		for (const [id, meta] of Object.entries(EFFECTS)) {
			console.log(`  ${id.padEnd(16)} [${meta.category.padEnd(9)}] ${meta.description}`);
		}
		console.log('\nAvailable Presets (--preset=<name>):\n');
		for (const [id, preset] of Object.entries(PRESETS)) {
			console.log(`  ${id.padEnd(16)} ${preset.description}`);
		}
		console.log('');
		return;
	}

	let presetSteps = null;
	let labelNames = [];
	if (args.preset) {
		const preset = PRESETS[args.preset];
		if (!preset) {
			console.error(`Error: Unknown preset "${args.preset}". Run with --list to see available presets.`);
			process.exit(1);
		}
		presetSteps = preset.steps;
		labelNames = [args.preset];
	} else {
		const pipelineNames = args.pipeline
			? String(args.pipeline).split('|').map((s) => s.trim()).filter(Boolean)
			: [args.process || 'genimage'];

		for (const name of pipelineNames) {
			if (!EFFECTS[name]) {
				console.error(`Error: Unknown effect "${name}". Run with --list to see available effects.`);
				process.exit(1);
			}
		}
		presetSteps = pipelineNames.map((effect) => ({ effect, options: {} }));
		labelNames = pipelineNames;
	}

	const firstMeta = EFFECTS[presetSteps[0].effect];
	const primaryFileArg = args.file || args.fileOne || (firstMeta.category !== 'generator' ? 'demo.jpg' : null);
	const secondaryFileArg = args.fileTwo || (presetSteps.some((s) => s.effect === 'interlace') ? 'demo2.jpg' : null);

	const primaryImg = primaryFileArg ? loadJpeg(resolveInputPath(primaryFileArg)) : null;
	const secondaryImg = secondaryFileArg ? loadJpeg(resolveInputPath(secondaryFileArg)) : null;

	const batch = Math.max(1, Number(args.batch || 1));
	const baseSeed = args.seed !== undefined ? Number(args.seed) : (1 + Math.floor(Math.random() * 5_000_000));
	const quality = Math.max(1, Math.min(100, Number(args.quality || 95)));

	fs.mkdirSync(OUTPUT_DIR, { recursive: true });

	for (let b = 0; b < batch; b++) {
		const seed = baseSeed + b;
		const t0 = performance.now();
		const builtSteps = presetSteps.map((step, idx) => {
			let randOpts = {};
			if (args.randomizeParams && (step.effect === 'channelshifter' || step.effect === 'channelalchemy')) {
				randOpts = randomChannelShifterParams(createRng(seed + idx * 104729));
			}
			return {
				...step,
				options: { ...step.options, ...randOpts, ...args, seed: seed + idx * 7919 }
			};
		});

		const result = builtSteps.length === 1
			? runEffect(builtSteps[0].effect, primaryImg, builtSteps[0].options, secondaryImg)
			: runPipeline(primaryImg, builtSteps, secondaryImg);

		const encoded = jpeg.encode({
			data: result.data,
			width: result.width,
			height: result.height
		}, quality);

		const label = labelNames.join('_');
		const outPath = (args.out && batch === 1)
			? args.out
			: path.join(OUTPUT_DIR, `glitch_${label}_s${seed}_${Date.now()}.jpg`);

		fs.writeFileSync(outPath, encoded.data);
		const elapsed = (performance.now() - t0).toFixed(1);
		console.log(`Rendered ${result.width}x${result.height} [${labelNames.join(' -> ')}] (seed=${seed}) in ${elapsed}ms -> ${outPath}`);
	}
}

if (require.main === module) {
	try {
		main();
	} catch (err) {
		console.error(`Error: ${err.message}`);
		process.exit(1);
	}
}

module.exports = { main };
