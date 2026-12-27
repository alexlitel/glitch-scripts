'use strict';
const fs = require('node:fs');
const path = require('node:path');
const jpeg = require('jpeg-js');
const { runEffect } = require('./engine');

const randomLines = async (args = {}) => {
	const file = path.join(__dirname, '../input/', args.file || 'demo.jpg');
	const img = jpeg.decode(fs.readFileSync(file));
	const res = runEffect('randomlines', img, args);
	return jpeg.encode(res, 95);
};

module.exports = randomLines;
