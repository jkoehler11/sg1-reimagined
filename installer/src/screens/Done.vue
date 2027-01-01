<script setup lang="ts">
import { onMounted, ref } from 'vue'
import Gate from '../components/Gate.vue'
import Icon from '../components/Icon.vue'
import { setup } from '../setup'
import * as shell from '../shell'

const open = ref(false)
const menu = ref(true)
const desktop = ref(false)
const busy = ref(false)
const problem = ref('')
onMounted(() => setTimeout(() => { open.value = true }, 900))

/** The shortcuts are made when the player goes on, so that the boxes say what will happen. */
async function go(play: boolean): Promise<void> {
  if (busy.value) return
  busy.value = true
  problem.value = ''
  try {
    if (menu.value || desktop.value) await shell.shortcuts(setup.home!.path, menu.value, desktop.value)
    if (play) await shell.play(setup.home!.path)
    else await shell.pane()?.close()
  } catch (e) {
    problem.value = String(e)
  }
  busy.value = false
}
</script>

<template>
  <section>
    <Gate class="ring" :lights="7" :open="open" />
    <div class="words">
      <p class="eyebrow">Seven of seven</p>
      <h1>The gate is open</h1>
      <p class="lead">The game is built and ready. Start it from here any time: the shortcut opens this window, where you press Play or add missions and finer textures.</p>
      <p class="hint">You use RecompLauncher? Add the game there under Settings, Bring Your Games, Pick a Folder.</p>
      <div class="boxes">
        <label class="check"><input v-model="menu" type="checkbox" /> {{ setup.windows ? 'Put it into the Start menu' : 'Put it into the application menu' }}</label>
        <label class="check"><input v-model="desktop" type="checkbox" /> Put it on the desktop</label>
      </div>
      <p v-if="problem" class="bad" role="alert"><Icon name="warn" /> {{ problem }}</p>
      <div class="row">
        <button type="button" class="btn primary big" :disabled="busy" @click="go(true)"><Icon name="play" /> Play</button>
        <button type="button" class="btn big" :disabled="busy" @click="go(false)">Close</button>
        <button type="button" class="btn ghost" @click="shell.show(setup.home!.path)"><Icon name="folder" /> Show the folder</button>
      </div>
    </div>
  </section>
</template>

<style scoped>
section { display: grid; grid-template-columns: minmax(0, 1fr) minmax(0, 1fr); gap: clamp(32px, 6vw, 90px); align-items: center; width: 100%; max-width: 1200px; justify-self: center; }
.ring { width: min(100%, 64vh, 580px); justify-self: center; }
.words { display: grid; gap: 20px; justify-items: start; }
h1 { font-size: clamp(38px, 4.6vw, 60px); line-height: 1.02; letter-spacing: -.04em; font-weight: 820; }
.lead { font-size: 17px; color: #d5deea; }
.hint { font-size: 14px; color: #9fb0c6; }
.boxes { display: grid; gap: 10px; }
</style>
