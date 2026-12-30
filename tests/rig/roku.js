// The task-thread test harness (#391): runs one tests/rig/*Tests.brs with the
// whole staged app loaded, so a test drives the real components -- MainScene,
// MediaDetailScreen, PlayerScreen and the JellyfinApi task -- and answers
// their HTTP requests from a script.
//
// @rokucommunity/brs runs the BrightScript and the SceneGraph XML. What it
// lacks is added here through its own extension points: roUrlTransfer with
// canned answers, the registry (in memory), a describable device, a clock
// that only moves when something waits, Task nodes, and Video and the other
// built-in nodes as plain field holders. Nothing in the app is replaced.
//
// The test talks to it through CreateObject("roTestRig"), see rigMethods.
const path = require('path');
const brs = require('@rokucommunity/brs');
const { ReturnValue } = require('@rokucommunity/brs/lib/parser').Stmt;
const json = require('@rokucommunity/brs/lib/stdlib/Json');

const T = brs.types;
const { ValueKind: Kind, BrsInvalid, BrsString, BrsBoolean, Int32, RoAssociativeArray, RoArray } = T;
const invalid = BrsInvalid.Instance;
const root = path.resolve(__dirname, '..', '..');

const str = (s) => new BrsString(String(s));
const text = (v) => (v === undefined || v === invalid ? '' : String(v.getValue ? v.getValue() : v));
const get = (aa, key) => { const v = aa.get(str(key)); return v === invalid ? undefined : v; };
const num = (v, fallback) => (v === undefined ? fallback : Number(v.getValue()));

// A method that takes what it is given: kinds are one letter per argument
// (s string, i integer, b boolean, o object, d dynamic).
const kinds = { s: Kind.String, i: Kind.Int32, b: Kind.Boolean, o: Kind.Object, d: Kind.Dynamic };
function method(name, args, impl) {
    return new T.Callable(name, {
        signature: { args: [...args].map((k, i) => new T.StdlibArgument(`a${i}`, kinds[k])), returns: Kind.Dynamic },
        impl: (interpreter, ...given) => impl(interpreter, ...given) ?? invalid,
    });
}
class Component extends T.BrsComponent {
    constructor(name, methods) {
        super(name);
        this.kind = Kind.Object;
        this.registerMethods({ [`if${name}`]: methods.map(([n, args, impl]) => method(n, args, impl)) });
    }
    equalTo() { return BrsBoolean.False; }
    toString() { return `<Component: ${this.getComponentName()}>`; }
}

// brs's FormatJson escapes nothing and refuses a value that appears twice
// (DeviceProfile's shared lists), so request bodies came out empty.
function toJson(v) {
    if (v === invalid || v instanceof T.RoInvalid) return 'null';
    if (T.isStringComp(v)) return JSON.stringify(v.getValue());
    if (v instanceof RoArray) return `[${v.getElements().map(toJson).join(',')}]`;
    if (v instanceof RoAssociativeArray) return `{${v.getElements().map((k) => `${JSON.stringify(k.value)}:${toJson(v.get(k))}`).join(',')}}`;
    if (T.isBrsNumber(v) || T.isBrsBoolean(v)) return v.toString();
    if (v.unbox) return toJson(v.unbox());
    throw new Error(`FormatJson: ${v}`);
}
json.FormatJson = new T.Callable('FormatJson', {
    signature: { args: [new T.StdlibArgument('x', Kind.Dynamic), new T.StdlibArgument('flags', Kind.Dynamic, new Int32(0))], returns: Kind.Dynamic },
    impl: (_, x) => str(toJson(x)),
});

// brs reads every array written in XML (translation="[80, 60]") as empty.
const fieldTypes = require('@rokucommunity/brs/lib/brsTypes/BrsType');
const { getBrsValueFromFieldType } = fieldTypes;
fieldTypes.getBrsValueFromFieldType = (type, value) => {
    if (typeof value !== 'string' || !/^(ro)?array$/i.test(type)) return getBrsValueFromFieldType(type, value);
    return new RoArray((value.match(/-?[\d.]+/g) || []).map((n) => new T.Float(Number(n))));
};

