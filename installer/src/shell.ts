/** The way to the Rust side (src-tauri/src/main.rs). In a plain browser (npm run dev) pretend.ts answers, to work on the screens. */
import { invoke } from '@tauri-apps/api/core'
import { listen } from '@tauri-apps/api/event'
import { getCurrentWebview } from '@tauri-apps/api/webview'
import { getCurrentWindow } from '@tauri-apps/api/window'
import { open } from '@tauri-apps/plugin-dialog'

export type Level = 'quick' | 'high' | 'full'
export interface Game { path: string; archive: boolean; problem: string | null; parts: [string, boolean][]; ok: boolean }
export interface Home {
  path: string; free: number; version: string | null; due: boolean; built: Level | null; level: Level | null; game: string | null; problem: string | null
}
export interface Begin { version: string; home: Home; game: Game | null; windows: boolean; /** A launcher has the game, and removes it itself. */ launcher: boolean; going: Going | null }
/** A build that was under way, or has ended, when the page was read again after a crash. */
export interface Going { level: Level; missions: string; keep: boolean; said: Said[]; running: boolean }
/** What one mission adds to a level. */
export interface Part { seconds: number; gb: number; peak: number }
/** What tools/build.py says, and what tools.rs adds: unpack and over. */
export type Said = { /** Of a build: the number of this word, and when it was said. */ n?: number; at?: number } & (
  | { kind: 'unpack'; share: number }
  | { kind: 'level'; level: Level; seconds: number | null; gb: number; peak?: number; missions?: Record<string, Part>; have?: number[] }
  | { kind: 'step'; name: string; title: string; todo: boolean }
  | { kind: 'begin' | 'left'; name: string; text: string; share: number; left: number; then?: number; takes?: number }
  | { kind: 'done'; name: string; done: number; of: number; text: string }
  | { kind: 'wait' | 'again' | 'failed' | 'thin' | 'finished'; name?: string; text: string; network?: boolean }
  | { kind: 'space'; text: string; need: number; free: number }
  | { kind: 'over'; what: 'estimate' | 'list' | 'build'; ok: boolean; stopped: boolean; text: string }
)

export const real = '__TAURI_INTERNALS__' in window
const pretend = real ? null : import('./pretend')

async function call<T>(name: string, args: Record<string, unknown> = {}): Promise<T> {
  return pretend ? ((await pretend).call(name, args) as T) : invoke<T>(name, args)
}

export async function hear(then: (said: Said) => void): Promise<void> {
  if (pretend) (await pretend).hear(then)
  else await listen<Said>('said', (e) => then(e.payload))
}

export const begin = () => call<Begin>('begin')
export const lookGame = (path: string) => call<Game>('look_game', { path })
export const lookHome = (path: string) => call<Home>('look_home', { path })
export const prepare = (home: string, game: string) => call<string>('prepare', { home, game })
export const estimate = (home: string, game: string) => call<void>('estimate', { home, game })
export const list = (home: string, game: string, level: Level, missions: string, keep: boolean) => call<void>('list', { home, game, level, missions, keep })
export const build = (home: string, game: string, level: Level, missions: string, keep: boolean) => call<void>('build', { home, game, level, missions, keep })
export const stop = () => call<void>('stop')
export const play = (home: string) => call<void>('play', { home })
export const shortcuts = (home: string, menu: boolean, desktop: boolean) => call<void>('shortcuts', { home, menu, desktop })
export const weight = (home: string) => call<number>('weight', { home })
/** Takes the game away. `others`: its folder holds other things and stays. `package`: what the system calls the setup, when it came as a package. */
export const removeGame = (home: string, saves: boolean) => call<{ others: boolean; package: string | null }>('remove_game', { home, saves })
export const show = (home: string, logs = false) => call<void>('show', { home, logs })

export async function chooseArchive(): Promise<string | null> {
  return real ? open({ title: 'The archive of the 2005 game', filters: [{ name: 'Archives', extensions: ['7z', 'zip'] }] }) : '/home/player/Downloads/Stargate_SG-1_-_The_Alliance-2005-12-15.7z'
}
/** A file or folder let go over the window. */
export async function dropped(then: (path: string) => void, over: (yes: boolean) => void): Promise<void> {
  if (!real) return
  await getCurrentWebview().onDragDropEvent((e) => {
    over(e.payload.type === 'enter' || e.payload.type === 'over')
    if (e.payload.type === 'drop' && e.payload.paths[0]) then(e.payload.paths[0])
  })
}
export async function chooseFolder(title: string, defaultPath: string): Promise<string | null> {
  return real ? open({ directory: true, title, defaultPath: defaultPath || undefined }) : `${defaultPath || '/home/player'}/chosen`
}
export const pane = () => (real ? getCurrentWindow() : null)
