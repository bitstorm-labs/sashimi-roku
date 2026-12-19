// Every Task component under components/tasks must be one MainScene's reaper
// stops (source/utils/ScreenTasks.bs taskTypes): a task type it doesn't know
// parks in wait() after its screen is gone and keeps that screen alive.
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');
const dir = path.join(root, 'components', 'tasks');
const src = fs.readFileSync(path.join(root, 'source', 'utils', 'ScreenTasks.bs'), 'utf8');
const listed = new Set();
const m = src.match(/function taskTypes\(\)[\s\S]*?return \{([^}]*)\}/);
if (m) for (const part of m[1].split(',')) listed.add(part.split(':')[0].trim());

let failed = false;
for (const f of fs.readdirSync(dir).filter((f) => f.endsWith('.xml'))) {
    const xml = fs.readFileSync(path.join(dir, f), 'utf8');
    const c = xml.match(/<component\s+name="([^"]+)"\s+extends="Task"/);
    if (!c) continue;
    if (!listed.has(c[1])) {
        console.error(`tasks: ${c[1]} is a Task the screen reaper doesn't stop (add it to ScreenTasks.taskTypes)`);
        failed = true;
    }
}
if (failed) process.exit(1);
console.log('tasks: every Task component is reaped');