// ---------- the clock ----------
// Waits cost no real time: the clock jumps to the next answer or the timeout.
let now = 0;
class Timespan extends Component {
    constructor() {
        super('roTimespan', [
            ['mark', '', () => { this.since = now; }],
            ['totalMilliseconds', '', () => new Int32(now - this.since)],
            ['totalSeconds', '', () => new Int32(Math.floor((now - this.since) / 1000))],
        ]);
        this.since = now;
    }
}

// Every call brs makes copies the whole module and global function tables, which
// with the app loaded was nine tenths of a run. Shared until written instead.
const { Environment, Scope } = require('@rokucommunity/brs/lib/interpreter/Environment');
const { define, remove } = Environment.prototype;
Environment.prototype.createSubEnvironment = function share(includeModuleScope = true) {
    this.shared = true;
    return Object.assign(Object.create(Environment.prototype), {
        global: this.global,
        module: includeModuleScope ? this.module : new Map(),
        function: new Map(),
        mPointer: this.mPointer,
        rootM: this.rootM,
        mockObjects: this.mockObjects,
        unscopedMockFunctions: this.unscopedMockFunctions,
        scopedMockFunctions: includeModuleScope ? this.scopedMockFunctions : new Map(),
        focusedNode: this.focusedNode,
        nodeDefMap: this.nodeDefMap,
        hostNode: this.hostNode,
        shared: true,
    });
};
for (const [name, original] of Object.entries({ define, remove })) {
    Environment.prototype[name] = function write(...args) {
        const local = name === 'define' ? args[0] === Scope.Function : (args[1] ?? Scope.Function) === Scope.Function;
        if (!local && this.shared) {
            this.global = new Map(this.global);
            this.module = new Map(this.module);
            this.shared = false;
        }
        return original.apply(this, args);
    };
}

// Thrown out of a task's idle wait(0): on a Roku the thread sleeps there.
class Parked extends Error {}

T.RoMessagePort.prototype.wait = function wait(_, ms) {
    const due = this.due || [];
    due.sort((a, b) => a.at - b.at);
    if (due.length && (ms === 0 || due[0].at <= now + ms)) {
        const next = due.shift();
        now = Math.max(now, next.at);
        if (next.meanwhile) for (const [k, v] of next.meanwhile.elements) T.mGlobal.set(str(k), v);
        return next.event;
    }
    if (ms === 0) throw new Parked('idle');
    now += ms;
    return invalid;
};

// ---------- HTTP ----------
let routes = [];
let sent = [];
let unexpected = [];
let transfers = 0;

// The answer scripted for this request: the most specific route's. Its answers
// are used in order and the last one repeats. A request nobody scripted is
// answered with a 500 and listed by unexpected().
function answerTo(req) {
    const route = routes.filter((r) => r.method === req.method && req.url.includes(r.part)).sort((a, b) => b.part.length - a.part.length)[0];
    if (!route) {
        unexpected.push(`${req.method} ${req.url}`);
        return { code: 500, body: '', afterMs: 0 };
    }
    return route.answers.length > 1 ? route.answers.shift() : route.answers[0];
}

class UrlEvent extends Component {
    constructor(id, answer) {
        super('roUrlEvent', [
            ['getInt', '', () => new Int32(1)],
            ['getSourceIdentity', '', () => new Int32(id)],
            ['getResponseCode', '', () => new Int32(answer.code)],
            ['getFailureReason', '', () => str(answer.code < 0 ? 'failed' : 'OK')],
            ['getString', '', () => str(answer.body)],
            ['getResponseHeadersArray', '', () => new RoArray([])],
        ]);
    }
}

