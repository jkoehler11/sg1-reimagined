//! The setup of Alliance Reimagined: a window (Vue, ../src) over the tools that build the game from the player's own copy of the 2005 one.
//! It puts the code, engine and tools in place (payload.rs), lets tools/build.py measure the computer and build (tools.rs), and starts the game.
//! It is also what the shortcuts open: the player presses Play here, or adds missions and finer textures.
//! With --prepare or --play it does the same without the window, for launchers (launcher.rs).
//! For tests: SG1_PAYLOAD=FILE takes the archive from there.
#![cfg_attr(windows, windows_subsystem = "windows")]

mod launcher;
mod original;
mod page;
mod payload;
mod places;
mod remove;
mod system;
mod tools;

use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::path::{Path, PathBuf};
use std::sync::Mutex;
use std::time::{SystemTime, UNIX_EPOCH};
use tauri::{AppHandle, Emitter, Manager, RunEvent, State, WindowEvent};

type Said<T> = Result<T, String>;

#[derive(Default)]
struct Now(Mutex<Option<tools::Job>>, Mutex<Option<Going>>);

/// The game that starts when the window is gone.
#[derive(Default)]
struct Next(Mutex<Option<std::process::Command>>);

/// The game that was taken away. What the setup keeps for itself goes when its window is gone.
#[derive(Default)]
struct Gone(Mutex<Option<PathBuf>>);

/// The build that runs or ended last, for a page that is read again after a crash.
#[derive(Clone, Serialize)]
struct Going {
    level: String,
    missions: String,
    keep: bool,
    /// All that was said of it, each with its number (`n`) and the time (`at`, milliseconds since 1970).
    said: Vec<Value>,
    #[serde(skip)]
    count: u64,
    running: bool,
}

impl Going {
    fn hear(&mut self, v: &mut Value) {
        self.count += 1;
        v["n"] = json!(self.count);
        v["at"] = json!(SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |t| t.as_millis() as u64));
        // The time left is said every few seconds. Only the last is of use.
        if v["kind"] == "left" && self.said.last().is_some_and(|l| l["kind"] == "left") {
            self.said.pop();
        }
        self.said.push(v.clone());
    }
}

/// What the setup remembers between two starts.
#[derive(Default, Serialize, Deserialize)]
struct Saved {
    home: Option<String>,
    game: Option<String>,
}

#[derive(Serialize)]
struct Begin {
    version: String,
    home: places::Home,
    game: Option<places::Game>,
    windows: bool,
    /// A launcher has the game in its own folder, and removes it itself.
    launcher: bool,
    going: Option<Going>,
}

fn words(e: impl std::fmt::Display) -> String {
    e.to_string()
}

fn book(app: &AppHandle) -> Option<PathBuf> {
    Some(app.path().app_config_dir().ok()?.join("setup.json"))
}

fn saved(app: &AppHandle) -> Saved {
    book(app).and_then(|f| std::fs::read_to_string(f).ok()).and_then(|t| serde_json::from_str(&t).ok()).unwrap_or_default()
}

/// Not worth a word when it fails: the setup then only asks again.
fn save(app: &AppHandle, s: &Saved) {
    // A launcher's folder is its own business.
    if launcher::place().data.is_some() {
        return;
    }
    if let Some(f) = book(app) {
        let _ = std::fs::create_dir_all(f.parent().unwrap_or(Path::new(".")));
        let _ = std::fs::write(f, serde_json::to_string(s).unwrap_or_default());
    }
}

#[tauri::command(async)]
fn begin(app: AppHandle, now: State<Now>) -> Said<Begin> {
    // Only a page that is read again finds something at work. What the old one was measuring, this one asks for anew.
    if let Some(j) = now.0.lock().unwrap().as_ref().filter(|j| j.running() && !j.building) {
        j.end();
    }
    let old = saved(&app);
    let home = match launcher::place().home.or(old.home.as_ref().map(PathBuf::from)) {
        Some(h) => h,
        None => app.path().home_dir().map_err(words)?.join("Games").join("AllianceReimagined"),
    };
    let home = places::home(&home);
    let known = home.game.clone().or(old.game).map(|g| places::game(Path::new(&g))).filter(|g| g.ok);
    let game = known.or_else(|| places::downloaded(&app.path().download_dir().or_else(|_| app.path().home_dir().map(|h| h.join("Downloads"))).ok()?));
    let running = busy(&now);
    let going = now.1.lock().unwrap().clone().map(|g| Going { running, ..g });
    Ok(Begin { version: app.package_info().version.to_string(), game, home, windows: cfg!(windows), launcher: launcher::place().data.is_some(), going })
}

