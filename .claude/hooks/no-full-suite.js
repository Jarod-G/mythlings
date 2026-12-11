// PreToolUse hook: refuse running the whole GUT suite locally (CI runs it).
let raw = '';
process.stdin.on('data', (c) => (raw += c));
process.stdin.on('end', () => {
  let cmd = '';
  try { cmd = JSON.parse(raw).tool_input.command || ''; } catch (e) { process.exit(0); }
  if (cmd.includes('gut_cmdln') && !cmd.includes('-gtest=')) {
    process.stderr.write(
      'Blocked: full GUT suite is CI only. Run only touched files: ' +
      '$G --headless -s addons/gut/gut_cmdln.gd -gexit -gconfig= -gtest=res://tests/<path>/test_x.gd ' +
      '(godot-tests skill).\n');
    process.exit(2);
  }
  process.exit(0);
});
