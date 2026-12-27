'use strict';
const jpeg = require('jpeg-js');
const { runEffect } = require('./engine');

class ImageGenerate2 {
	constructor(args = {}) {
		this.args = args;
	}
	async render() {
		const res = runEffect('genimage2', null, this.args);
		return jpeg.encode(res, 95);
	}
}

module.exports = ImageGenerate2;
