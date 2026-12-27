'use strict';
const fs = require('node:fs');
const path = require('node:path');
const jpeg = require('jpeg-js');
const { runEffect } = require('./engine');

class GlitchShapes {
	constructor(args = {}) {
		this.args = { file: 'demo.jpg', div: 13, ...args };
	}
	async render() {
		const buf = fs.readFileSync(path.join(__dirname, '../input/', this.args.file));
		const img = jpeg.decode(buf);
		const res = runEffect('glitchshapes', img, this.args);
		return jpeg.encode(res, 95);
	}
}

module.exports = GlitchShapes;
