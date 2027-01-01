/** Stands in for the Rust side in a plain browser. ?at=quality, build, done, failed, ready or remove begins there. */
import { MISSIONS } from './missions'
import type { Begin, Home, Level, Said } from './shell'

let tell: (said: Said) => void = () => {}
let clock = 0
const at = new URLSearchParams(location.search).get('at')
const STEPS = ['Unpacking the sounds', "Reading the original's scripts", 'Fetching free scans of ground and plants (2.6 GB)', 'Exporting maps, people and music', 'Building missions 1 and 5',
  'Exporting the other missions', 'Speech and lips', 'Listening to the recordings for captions', 'Textures of people and weapons', 'Textures of all maps', 'Smoke, dust and water', 'Metal of the base',
  'Sky, plants and signs', 'Ground of mission 2', 'Rocks', 'Ships', 'The planet of the prologue', 'Clothes and armour', 'Faces', 'Heads', 'Weapons and eyelids', 'Packing the textures for the graphics card']
const home = (path: string): Home => ({ path, free: 107.4, version: at === 'ready' || at === 'remove' ? '0.2.0' : null, due: at === 'due', built: at === 'ready' || at === 'due' || at === 'remove' ? 'high' : null, level: null, game: null, problem: null })
const PARTS = ['Maps', 'System', 'Textures', 'Sounds', 'Speech']

export const hear = (then: typeof tell) => { tell = then }

function run(steps: (() => void)[], every: number): void {
  clearInterval(clock)
  let n = 0
  clock = window.setInterval(() => (n < steps.length ? steps[n++]() : clearInterval(clock)), every)
}

export function call(name: string, args: Record<string, unknown>): unknown {
  if (name === 'begin') {
    const game = at ? { path: '/home/player/Alliance 2005', archive: false, problem: null, parts: PARTS.map((p) => [p, true] as [string, boolean]), ok: true } : null
    return { version: '0.2.0', home: home('/home/player/Games/AllianceReimagined'), game, windows: false, launcher: false, going: null } satisfies Begin
  }
  if (name === 'look_game') {
    const ok = !String(args.path).includes('wrong')
    return { path: args.path, archive: String(args.path).endsWith('7z'), problem: null, parts: PARTS.map((p, n) => [p, ok || n < 2]), ok }
  }
  if (name === 'look_home') return home(String(args.path))
  if (name === 'weight') return new Promise((r) => setTimeout(() => r(20.3), 400))
  if (name === 'remove_game') return new Promise((r, no) => setTimeout(() => (location.search.includes('fail') ? no('Not everything could be removed. Is the game still open? Close it and try again.') : r({ others: false, package: null })), 900))
  if (name === 'prepare') {
    run(Array.from({ length: 20 }, (_, n) => () => tell({ kind: 'unpack', share: (n + 1) / 20 })), 40)
    return new Promise((r) => setTimeout(() => r(args.game), 1000))
  }
  if (name === 'estimate') {
    const say = (level: Level, seconds: number, gb: number, peak: number) => () => tell({
      kind: 'level', level, seconds: at === 'ready' ? 0 : seconds, gb, peak, have: at === 'ready' ? [3, 4, 7] : [],
      missions: Object.fromEntries(MISSIONS.filter((m) => at !== 'ready' || ![3, 4, 7].includes(m.number)).map((m) => [m.number, { seconds: seconds * (0.01 + (m.number % 5) / 90), gb: gb / 60, peak: peak / 40 }])),
    })
    run([() => {}, () => {}, say('quick', 2700, 21, 23), say('high', 6300, 21, 26), say('full', 11000, 26, 32), () => tell({ kind: 'over', what: 'estimate', ok: true, stopped: false, text: '' })], 300)
  }
  if (name === 'list') {
    STEPS.forEach((title, n) => tell({ kind: 'step', name: `s${n}`, title, todo: true }))
    tell({ kind: 'over', what: 'list', ok: true, stopped: false, text: '' })
  }
  if (name === 'build') {
    const all = STEPS.flatMap((text, n) => [
      () => tell({ kind: 'begin', name: `s${n}`, text, share: n / STEPS.length, left: 7300 * (1 - n / STEPS.length), then: (n + 1) / STEPS.length, takes: 300 }),
      () => (at === 'failed' && n === 9 ? (clearInterval(clock), tell({ kind: 'failed', name: 's9', network: location.search.includes('net'), text: 'Textures of all maps failed: tools/enhance.py stopped with 1 (content/build/hd_levels.log)' }), tell({ kind: 'over', what: 'build', ok: false, stopped: false, text: '' }))
        : tell({ kind: 'done', name: `s${n}`, done: n + 1, of: STEPS.length, text })),
    ])
    run([...all, () => tell({ kind: 'finished', text: '' }), () => tell({ kind: 'over', what: 'build', ok: true, stopped: false, text: '' })], at === 'done' || at === 'failed' ? 5 : 900)
  }
  if (name === 'stop') {
    clearInterval(clock)
    setTimeout(() => tell({ kind: 'over', what: 'build', ok: false, stopped: true, text: '' }), 500)
  }
  return undefined
}
