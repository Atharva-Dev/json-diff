{ spawnSync } = require 'child_process'
fs = require 'fs'
Path = require 'path'
assert = require 'assert'

CLI_PATH = Path.join(__dirname, '..', 'bin', 'json-diff.js')
TEMP_DIR = Path.join(__dirname, 'temp')

# Helper to run CLI and capture result
runCli = (args) ->
  result = spawnSync 'node', [CLI_PATH, args...],
    encoding: 'utf8'
    env: { ...process.env, NO_COLOR: '1' }
  {
    stdout: result.stdout
    stderr: result.stderr
    exitCode: result.status
  }

# Setup and teardown for temp files
setupTempData = ->
  unless fs.existsSync(TEMP_DIR)
    fs.mkdirSync TEMP_DIR, { recursive: true }

cleanupTempData = ->
  files = ['valid1.json', 'valid2.json', 'invalid.json']
  for file in files
    filePath = Path.join(TEMP_DIR, file)
    if fs.existsSync(filePath)
      fs.unlinkSync filePath

describe 'CLI error handling', ->

  before ->
    setupTempData()

  after ->
    cleanupTempData()

  describe 'file not found errors', ->

    it 'should exit with code 1 when first file does not exist', ->
      result = runCli ['/nonexistent/file1.json', '/nonexistent/file2.json']
      assert.strictEqual result.exitCode, 1
      assert.ok result.stderr.includes('Error reading file')
      assert.ok result.stderr.includes('/nonexistent/file1.json')

    it 'should exit with code 1 when second file does not exist', ->
      file1 = Path.join(TEMP_DIR, 'valid1.json')
      fs.writeFileSync file1, '{"a": 1}'
      result = runCli [file1, '/nonexistent/file2.json']
      assert.strictEqual result.exitCode, 1
      assert.ok result.stderr.includes('Error reading file')
      assert.ok result.stderr.includes('/nonexistent/file2.json')

    it 'should include ENOENT in error message for missing file', ->
      result = runCli ['/nonexistent/file.json', '/another/missing.json']
      assert.strictEqual result.exitCode, 1
      assert.ok result.stderr.includes('ENOENT') or result.stderr.includes('no such file')

  describe 'JSON parse errors', ->

    it 'should exit with code 1 when first file contains invalid JSON', ->
      file1 = Path.join(TEMP_DIR, 'invalid.json')
      file2 = Path.join(TEMP_DIR, 'valid2.json')
      fs.writeFileSync file1, '{ invalid json }'
      fs.writeFileSync file2, '{"a": 1}'
      result = runCli [file1, file2]
      assert.strictEqual result.exitCode, 1
      assert.ok result.stderr.includes('Error parsing JSON')
      assert.ok result.stderr.includes('invalid.json')

    it 'should exit with code 1 when second file contains invalid JSON', ->
      file1 = Path.join(TEMP_DIR, 'valid1.json')
      file2 = Path.join(TEMP_DIR, 'invalid.json')
      fs.writeFileSync file1, '{"a": 1}'
      fs.writeFileSync file2, '{ not valid json }'
      result = runCli [file1, file2]
      assert.strictEqual result.exitCode, 1
      assert.ok result.stderr.includes('Error parsing JSON')
      assert.ok result.stderr.includes('invalid.json')

    it 'should provide meaningful error for truncated JSON', ->
      file1 = Path.join(TEMP_DIR, 'invalid.json')
      file2 = Path.join(TEMP_DIR, 'valid2.json')
      fs.writeFileSync file1, '{"a": 1, "b":'
      fs.writeFileSync file2, '{"a": 1}'
      result = runCli [file1, file2]
      assert.strictEqual result.exitCode, 1
      assert.ok result.stderr.includes('Error parsing JSON')

    it 'should handle empty file as invalid JSON', ->
      file1 = Path.join(TEMP_DIR, 'invalid.json')
      file2 = Path.join(TEMP_DIR, 'valid2.json')
      fs.writeFileSync file1, ''
      fs.writeFileSync file2, '{"a": 1}'
      result = runCli [file1, file2]
      assert.strictEqual result.exitCode, 1
      assert.ok result.stderr.includes('Error parsing JSON')

  describe 'successful execution', ->

    it 'should exit with code 0 when both files are valid JSON with differences', ->
      file1 = Path.join(TEMP_DIR, 'valid1.json')
      file2 = Path.join(TEMP_DIR, 'valid2.json')
      fs.writeFileSync file1, '{"a": 1}'
      fs.writeFileSync file2, '{"a": 2}'
      result = runCli [file1, file2]
      assert.strictEqual result.exitCode, 0
      assert.strictEqual result.stderr, ''

    it 'should exit with code 0 when both files are identical', ->
      file1 = Path.join(TEMP_DIR, 'valid1.json')
      file2 = Path.join(TEMP_DIR, 'valid2.json')
      fs.writeFileSync file1, '{"a": 1}'
      fs.writeFileSync file2, '{"a": 1}'
      result = runCli [file1, file2]
      assert.strictEqual result.exitCode, 0
      assert.strictEqual result.stderr, ''

  describe 'argument errors', ->

    it 'should exit with non-zero code when no arguments provided', ->
      result = runCli []
      assert.notStrictEqual result.exitCode, 0

    it 'should exit with non-zero code when only one file provided', ->
      file1 = Path.join(TEMP_DIR, 'valid1.json')
      fs.writeFileSync file1, '{"a": 1}'
      result = runCli [file1]
      assert.notStrictEqual result.exitCode, 0
