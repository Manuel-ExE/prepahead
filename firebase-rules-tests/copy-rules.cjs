const fs = require('node:fs');
const path = require('node:path');

const source = path.resolve(__dirname, '../apps/mobile/firestore.rules');
const target = path.resolve(__dirname, 'firestore.rules');
fs.copyFileSync(source, target);
console.log('Copied the canonical Firestore rules into the emulator test project.');
