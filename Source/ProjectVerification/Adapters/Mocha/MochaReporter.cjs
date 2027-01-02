'use strict';

const fs = require('node:fs');
const path = require('node:path');

// Mocha constructs this reporter after loading test files and before running them.
module.exports = class MochaReporter {
    constructor(runner, options) {
        if (options.parallel || options.delay || options.grep || options.invert || options.dryRun) {
            throw new Error('Hosted verification requires a single serial Mocha runner with file-only selection.');
        }
        const resultPath = process.env.PROJECT_VERIFICATION_RESULT;
        const normalize = file => {
            const absolute = path.resolve(file);
            return process.platform === 'win32' ? absolute.toLowerCase() : absolute;
        };
        const selection = JSON.parse(process.env.PROJECT_VERIFICATION_MOCHA_FILES);
        const selected = new Set(selection.map(normalize));
        const registered = options.files.map(normalize);
        if (registered.length !== selection.length || new Set(registered).size !== selection.length ||
            !registered.every(file => selected.has(file))) {
            throw new Error('Mocha did not register the exact requested selection.');
        }
        const files = new Map();
        const pending = new Set();
        const counts = { discovered: 0, passed: 0, failed: 0, skipped: 0, notRun: 0 };
        runner.suite.eachTest(test => {
            if (!test.file || !selected.has(normalize(test.file))) {
                throw new Error('Mocha loaded a test outside the requested selection.');
            }
            files.set(normalize(test.file), path.resolve(test.file));
            pending.add(test);
        });
        counts.discovered = pending.size;
        if (runner.suite.hasOnly() || runner.total !== counts.discovered) {
            throw new Error('Hosted verification requires all tests in the selected files.');
        }
        if (files.size !== selected.size && counts.discovered !== 0) {
            throw new Error('Mocha did not discover tests in every selected file.');
        }

        const failures = [];
        let omittedDiagnostics = 0;
        let executionError = false;
        const record = (test, outcome) => {
            // Mocha 11 clones retries and links each clone to the original test.
            if (pending.delete(test.retriedTest() || test)) counts[outcome]++;
            else executionError = true;
        };
        runner.on('pass', test => record(test, 'passed'));
        runner.on('pending', test => record(test, 'skipped'));
        runner.on('fail', (runnable, error) => {
            console.error(error.stack || String(error));
            if (runnable.type === 'test') record(runnable, 'failed');
            else executionError = true;
            if (failures.length >= 5) {
                omittedDiagnostics++;
                return;
            }
            failures.push({
                message: String(error.message || error).slice(0, 240),
                name: runnable.fullTitle().slice(0, 160),
                path: runnable.file?.slice(0, 512)
            });
        });
        runner.once('end', () => {
            counts.notRun = pending.size;
            const success = runner.failures === 0;
            fs.writeFileSync(resultPath, JSON.stringify({
                files: [...files.values()], counts, success, executionError, failures, omittedDiagnostics
            }), { flag: 'wx' });
        });
    }
};
