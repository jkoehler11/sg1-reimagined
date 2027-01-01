<script setup lang="ts">
/** Uninstalls the game: says what goes and what stays, asks once, and does it. */
import { onMounted, ref } from 'vue'
import Icon from '../components/Icon.vue'
import { setup } from '../setup'
import * as shell from '../shell'

const gb = ref<number | null>(null)
const saves = ref(false)
const problem = ref('')
const gone = ref<Awaited<ReturnType<typeof shell.removeGame>> | null>(null)
const home = setup.home!.path
/** An archive was unpacked into the game's folder, and goes with it. */
const unpacked = Boolean(setup.game?.path.startsWith(home))

onMounted(async () => { gb.value = await shell.weight(home).catch(() => null) })

async function remove(): Promise<void> {
  Object.assign(setup, { working: 'removing', problem: '' })
  problem.value = ''
  try {
    gone.value = await shell.removeGame(home, saves.value)
  } catch (e) {
    problem.value = String(e)
  } finally {
    setup.working = ''
  }
}
</script>

<template>
  <section v-if="gone">
    <p class="eyebrow">Uninstalled</p>
    <h2>The game is removed</h2>
    <p v-if="gone.others" class="lead">Its folder holds other files too. They are still there: {{ home }}</p>
    <p v-if="gone.package" class="lead">This setup came as a package of your system. Remove it there: <code>sudo apt remove {{ gone.package }}</code></p>
    <p v-else class="lead">The setup you downloaded can go too. Keep it if you want to build the game again one day.</p>
    <div class="row"><button type="button" class="btn primary" @click="shell.pane()?.close()">Close</button></div>
  </section>
  <section v-else>
    <p class="eyebrow">Uninstall</p>
    <h2>Remove the game from this computer?</h2>
    <div class="panel lists">
      <div>
        <h3>This goes</h3>
        <ul>
          <li><Icon name="trash" /><span>The game and everything that was built{{ gb ? `, ${gb < 1 ? 'less than 1' : Math.round(gb)} GB` : '' }}<small>{{ home }}</small></span></li>
          <li v-if="unpacked"><Icon name="trash" /><span>The unpacked copy of the 2005 game in that folder</span></li>
          <li><Icon name="trash" /><span>Its shortcuts</span></li>
          <li v-if="saves"><Icon name="trash" /><span>Your settings and progress</span></li>
        </ul>
      </div>
      <div>
        <h3>This stays</h3>
        <ul>
          <li><Icon name="check" /><span>{{ unpacked ? 'The 2005 archive you gave it' : 'Your copy of the 2005 game' }}</span></li>
          <li><Icon name="check" /><span>Your photos from the game</span></li>
          <li v-if="!saves"><Icon name="check" /><span>Your settings and progress</span></li>
        </ul>
      </div>
    </div>
    <label class="check"><input v-model="saves" type="checkbox" :disabled="setup.working !== ''" /> Delete my settings and progress too</label>
    <p class="note">This cannot be undone. To play again, the game has to be built again. Close the game first if it is running.</p>
    <p v-if="problem" class="bad" role="alert"><Icon name="warn" /> {{ problem }}</p>
    <div class="row">
      <button type="button" class="btn ghost" :disabled="setup.working !== ''" @click="setup.screen = 'welcome'"><Icon name="back" /> Keep it</button>
      <button type="button" class="btn danger" :disabled="setup.working !== ''" @click="remove"><span v-if="setup.working" class="spin" /><Icon v-else name="trash" /> {{ setup.working ? 'Removing' : 'Remove the game' }}</button>
    </div>
  </section>
</template>

<style scoped>
section { display: grid; gap: 18px; max-width: 780px; justify-items: start; }
h2 { font-size: 34px; font-weight: 750; letter-spacing: -.02em; line-height: 1.15; }
.lead { max-width: 62ch; color: var(--muted); user-select: text; overflow-wrap: anywhere; }
code { font-family: var(--mono); color: var(--text); }
.lists { display: grid; grid-template-columns: 1fr 1fr; gap: 28px; width: 100%; padding: 22px 24px; }
h3 { margin: 0 0 12px; font-size: 14px; color: var(--muted); }
ul { display: grid; gap: 12px; margin: 0; padding: 0; list-style: none; }
li { display: flex; gap: 11px; align-items: flex-start; }
li svg { margin-top: 2px; color: var(--green); }
.lists > :first-child svg { color: var(--red); }
small { display: block; color: var(--muted-2); overflow-wrap: anywhere; }
.note { color: var(--muted); font-size: 14px; }
.danger { border-color: transparent; background: #c93b46; color: #fff; }
.danger:hover:not(:disabled) { border-color: transparent; background: #dd4a55; }
</style>
