{
  const $ = (id) => document.getElementById(id)

  // Texture levels and mission filter. A reload can bring back an earlier choice.
  const chosen = (name) => document.querySelector(`input[name=${name}]:checked`).value
  const level = () => {
    const name = chosen('level')
    if (!$('wall').src.endsWith(`level-${name}.webp`)) $('wall').src = `img/level-${name}.webp`
    $('wall').alt = `A painted temple wall with ${name[0].toUpperCase() + name.slice(1)} textures`
  }
  const from = () => { $('list').dataset.show = chosen('from') }
  document.querySelector('.levels').addEventListener('change', level)
  document.querySelector('.pick').addEventListener('change', from)
  level()
  from()

  // The strip of screenshots scrolls by itself; the buttons move it by one picture.
  const strip = $('strip')
  const move = (by) => strip.scrollBy({ left: by * strip.firstElementChild.offsetWidth })
  $('back').addEventListener('click', () => move(-1))
  $('next').addEventListener('click', () => move(1))

  // Point out the visitor's own system.
  const ua = navigator.userAgent
  const os = /Android|iPhone|iPad/.test(ua) ? '' : /Windows/.test(ua) ? 'windows' : /Linux/.test(ua) && !/aarch64|arm/.test(ua) ? 'linux' : ''
  const mine = os && document.querySelector(`[data-os=${os}]`)
  if (mine) {
    mine.classList.add('mine')
    $('get').textContent = `Download for ${mine.querySelector('b').textContent}`
  }

  // File names carry the version, so ask GitHub for the latest release.
  // Until it answers, and if it doesn't, every link opens the release page.
  fetch('https://api.github.com/repos/jkoehler11/sg1-reimagined/releases/latest')
    .then((r) => (r.ok ? r.json() : Promise.reject(r.status)))
    .then((release) => {
      for (const link of document.querySelectorAll('[data-file]')) {
        const file = release.assets.find((a) => a.name.endsWith(link.dataset.file))
        if (!file) continue
        link.href = file.browser_download_url
        link.querySelector('i').textContent = `${Math.round(file.size / 1e6)} MB`
      }
      $('ver').textContent = `Version ${release.tag_name}, a very early alpha.`
    })
    .catch(() => {})
}