#[tauri::command(async)]
fn look_game(path: String) -> places::Game {
    places::game(Path::new(&path))
}

#[tauri::command(async)]
fn look_home(path: String) -> places::Home {
    places::home(Path::new(&path))
}

fn busy(now: &Now) -> bool {
    now.0.lock().unwrap().as_ref().is_some_and(|j| j.running())
}

/// Unpacks the game's new code and, where it is one, the archive of 2005; the page hears {"kind": "unpack", "share"} meanwhile. Answers where the game of 2005 is now.
#[tauri::command(async)]
fn prepare(app: AppHandle, now: State<Now>, home: String, game: String) -> Said<String> {
    if busy(&now) {
        return Err("The setup is still at work in this folder.".into());
    }
    let archive = Path::new(&game).is_file();
    let part = if archive { 0.2 } else { 1.0 };
    let ours = app.package_info().version.to_string();
    match payload::find(app.path().resource_dir().ok()) {
        Ok(load) => payload::unpack(&load, Path::new(&home), &ours, |share| {
            let _ = app.emit("said", json!({"kind": "unpack", "share": share * part}));
        })
        .map_err(|e| format!("The files could not be put into the folder: {e}"))?,
        // The one that lies beside the game has no load. What it would bring is there.
        Err(_) if places::ours(Path::new(&home)) && payload::there(Path::new(&home)).is_some() => (),
        Err(e) => return Err(words(e)),
    }
    let mut at = PathBuf::from(game);
    if archive {
        let to = Path::new(&home).join("original");
        original::unpack(&at, &to, |share| {
            let _ = app.emit("said", json!({"kind": "unpack", "share": part + share * (1.0 - part)}));
        })
        .map_err(|e| format!("The 2005 game could not be unpacked: {e}"))?;
        at = PathBuf::from(places::game(&to).path);
    }
    let game = at.to_string_lossy().to_string();
    save(&app, &Saved { home: Some(home), game: Some(game.clone()) });
    Ok(game)
}

fn go(app: &AppHandle, now: &Now, home: &str, game: &str, what: &str, more: &[&str]) -> Said<()> {
    let mut slot = now.0.lock().unwrap();
    if slot.as_ref().is_some_and(|j| j.running()) {
        return Err("The setup is still at work.".into());
    }
    let to = app.clone();
    let tell = move |mut v: Value| {
        // "list" comes right before its build and names the steps.
        if let Some(g) = to.state::<Now>().1.lock().unwrap().as_mut() {
            g.hear(&mut v);
        }
        let _ = to.emit("said", v);
    };
    *slot = Some(tools::start(Path::new(home), game, what, more, false, tell).map_err(|e| format!("The tools could not be started: {e}"))?);
    Ok(())
}

#[tauri::command(async)]
fn estimate(app: AppHandle, now: State<Now>, home: String, game: String) -> Said<()> {
    if !busy(&now) {
        *now.1.lock().unwrap() = None;
    }
    go(&app, &now, &home, &game, "estimate", &["--estimate"])
}

#[tauri::command(async)]
fn list(app: AppHandle, now: State<Now>, home: String, game: String, level: String, missions: String, keep: bool) -> Said<()> {
    if busy(&now) {
        return Err("The setup is still at work.".into());
    }
    *now.1.lock().unwrap() = Some(Going { level: level.clone(), missions: missions.clone(), keep, said: vec![], count: 0, running: true });
    go(&app, &now, &home, &game, "list", &["--list", "--level", &level, "--missions", &missions])
}

