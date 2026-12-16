import resolve from '@rollup/plugin-node-resolve';
import terser from '@rollup/plugin-terser';
export default {input: 'viewer.js', output: {file: process.env.OUT, format: 'iife', compact: true}, plugins: [resolve(), terser({format: {comments: false}})]};