class UrlTransfer extends Component {
    constructor() {
        super('roUrlTransfer', [
            ['getIdentity', '', () => new Int32(this.id)],
            ['setMessagePort', 'o', (_, port) => { this.port = port; }],
            ['setUrl', 's', (_, url) => { this.url = url.value; }],
            ['setRequest', 's', (_, verb) => { this.verb = verb.value; }],
            ['addHeader', 'ss', (_, k, v) => { this.headers[k.value] = v.value; return BrsBoolean.True; }],
            ['enableEncodings', 'b', () => BrsBoolean.True],
            ['setCertificatesFile', 's', () => BrsBoolean.True],
            ['retainBodyOnError', 'b', () => BrsBoolean.True],
            // roUrlTransfer.Escape leaves only the RFC 3986 unreserved set.
            ['escape', 's', (_, s) => str(encodeURIComponent(s.value).replace(/[!'()*]/g, (c) => `%${c.charCodeAt(0).toString(16).toUpperCase()}`))],
            ['asyncGetToString', '', () => this.start('GET', '')],
            ['asyncPostFromString', 's', (_, body) => this.start('POST', body.value)],
            // The avatar's file download: never starts, which the app allows for.
            ['asyncGetToFile', 's', () => BrsBoolean.False],
            ['asyncCancel', '', () => {
                if (this.event) this.port.due = this.port.due.filter((d) => d.event !== this.event);
                return BrsBoolean.True;
            }],
        ]);
        this.id = ++transfers;
        this.headers = {};
    }
    start(verb, body) {
        const req = { method: this.verb || verb, url: this.url, headers: this.headers, body };
        sent.push(req);
        const answer = answerTo(req);
        if (answer.never) return BrsBoolean.True;
        this.event = new UrlEvent(this.id, answer);
        (this.port.due ||= []).push({ at: now + answer.afterMs, event: this.event, meanwhile: answer.meanwhile });
        return BrsBoolean.True;
    }
}

// ---------- the registry ----------
// Unlimited unless a test says how much it holds (rig.room), counted as
// Roku can store it at worst: every byte of the names, keys and values, and
// 4 more for each key. As measured on a Roku (OS 16.0.4): a Write past the
// limit says true and stays in memory, where every section and thread sees it;
// Flush says false, and so does every later one of any section until it fits
// again. With 0 to 3 bytes left Flush says true and stores nothing; whether a
// read then shows it differs, so rig.forgets(true) makes it the other way.
let registry = {}, stored = {}, room = Infinity, reads = 0, flushes = 0, refused = '', refusedFlush = '', meanwhile = null, forgets = false;
const copy = (o) => JSON.parse(JSON.stringify(o));
const bytes = (s) => Buffer.byteLength(s, 'utf8');
const used = () => Object.entries(registry).filter(([, sec]) => Object.keys(sec).length).reduce((sum, [name, sec]) => sum + bytes(name)
    + Object.entries(sec).reduce((n, [k, v]) => n + bytes(k) + bytes(v) + 4, 0), 0);
const flush = (name) => {
    flushes++;
    const left = room - used();
    if (name === refused || name === refusedFlush || left < 0) return false;
    if (left > 3) stored = copy(registry);
    else if (forgets) registry = copy(stored);
    if (meanwhile) {
        const write = meanwhile;
        meanwhile = null;
        write();
    }
    return true;
};
class RegistrySection extends Component {
    constructor(name) {
        const sec = () => (registry[name] ||= {});
        super('roRegistrySection', [
            ['read', 's', (_, k) => { reads++; return str(sec()[k.value] ?? ''); }],
            ['write', 'ss', (_, k, v) => {
                if (name === refused) return BrsBoolean.False;
                sec()[k.value] = v.value;
                return BrsBoolean.True;
            }],
            ['exists', 's', (_, k) => BrsBoolean.from(k.value in sec())],
            ['delete', 's', (_, k) => { if (name !== refused) delete sec()[k.value]; return BrsBoolean.from(name !== refused); }],
            ['getKeyList', '', () => new RoArray(Object.keys(sec()).map(str))],
            ['flush', '', () => BrsBoolean.from(flush(name))],
        ]);
    }
}

// ---------- the device ----------
// A 1080p Roku that takes Dolby in stereo out, unless a test says otherwise.
const plainDevice = { audio: ['ac3', 'eac3'], video: ['mpeg4 avc 4.1', 'hevc'], out: 'Stereo', mode: '1080p60', link: 'WiFiConnection' };
let device = { ...plainDevice };
let uuids = 0;
const aa = (o) => T.toAssociativeArray(o);
class DeviceInfo extends T.RoDeviceInfo {
    constructor() {
        super();
        const result = (yes) => aa({ result: yes });
        this.registerMethods({ ifRigDevice: [
            method('canDecodeAudio', 'o', (_, q) => {
                const codec = text(get(q, 'codec'));
                let name = codec === 'aac' && num(get(q, 'chcnt'), 2) > 2 ? 'aac6' : codec;
                if (num(get(q, 'atmos'), 0)) name = 'atmos';
                return result(device.audio.includes(name));
            }),
            method('canDecodeVideo', 'o', (_, q) => {
                const level = text(get(q, 'level'));
                return result(device.video.includes(level ? `${text(get(q, 'codec'))} ${level}` : text(get(q, 'codec'))));
            }),
            method('getAudioOutputChannel', '', () => str(device.out)),
            // What the TV or receiver takes, as Roku lists it.
            method('getAudioDecodeInfo', '', () => aa(device.sink ? { dts: device.sink } : {})),
            method('getVideoMode', '', () => str(device.mode)),
            method('getDisplayProperties', '', () => {
                const takes = (name) => (device.hdr || []).includes(name);
                return aa({ DolbyVision: takes('dv'), Hdr10: takes('hdr10'), Hdr10Plus: takes('hdr10plus'), HLG: takes('hlg') });
            }),
            method('isPassthruCodecActive', '', () => (device.passthru === 'yes' ? BrsBoolean.True : BrsBoolean.False)),
            method('getConnectionType', '', () => str(device.link)),
            method('getRandomUUID', '', () => str(`uuid-${++uuids}`)),
        ] });
    }
}

// ---------- nodes ----------
// Fields only: what a test reads back is what the app wrote.
const plainNodes = {
    MaskGroup: [], Animation: [], FloatFieldInterpolator: [], Vector2DFieldInterpolator: [], ScrollingLabel: [], ButtonGroup: [],
    Audio: [], RowList: [], ScrollableText: [], BusySpinner: [], Button: [],
    StandardMessageDialog: [{ name: 'buttonSelected', type: 'integer', alwaysNotify: true }],
    StandardKeyboardDialog: [], StandardProgressDialog: [], LabelList: [], CheckList: [], Keyboard: [], Video: [
        { name: 'content', type: 'node' }, { name: 'control', type: 'string', alwaysNotify: true },
        { name: 'state', type: 'string', value: 'none', alwaysNotify: true }, { name: 'position', type: 'float', alwaysNotify: true },
        { name: 'duration', type: 'float' }, { name: 'audioTrack', type: 'string' },
        { name: 'errorCode', type: 'integer' }, { name: 'errorMsg', type: 'string' },
        { name: 'audioFormat', type: 'string' }, { name: 'errorInfo', type: 'assocarray' },
        { name: 'currentAudioTrack', type: 'string' }, { name: 'streamingSegment', type: 'assocarray' },
        { name: 'downloadedSegment', type: 'assocarray', alwaysNotify: true },
    ],
    // brs's own Timer has no fire field; a test fires one with `fire = true`.
    Timer: [
        { name: 'control', type: 'string', alwaysNotify: true }, { name: 'repeat', type: 'boolean' },
        { name: 'duration', type: 'float' }, { name: 'fire', type: 'boolean', alwaysNotify: true },
    ],
};
// A Roku drops the audio track set before the content it belongs to.
class Video extends T.Group {
    set(index, value, ...rest) {
        const out = super.set(index, value, ...rest);
        if (index.value.toLowerCase() === 'content') this.set(str('audioTrack'), str(''));
        return out;
    }
}
// Node methods brs doesn't have.
const nodeExtras = {
    signalbeacon: () => method('signalBeacon', 's', () => BrsBoolean.True),
    getscene: (node) => method('getScene', '', () => {
        let top = node;
        while (top.getParent() instanceof T.RoSGNode) top = top.getParent();
        return top;
    }),
};
// brs looks for an id from the root of the tree down, so a screen could find
// another screen's node; a Roku stays inside the component that asks.
function findBelow(node, id) {
    let level = [node];
    while (level.length) {
        const hit = level.find((n) => text(n.get(str('id'))) === id);
        if (hit) return hit;
        level = level.flatMap((n) => n.children).filter((n) => n instanceof T.RoSGNode);
    }
    return invalid;
}
const nodeMethod = T.RoSGNode.prototype.getMethod;
T.RoSGNode.prototype.getMethod = function getMethod(name) {
    if (name.toLowerCase() === 'findnode') return method('findNode', 's', (_, id) => findBelow(this, id.value));
    return nodeMethod.call(this, name) || nodeExtras[name.toLowerCase()]?.(this);
};

const tasks = [];
class Task extends T.RoSGNode {
    constructor(name) {
        super([], name);
        this.registerDefaultFields([
            { name: 'control', type: 'string', alwaysNotify: true },
            { name: 'state', type: 'string', value: 'init' },
            { name: 'functionName', type: 'string' },
        ]);
        // A task's thread takes its requests from a port (taskLoop). Here
        // every write marks the node, and rig.run() runs the loop's start,
        // which reads the field: the latest write of a tick, as on a Roku.
        const scoped = this.getMethod('observeFieldScoped');
        this.appendMethods([new T.Callable('observeFieldScoped', ...scoped.signatures, {
            signature: { args: [new T.StdlibArgument('field', Kind.String), new T.StdlibArgument('port', Kind.Object)], returns: Kind.Dynamic },
            impl: () => BrsBoolean.True,
        })]);
        this.due = false;
        this.running = false;
        this.answers = [];
        tasks.push(this);
    }
    set(index, value, ...rest) {
        // A screen hears an answer on its own thread, once the task has let
        // go of it: never inside the task's own error guard.
        if (this.running && index.value.toLowerCase() === 'response') {
            const kind = value instanceof RoAssociativeArray ? text(get(value, 'kind')) : '';
            if (kind === 'exception') unexpected.push(`${this.nodeSubtype} threw on ${text(get(value, 'action'))}`);
            this.answers.push(value);
            return invalid;
        }
        const out = super.set(index, value, ...rest);
        if (index.value.toLowerCase() === 'request' && value !== invalid) this.due = true;
        return out;
    }
}

T.NodeFactory.addNodeTypes([
    ['Task', (name) => new Task(name)],
    ...Object.entries(plainNodes).map(([type, fields]) => [type, (name) => {
        const node = type === 'Video' ? new Video([], name) : new T.Group([], name);
        node.registerDefaultFields(fields);
        return node;
    }]),
]);

// Call one of a component's own functions, as SceneGraph does.
function callIn(interpreter, node, name, ...args) {
    const def = interpreter.environment.nodeDefMap.get(node.nodeSubtype.toLowerCase());
    return interpreter.inSubEnv((sub) => {
        sub.environment.setM(node.m);
        sub.environment.setRootM(node.m);
        sub.environment.hostNode = node;
        try {
            return sub.getCallableFunction(name).call(sub, ...args);
        } catch (e) {
            if (e instanceof ReturnValue) return e.value || invalid;
            throw e;
        }
    }, def.environment.createSubEnvironment());
}

// Run one task's thread until it goes idle.
function runTask(interpreter, node) {
    node.running = true;
    try {
        callIn(interpreter, node, text(node.get(str('functionName'))));
    } catch (e) {
        if (!(e instanceof Parked)) throw e;
    } finally {
        node.running = false;
    }
    for (const answer of node.answers.splice(0)) node.set(str('response'), answer);
}

// ---------- what a test calls ----------
const rigMethods = [
    // reset(): no routes, requests, stored values, tasks or m.global; a plain device.
    ['reset', '', () => {
        routes = []; sent = []; unexpected = []; registry = {}; stored = {}; room = Infinity; refused = ''; refusedFlush = ''; meanwhile = null; forgets = false; tasks.length = 0;
        device = { ...plainDevice }; process.env.TZ = 'UTC'; said = []; uuids = 0; now = 0;
        T.mGlobal.getFields().clear();
    }],
    // device({ audio, video, out, mode, link, sink }): what differs from the plain one.
    ['device', 'o', (_, o) => {
        for (const [k, v] of o.elements) device[k] = v instanceof RoArray ? v.getElements().map(text) : text(v);
    }],
    // zone(name): the Roku's time zone, UTC unless a test says otherwise.
    ['zone', 's', (_, name) => { process.env.TZ = name.value; }],
    // on(method, part, answers): answers for urls containing part, first
    // match wins. Each is { code, body, afterMs } or { never: true }; body is
    // a string or a value sent as JSON. meanwhile: m.global fields that change
    // just before it arrives.
    ['on', 'sso', (_, verb, part, answers) => {
        const list = answers.getElements().map((a) => {
            const body = get(a, 'body');
            return {
                never: get(a, 'never') !== undefined,
                code: num(get(a, 'code'), 200),
                afterMs: num(get(a, 'afterMs'), 0),
                meanwhile: get(a, 'meanwhile'),
                body: body === undefined || T.isStringComp(body) ? text(body) : toJson(body),
            };
        });
        routes = routes.filter((r) => r.method !== verb.value || r.part !== part.value);
        routes.push({ method: verb.value, part: part.value, answers: list });
    }],
    // run(): every JellyfinApi task with a request answers it, until none is left.
    ['run', '', (interpreter) => {
        for (let i = 0; i < 200; i++) {
            const node = tasks.find((t) => t.due && t.nodeSubtype === 'JellyfinApi' && text(t.get(str('control'))).toLowerCase() === 'run');
            if (!node) return invalid;
            node.due = false;
            runTask(interpreter, node);
        }
        throw new Error('rig.run(): the tasks never went idle');
    }],
    // press(node, key): a remote key, pressed and let go, on that screen.
    ['press', 'os', (interpreter, node, key) => {
        for (const down of [BrsBoolean.True, BrsBoolean.False]) callIn(interpreter, node, 'onKeyEvent', key, down);
    }],
    // call(node, name, args): one of a screen's own functions.
    ['call', 'oso', (interpreter, node, name, args) => callIn(interpreter, node, name.value, ...args.getElements())],
    // sent(part): the requests so far whose url contains part, oldest first.
    ['sent', 's', (_, part) => new RoArray(sent.filter((r) => r.url.includes(part.value)).map((r) => aa({
        method: r.method, url: r.url, body: r.body, headers: aa(r.headers),
    })))],
    ['forget', '', () => { sent = []; }],
    // spoken(): what was handed to the screen reader, one per line.
    ['spoken', '', () => str(said.join('\n'))],
    // unexpected(): requests no route answered, one per line.
    ['unexpected', '', () => str(unexpected.join('\n'))],
    ['global', '', () => T.mGlobal],
    // stored(section, key): what a restart would find.
    ['stored', 'ss', (_, section, key) => str(stored[section.value]?.[key.value] ?? '')],
    // restart(): the app is closed: what never got stored is gone, and so is
    // m.global.
    ['restart', '', () => { registry = copy(stored); tasks.length = 0; T.mGlobal.getFields().clear(); }],
    // room(bytes): the registry holds no more than this. used(): what it holds
    // now. reads(): how often it was read.
    // flushes(): how often it was flushed. refuse(section): nothing sticks in
    // that section, whatever room there is; "" ends it.
    ['flushes', '', () => new Int32(flushes)],
    ['forgets', 'b', (_, yes) => { forgets = yes.toBoolean(); }],
    // refuseFlush(section): Write works there and Flush says false.
    // meanwhile(section, key, value): another thread stores this right after
    // the next Flush.
    ['refuseFlush', 's', (_, section) => { refusedFlush = section.value; }],
    ['meanwhile', 'sss', (_, section, key, value) => {
        meanwhile = () => { for (const r of [registry, stored]) (r[section.value] ||= {})[key.value] = value.value; };
    }],
    ['refuse', 's', (_, section) => { refused = section.value; }],
    ['room', 'i', (_, n) => { room = n.getValue(); }],
    ['reads', '', () => new Int32(reads)],
    ['used', '', () => new Int32(used())],
    ['store', 'sss', (_, section, key, value) => { for (const r of [registry, stored]) (r[section.value] ||= {})[key.value] = value.value; }],
];

// The screen reader: keeps what it was asked to say (rig.spoken()).
let said = [];
const audioGuide = () => new Component('roAudioGuide', [
    ['say', 'sbb', (_, words) => { said.push(words.value); }],
]);

T.extendBrsObjects([
    ['roAudioGuide', audioGuide],
    ['roUrlTransfer', () => new UrlTransfer()],
    ['roDeviceInfo', () => new DeviceInfo()],
    ['roTimespan', () => new Timespan()],
    ['roAppMemoryMonitor', () => invalid],
    ['roTestRig', () => new Component('roTestRig', rigMethods)],
]);
T.BrsObjects.set('roRegistry', () => new Component('roRegistry', [
    ['getSpaceAvailable', '', () => new Int32(Math.max(0, Math.min(room, 32768) - used()))],
]));
T.BrsObjects.set('roRegistrySection', (_, name) => new RegistrySection(name.value), 1);

const app = process.env.SASHIMI_TEST_APP || path.join(root, 'out');
const files = [path.join(__dirname, 'helpers.brs'), path.resolve(process.argv[2])];
brs.execute(files, { root: app, componentDirs: [], stdout: process.stdout, stderr: process.stderr }).catch((e) => {
    console.error(e.messages ? e.messages.join('\n') : e.stack);
    process.exitCode = 1;
});
