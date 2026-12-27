'use strict';
const fs = require('node:fs');
const path = require('node:path');
const jpeg = require('jpeg-js');
const { runEffect } = require('./engine');

const multiInterlace = async (args = {}) => {
	const imgA = jpeg.decode(fs.readFileSync(path.join(__dirname, '../input/', args.fileOne || 'demo.jpg')));
	const imgB = jpeg.decode(fs.readFileSync(path.join(__dirname, '../input/', args.fileTwo || 'demo2.jpg')));
	const res = runEffect('interlace', imgA, args, imgB);
	return jpeg.encode(res, 95);
};

module.exports = multiInterlace;