#[tauri::command(async)]
fn build(app: AppHandle, now: State<Now>, home: String, game: String, level: String, missions: String, keep: bool) -> Said<()> {
    let mut more = vec!["--level", level.as_str(), "--missions", missions.as_str()];
    if keep {
        more.push("--keep");
    }
    go(&app, &now, &home, &game, "build", &more)
}

#[tauri::command]
fn stop(now: State<Now>) {
    if let Some(j) = now.0.lock().unwrap().as_ref() {
        j.stop();
    }
}

/// The window goes, and this program turns into the game (main, at the end).
#[tauri::command(async)]
fn play(app: AppHandle, now: State<Now>, next: State<Next>, home: String) -> Said<()> {
    if busy(&now) {
        return Err("The setup is still at work.".into());
    }
    *next.0.lock().unwrap() = Some(launcher::game(Path::new(&home), launcher::place().data.as_deref())?);
    app.exit(0);
    Ok(())
}

fn start(app: &AppHandle) {
    let Some(c) = app.state::<Next>().0.lock().unwrap().take() else {
        return;
    };
    #[cfg(unix)]
    let done = system::become_(c).map(|_| ());
    // Windows cannot turn into another program. A launcher wants to see how long the game runs; otherwise nobody waits.
    #[cfg(windows)]
    let done = if launcher::place().data.is_some() {
        for w in app.webview_windows().values() {
            let _ = w.hide();
        }
        // The game may open the setup anew, and that one must not take us for it.
        tauri_plugin_single_instance::destroy(app);
        system::become_(c).map(|_| ())
    } else {
        let mut c = c;
        c.spawn().map(|_| ())
    };
    if let Err(e) = done {
        eprintln!("The game could not be started: {e}");
    }
}

fn in_menu(app: &AppHandle) -> Said<PathBuf> {
    let data = app.path().data_dir().map_err(words)?;
    Ok(if cfg!(windows) { data.join(r"Microsoft\Windows\Start Menu\Programs") } else { data.join("applications") })
}

#[tauri::command(async)]
fn shortcuts(app: AppHandle, home: String, menu: bool, desktop: bool) -> Said<()> {
    let home = Path::new(&home);
    // Without room for its copy the shortcuts open the one that runs now.
    let program = payload::keep(home, &app.package_info().version.to_string()).or_else(|_| system::program()).map_err(words)?;
    let in_menu = in_menu(&app)?;
    let mut to = vec![];
    if menu {
        to.push((in_menu, false));
    }
    if desktop {
        to.push((app.path().desktop_dir().map_err(words)?, true));
    }
    for (folder, on_desktop) in to {
        system::shortcut(&folder, home, &program, on_desktop).map_err(|e| format!("The shortcut could not be made: {e}"))?;
    }
    Ok(())
}

/// The GB that come free when the game goes.
#[tauri::command(async)]
fn weight(home: String) -> f64 {
    remove::weight(Path::new(&home))
}

#[derive(Serialize)]
struct Removed {
    /// The folder holds things that are not ours, and so stays.
    others: bool,
    /// The package of the system that the setup itself came in.
    package: Option<&'static str>,
}

/// Takes the game away, and with `saves` settings and progress too.
#[tauri::command(async)]
fn remove_game(app: AppHandle, now: State<Now>, gone: State<Gone>, home: String, saves: bool) -> Said<Removed> {
    // It is held until all is gone, so that nothing begins to build there meanwhile.
    let slot = now.0.lock().unwrap();
    if slot.as_ref().is_some_and(|j| j.running()) {
        return Err("The setup is still at work in this folder.".into());
    }
    if launcher::place().data.is_some() {
        return Err("This game belongs to a launcher. Please remove it there.".into());
    }
    let at = Path::new(&home);
    if let Some(why) = remove::refused(at) {
        return Err(why.into());
    }
    let program = system::program().map_err(words)?;
    let busy = Some(program.as_path()).filter(|p| cfg!(windows) && p.parent() == Some(at));
    // Windows does not let go of a folder that somebody works in.
    let _ = std::env::set_current_dir(std::env::temp_dir());
    let others = remove::game(at, busy).map_err(|e| format!("Not everything could be removed. Is the game still open? Close it and try again. ({e})"))?;
    let folders: Vec<_> = [in_menu(&app).ok(), app.path().desktop_dir().ok()].into_iter().flatten().collect();
    remove::shortcuts(&folders, at);
    if saves {
        app.path()
            .data_dir()
            .map_err(words)
            .and_then(|d| remove::saves(&d).map_err(|e| format!("The game is removed, but not its settings and progress. ({e})")))?;
    }
    *gone.0.lock().unwrap() = Some(at.to_path_buf());
    Ok(Removed { others, package: (cfg!(target_os = "linux") && std::env::var_os("APPDIR").is_none()).then_some("alliance-reimagined-setup") })
}

