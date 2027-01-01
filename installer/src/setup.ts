/** Where the setup is, and what it knows: one object for all screens. */
import { computed, reactive } from 'vue'
import * as shell from './shell'
import { MISSIONS } from './missions'
import type { Game, Home, Level, Part, Said } from './shell'

export type Screen = 'welcome' | 'folders' | 'quality' | 'missions' | 'build' | 'done' | 'remove'
export const SCREENS: Screen[] = ['welcome', 'folders', 'quality', 'missions', 'build', 'done']
export const LEVELS: Level[] = ['quick', 'high', 'full']
/** What a level costs with the start and the missions that are there; `missions` is what each of the others adds. */
export interface Cost { seconds: number | null; gb: number; peak: number; missions: Record<string, Part> }
export interface Step { name: string; title: string; state: 'todo' | 'now' | 'done' | 'failed' }

export const setup = reactive({
  screen: 'welcome' as Screen,
  loaded: false,
  version: '',
  windows: false,
  launcher: false,
  game: null as Game | null,
  home: null as Home | null,
  unpacking: null as number | null,
  measuring: false,
  costs: {} as Partial<Record<Level, Cost>>,
  level: 'high' as Level,
  keep: false,
  /** The missions that shall be built, and those that are there: they stay. */
  chosen: MISSIONS.map((m) => m.number),
  have: [] as number[],
  steps: [] as Step[],
  share: 0,
  left: null as number | null,
  note: '',
  /** What went wrong, in words for the player. */
  problem: '',
  /** Seconds until it tries again by itself after a lost connection. */
  again: 0,
  working: '' as '' | 'build' | 'stopping' | 'removing',
})

/** What a level costs with these missions. */
export function sum(level: Level, chosen: number[]): Omit<Cost, 'missions'> | undefined {
  const cost = setup.costs[level]
  if (!cost) return undefined
  const parts = chosen.map((n) => cost.missions[n]).filter((p) => p !== undefined)
  const plus = (k: keyof Part) => parts.reduce((all, p) => all + p[k], 0)
  return { seconds: cost.seconds === null ? null : cost.seconds + plus('seconds'), gb: Math.round(cost.gb + plus('gb')), peak: Math.round(cost.peak + plus('peak')) }
}
const asked = () => [...setup.chosen].sort((a, b) => a - b).join(',') || 'none'

/** A finished level needs nothing more; the measuring says so with next to no time. */
export const isThere = (level: Level) => (setup.costs[level]?.seconds ?? 99) < 1
export const installed = computed(() => Boolean(setup.home?.built))
/** There is something to remove, finished or not. */
export const removable = computed(() => Boolean(setup.home?.version && !setup.home.problem && !setup.launcher))
export const begun = computed(() => Boolean(setup.home?.level && !setup.home.built))
export const nowSteps = computed(() => setup.steps.filter((s) => s.state === 'now'))

/** What the last "begin" or "left" said, and when: between two of them the bar and the time go on by the clock. */
let mark = { at: 0, share: 0, then: 0, takes: 1, left: 0 }
let network = false
let tries = 0
let clock = 0
const TRIES = 5

function tick(): void {
  if (setup.again > 0) {
    setup.again--
    if (!setup.again) void build(true)
    return
  }
  if (setup.working !== 'build' || !mark.at) return
  const gone = (Date.now() - mark.at) / 1000
  setup.share = Math.max(setup.share, mark.share + (mark.then - mark.share) * Math.min(gone / Math.max(mark.takes, 1), 0.97))
  setup.left = Math.max(mark.left - gone, 0)
}

let onList: (() => void) | null = null

function heard(x: Said): void {
  const step = 'name' in x && x.name ? setup.steps.find((s) => s.name === x.name) : undefined
  switch (x.kind) {
    case 'unpack':
      setup.unpacking = x.share
      break
    case 'level':
      setup.costs[x.level] = { seconds: x.seconds, gb: x.gb, peak: x.peak ?? x.gb, missions: x.missions ?? {} }
      setup.have = x.have ?? []
      setup.chosen = [...new Set([...setup.chosen, ...setup.have])]
      break
    case 'step':
      setup.steps.push({ name: x.name, title: x.title, state: x.todo ? 'todo' : 'done' })
      break
    case 'begin':
    case 'left': // every few seconds, by how fast it really goes
      if (x.kind === 'begin') setup.note = ''
      mark = { at: x.at ?? Date.now(), share: x.share, then: x.then ?? x.share, takes: x.takes ?? 1, left: x.left }
      tick()
      if (step && x.kind === 'begin') step.state = 'now'
      break
    case 'done':
      if (step) step.state = 'done'
      tries = 0
      break
    case 'wait':
      setup.note = x.text
      break
    case 'again':
      setup.note = x.text
      if (step) step.state = 'todo'
      break
    case 'failed':
      network = Boolean(x.network)
      setup.problem = network ? 'A download broke off. Nothing is lost: it goes on from here once the connection is back.' : x.text
      if (step) step.state = 'failed'
      break
    case 'space':
      setup.problem = `There is too little room on this disk: ${x.need} GB have to be free, and ${x.free} GB are. Make room, then build again.`
      break
    case 'finished':
      setup.share = 1
      setup.left = 0
      break
    case 'over':
      over(x)
  }
}

