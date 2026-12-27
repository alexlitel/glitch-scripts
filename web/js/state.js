'use strict';

// ============================================================================
// CHANNEL SHIFTER — App State Schema, Presets & Randomizers
// ============================================================================

window.ChannelShifterState = (function () {
  const CHANNEL_DEFS = {
    rgb: [
      { key: 'r', name: 'Red', color: '#ff2a2a' },
      { key: 'g', name: 'Green', color: '#00c853' },
      { key: 'b', name: 'Blue', color: '#2962ff' }
    ],
    cmyk: [
      { key: 'c', name: 'Cyan', color: '#00c4ff' },
      { key: 'm', name: 'Magenta', color: '#ff007f' },
      { key: 'y', name: 'Yellow', color: '#ffe600' },
      { key: 'k', name: 'Black (K)', color: '#111111' }
    ],
    rgb2: [
      { key: 'r2', name: 'Red #2', color: '#ff2a2a' },
      { key: 'g2', name: 'Green #2', color: '#00c853' },
      { key: 'b2', name: 'Blue #2', color: '#2962ff' }
    ]
  };

  function defaultChannels() {
    return {
      r:  { dx: 45,  dy: -20, transform: 'none', invert: false },
      g:  { dx: -30, dy: 25,  transform: 'none', invert: false },
      b:  { dx: 15,  dy: -40, transform: 'none', invert: false },
      c:  { dx: -55, dy: 15,  transform: 'none', invert: false },
      m:  { dx: 40,  dy: 35,  transform: 'none', invert: false },
      y:  { dx: -25, dy: -50, transform: 'none', invert: false },
      k:  { dx: 0,   dy: 0,   transform: 'none', invert: false },
      r2: { dx: 20,  dy: 10,  transform: 'none', invert: false },
      g2: { dx: -15, dy: -10, transform: 'none', invert: false },
      b2: { dx: 10,  dy: 20,  transform: 'none', invert: false }
    };
  }

  function defaultState() {
    return {
      manualChannels: false,
      seed: 42109,
      rgbPass: true,
      cmykPass: true,
      rgb2Pass: true,
      rgbShift: 18,
      cmykShift: 20,
      rgb2Shift: 12,
      deleteBlack: true,
      blackStrength: 100,
      rotate180Chance: 25,
      flipColorChance: 15,
      randomHue: true,
      hueJitter: 45,
      hueShift1: 0,
      hueShift2: 0,
      hueShift3: 0,
      blockify: false,
      blockifyGrid: 8,
      blockifyChaos: 65,
      channels: defaultChannels()
    };
  }

  const PRESETS = [
    {
      name: 'CMYK NO-BLACK',
      desc: 'RGB»CMYK(-K)»RGB',
      patch: { manualChannels: false, rgbPass: true, cmykPass: true, rgb2Pass: true, rgbShift: 18, cmykShift: 22, rgb2Shift: 10, deleteBlack: true, rotate180Chance: 25, flipColorChance: 12, randomHue: true, hueJitter: 45 }
    },
    {
      name: 'RISO MISPRINT',
      desc: 'TIGHT CMY PLATES',
      patch: { manualChannels: false, rgbPass: false, cmykPass: true, rgb2Pass: false, cmykShift: 6, deleteBlack: true, rotate180Chance: 0, flipColorChance: 0, randomHue: true, hueJitter: 20 }
    },
    {
      name: '180° GHOST',
      desc: 'FLIPPED DOUBLE EXP',
      patch: { manualChannels: false, rgbPass: true, cmykPass: true, rgb2Pass: true, rgbShift: 20, cmykShift: 24, rgb2Shift: 14, deleteBlack: true, rotate180Chance: 65, flipColorChance: 20, randomHue: true, hueJitter: 70 }
    },
    {
      name: 'ACID OFFSET',
      desc: 'WIDE WRAP + HUE',
      patch: { manualChannels: false, rgbPass: true, cmykPass: true, rgb2Pass: true, rgbShift: 34, cmykShift: 36, rgb2Shift: 22, deleteBlack: true, rotate180Chance: 35, flipColorChance: 30, randomHue: true, hueJitter: 140 }
    },
    {
      name: 'MANUAL NUDGE',
      desc: 'EXACT PX SLIDERS',
      patch: { manualChannels: true, rgbPass: true, cmykPass: true, rgb2Pass: false, deleteBlack: true, hueShift1: 0, hueShift2: 18, hueShift3: 0 }
    },
    {
      name: 'SOLARIZED K',
      desc: 'INVERT + K KEPT',
      patch: { manualChannels: false, rgbPass: true, cmykPass: true, rgb2Pass: true, rgbShift: 14, cmykShift: 18, rgb2Shift: 8, deleteBlack: false, blackStrength: 95, rotate180Chance: 15, flipColorChance: 55, randomHue: true, hueJitter: 110 }
    }
  ];

  function randomSeed() {
    return 1 + Math.floor(Math.random() * 5_000_000);
  }

  function randomParams(base) {
    const rgbPass = Math.random() < 0.9;
    let cmykPass = Math.random() < 0.95;
    const rgb2Pass = Math.random() < 0.75;
    if (!rgbPass && !cmykPass && !rgb2Pass) cmykPass = true;
    const deleteBlack = Math.random() < 0.65;
    const randomHue = Math.random() < 0.7;
    return {
      ...base,
      manualChannels: false,
      rgbPass,
      cmykPass,
      rgb2Pass,
      rgbShift: 5 + Math.floor(Math.random() * 34),
      cmykShift: 5 + Math.floor(Math.random() * 34),
      rgb2Shift: 3 + Math.floor(Math.random() * 25),
      deleteBlack,
      blackStrength: deleteBlack ? 0 : (25 + Math.floor(Math.random() * 100)),
      rotate180Chance: Math.floor(Math.random() * 55),
      flipColorChance: Math.floor(Math.random() * 35),
      randomHue,
      hueJitter: 15 + Math.floor(Math.random() * 125),
      hueShift1: randomHue ? 0 : (Math.floor(Math.random() * 361) - 180),
      hueShift2: randomHue ? 0 : (Math.floor(Math.random() * 361) - 180),
      hueShift3: randomHue ? 0 : (Math.floor(Math.random() * 361) - 180)
    };
  }

  function describePipeline(params) {
    const stages = [];
    if (params.blockify) stages.push('BLOCKIFY');
    if (params.rgbPass) stages.push('RGB');
    if (params.cmykPass) stages.push(params.deleteBlack ? 'CMYK [-K]' : 'CMYK');
    if (params.rgb2Pass) stages.push('RGB');
    return stages.length ? stages.join(' » ') : 'BYPASS';
  }

  return {
    CHANNEL_DEFS,
    defaultChannels,
    defaultState,
    PRESETS,
    randomSeed,
    randomParams,
    describePipeline
  };
})();