/// What the setup keeps for itself, once the game is gone and so is the window: where the game was, and what the web view stored.
fn forget(app: &AppHandle) {
    let Some(_home) = app.state::<Gone>().0.lock().unwrap().take() else {
        return;
    };
    let p = app.path();
    let rest: Vec<PathBuf> = [p.app_config_dir(), p.app_local_data_dir(), p.app_cache_dir()].into_iter().flatten().collect();
    #[cfg(unix)]
    for r in rest {
        let _ = std::fs::remove_dir_all(r);
    }
    #[cfg(windows)]
    {
        let program = system::program().ok().filter(|p| p.parent() == Some(_home.as_path()));
        let _ = system::after_us(program.as_deref(), &_home, &rest);
    }
}

/// Shows the game's folder, or the logs of the build.
#[tauri::command(async)]
fn show(home: String, logs: bool) -> Said<()> {
    let home = PathBuf::from(home);
    system::show(&if logs { home.join("content").join("build") } else { home }).map_err(words)
}

/// Windows 10 may lack the part that draws the window. Then there is nothing to say it in but a plain box.
#[cfg(windows)]
fn can_draw() -> bool {
    use windows_sys::Win32::UI::WindowsAndMessaging::*;
    if tauri::webview_version().is_ok() {
        return true;
    }
    let wide = |s: &str| s.encode_utf16().chain([0]).collect::<Vec<u16>>();
    let text = wide("The setup needs Microsoft's WebView2 Runtime, which this computer does not have.\n\nOpen Microsoft's page for it now? Install the Evergreen Runtime, then start the setup again.");
    let head = wide("Alliance Reimagined Setup");
    // SAFETY: both texts end with a zero and live until the call returns.
    if unsafe { MessageBoxW(std::ptr::null_mut(), text.as_ptr(), head.as_ptr(), MB_YESNO | MB_ICONINFORMATION) } == IDYES {
        let _ = system::show(Path::new("https://developer.microsoft.com/microsoft-edge/webview2/"));
    }
    false
}

fn main() {
    if let Some(code) = launcher::run() {
        std::process::exit(code);
    }
    #[cfg(windows)]
    if !can_draw() {
        return;
    }
    #[cfg(target_os = "linux")]
    page::paint_safely();
    tauri::Builder::default()
        .plugin(tauri_plugin_single_instance::init(|app, _, _| {
            if let Some(w) = app.get_webview_window("main") {
                let _ = w.unminimize();
                let _ = w.set_focus();
            }
        }))
        .plugin(tauri_plugin_dialog::init())
        .manage(Now::default())
        .manage(Next::default())
        .manage(Gone::default())
        .invoke_handler(tauri::generate_handler![begin, look_game, look_home, prepare, estimate, list, build, stop, play, shortcuts, show, weight, remove_game])
        .on_window_event(|w, e| {
            // The page asks before it closes the window. However it goes, no tool stays behind.
            if let WindowEvent::Destroyed = e {
                if let Some(j) = w.state::<Now>().0.lock().unwrap().as_ref().filter(|j| j.running()) {
                    j.end();
                }
            }
        })
        .setup(|app| {
            if let Some(w) = app.get_webview_window("main") {
                page::come_back(&w);
            }
            Ok(())
        })
        .build(tauri::generate_context!())
        .expect("the window could not be opened")
        .run(|app, e| {
            if let RunEvent::Exit = e {
                start(app);
                forget(app);
            }
        });
}