function over(x: Said & { kind: 'over' }): void {
  if (x.what === 'estimate') {
    setup.measuring = false
    if (!x.ok && !x.stopped) setup.problem = `This computer could not be measured. ${x.text}`
    if (setup.costs[setup.level]?.seconds === null) setup.level = 'quick'
  } else if (x.what === 'list') {
    onList?.()
    onList = null
  } else {
    setup.working = ''
    if (x.ok) {
      setup.screen = 'done'
      void refresh()
    } else if (!x.stopped && !setup.problem) {
      setup.problem = `The build stopped. ${x.text}`
    } else if (!x.stopped && network && tries < TRIES) {
      // Longer each time: 15 seconds, 30, a minute, 2, 4. Many builds run overnight.
      setup.again = 15 * 2 ** tries++
    }
  }
}

async function refresh(): Promise<void> {
  if (setup.home) setup.home = await shell.lookHome(setup.home.path)
}

/** A page that crashed is read again: it hears all that was said of the build and is where the old one was. */
function goOn(g: shell.Going): void {
  const end = g.said[g.said.length - 1]
  if (end?.kind === 'over' && end.what === 'build' && end.stopped) return
  clearInterval(clock)
  clock = window.setInterval(tick, 1000)
  Object.assign(setup, { level: g.level, keep: g.keep, chosen: g.missions === 'none' ? [] : g.missions.split(',').map(Number), working: 'build', screen: 'build' })
  g.said.forEach(heard)
  if (!g.running) setup.working = ''
}

export async function load(): Promise<void> {
  // What is said before the past is known waits, and nothing is heard twice.
  let early: Said[] | null = []
  let known = 0
  await shell.hear((x) => {
    if (early) early.push(x)
    else if (!x.n || x.n > known) heard(x)
  })
  try {
    const b = await shell.begin()
    Object.assign(setup, { version: b.version, windows: b.windows, launcher: b.launcher, home: b.home, game: b.game })
    if (b.home.level) setup.level = b.home.level
    if (b.going) {
      goOn(b.going)
      known = b.going.said[b.going.said.length - 1]?.n ?? 0
    }
  } catch (e) {
    setup.problem = String(e)
  }
  const waiting = early
  early = null
  for (const x of waiting) if (!x.n || x.n > known) heard(x)
  setup.loaded = true
}

export async function measure(): Promise<void> {
  if (!setup.home || !setup.game) return
  Object.assign(setup, { problem: '', costs: {}, unpacking: 0 })
  try {
    const path = await shell.prepare(setup.home.path, setup.game.path)
    if (path !== setup.game.path) setup.game = await shell.lookGame(path)
    setup.unpacking = null
    setup.screen = 'quality'
    setup.measuring = true
    await shell.estimate(setup.home.path, setup.game.path)
  } catch (e) {
    setup.problem = String(e)
    setup.measuring = false
  } finally {
    setup.unpacking = null
  }
}

export async function build(byItself = false): Promise<void> {
  clearInterval(clock)
  clock = window.setInterval(tick, 1000)
  if (!byItself) tries = 0
  mark.at = 0
  network = false
  const { home, game } = setup
  if (!home || !game || setup.working) return
  Object.assign(setup, { problem: '', note: '', again: 0, steps: [], share: 0, left: sum(setup.level, setup.chosen)?.seconds ?? null, working: 'build', screen: 'build' })
  try {
    const listed = new Promise<void>((r) => { onList = r })
    await shell.list(home.path, game.path, setup.level, asked(), setup.keep)
    await listed
    // The list may have been all that was asked for before the player pressed Stop.
    if ((setup.working as string) === 'stopping') {
      setup.working = ''
      return
    }
    await shell.build(home.path, game.path, setup.level, asked(), setup.keep)
  } catch (e) {
    setup.problem = String(e)
    setup.working = ''
  }
}

export async function stop(): Promise<void> {
  if (setup.working === 'build') {
    setup.working = 'stopping'
    await shell.stop()
  }
}

export function span(seconds: number): string {
  const m = Math.max(1, Math.round(seconds / 60))
  if (m < 90) return `${m} min`
  const h = seconds / 3600
  return `${h < 10 ? h.toFixed(1).replace(/\.0$/, '') : Math.round(h)} hours`
}
