<script setup lang="ts">
/** The window has no frame of the system: this bar moves it, its edges size it, and closing asks while the game is being built. */
import { nextTick, onMounted, ref, watch } from 'vue'
import { setup, stop } from '../setup'
import { pane } from '../shell'
import Icon from './Icon.vue'

const EDGES = [['n', 'North'], ['s', 'South'], ['e', 'East'], ['w', 'West'], ['ne', 'NorthEast'], ['nw', 'NorthWest'], ['se', 'SouthEast'], ['sw', 'SouthWest']] as const
const w = pane()
const asking = ref(false)
const leaving = ref(false)
const stay = ref<HTMLButtonElement | null>(null)

function drag(e: PointerEvent): void {
  if (e.button === 0 && !(e.target as Element).closest('button')) void w?.startDragging()
}
function grow(e: MouseEvent): void {
  if (!(e.target as Element).closest('button')) void w?.toggleMaximize()
}
async function leave(): Promise<void> {
  leaving.value = true
  await stop()
}
// It is closed when the build has really ended.
watch(() => setup.working, (is) => {
  if (!is) asking.value = false
  if (!is && leaving.value) void w?.destroy()
})
onMounted(() => w?.onCloseRequested(async (e) => {
  if (!setup.working && setup.unpacking === null) return
  e.preventDefault()
  if (!setup.working || setup.working === 'removing') return
  asking.value = true
  await nextTick()
  stay.value?.focus()
}))
</script>

<template>
  <header @pointerdown="drag" @dblclick="grow">
    <p class="brand"><img src="/icon.png" alt="" width="26" height="26" /><span>Alliance <em>Reimagined</em></span><small>Setup {{ setup.version }}</small></p>
    <div class="controls">
      <button type="button" aria-label="Minimize" @click="w?.minimize()"><Icon name="min" /></button>
      <button type="button" aria-label="Maximize" @click="w?.toggleMaximize()"><Icon name="max" /></button>
      <button type="button" class="close" aria-label="Close" @click="w?.close()"><Icon name="cross" /></button>
    </div>
  </header>
  <template v-if="w"><i v-for="[at, way] in EDGES" :key="at" class="edge" :class="at" @pointerdown.prevent="w?.startResizeDragging(way)" /></template>
  <div v-if="asking" class="veil" @keydown.esc="asking = false">
    <div class="panel ask" role="alertdialog" aria-labelledby="ask-head">
      <h2 id="ask-head">Stop building?</h2>
      <p>What is finished stays. The next time the setup goes on from there.</p>
      <div class="row end">
        <button type="button" class="btn" :disabled="leaving" @click="leave"><span v-if="leaving" class="spin" />{{ leaving ? 'Stopping' : 'Stop and close' }}</button>
        <button ref="stay" type="button" class="btn primary" :disabled="leaving" @click="asking = false">Keep building</button>
      </div>
    </div>
  </div>
</template>

<style scoped>
header { position: relative; z-index: 5; display: flex; align-items: center; justify-content: space-between; height: 58px; padding: 0 10px 0 22px; flex: none; }
.brand { display: flex; align-items: center; gap: 11px; font-weight: 800; font-size: 16px; letter-spacing: -.02em; }
.brand em { font-style: normal; color: var(--cyan); }
.brand small { font: 500 12px var(--mono); letter-spacing: 0; color: var(--muted-2); }
.controls { display: flex; gap: 2px; }
.controls button { display: grid; place-items: center; width: 44px; height: 36px; border: 0; border-radius: 8px; background: none; color: var(--muted); cursor: pointer; }
.controls button:hover { background: rgba(244, 248, 252, .1); color: var(--text); }
.controls .close:hover { background: #d3364a; }
.controls svg { width: 16px; height: 16px; }
.edge { position: fixed; z-index: 90; }
.n, .s { left: 8px; right: 8px; height: 4px; cursor: ns-resize; } .n { top: 0; } .s { bottom: 0; }
.e, .w { top: 8px; bottom: 8px; width: 4px; cursor: ew-resize; } .e { right: 0; } .w { left: 0; }
.ne, .nw, .se, .sw { width: 8px; height: 8px; }
.ne { top: 0; right: 0; cursor: nesw-resize; } .nw { top: 0; left: 0; cursor: nwse-resize; } .se { bottom: 0; right: 0; cursor: nwse-resize; } .sw { bottom: 0; left: 0; cursor: nesw-resize; }
.veil { position: fixed; inset: 0; z-index: 50; display: grid; place-content: center; background: rgba(3, 6, 12, .66); }
.ask { width: 460px; padding: 26px; background: var(--bg); }
.ask h2 { margin-bottom: 8px; font-size: 21px; }
.ask p { color: var(--muted); }
</style>
