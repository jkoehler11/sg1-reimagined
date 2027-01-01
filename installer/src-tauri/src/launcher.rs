//! What the setup was started for. Without a word its window opens, for the folder it remembers; --home=DIR is for the game in DIR, as the shortcuts say,
//! and in the folder of a finished game it is for that one. RecompLauncher and other launchers that read recomplauncher.json (installer/recomplauncher.json says what they start) use:
//!   --data=DIR                                                                                          the window, for the game in DIR/game
//!   --prepare --data DIR [--game=FILE_OR_FOLDER] [--level quick|high|full] [--missions all|none|3,7]   builds into DIR/game and prints "progress 0.4 Text" lines; the last one wins
//!   --play --data DIR                                                                                   starts what was built without the window, and ends with it
//! In the folder of a finished game --play alone starts that one. DIR may also come as RECOMPLAUNCHER_DATA. The game then keeps its settings and progress in DIR/saves (session.gd), so that all of it lies in one folder.

use crate::{original, payload, places, system, tools};
use serde_json::Value;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::sync::mpsc::channel;

const LEVELS: [&str; 3] = ["quick", "high", "full"];

#[derive(Debug, PartialEq)]
struct Asked {
    play: bool,
    data: PathBuf,
    game: Option<String>,
    level: String,
    missions: String,
}

/// "--name value" and "--name=value" are the same. The last one counts.
fn value(words: &[String], name: &str) -> Option<String> {
    let with = format!("{name}=");
    words
        .iter()
        .enumerate()
        .rev()
        .find_map(|(n, w)| if w == name { words.get(n + 1).cloned() } else { w.strip_prefix(&with).map(String::from) })
        .filter(|v| !v.is_empty())
}

/// None when nobody asked for any of this, so that the window opens.
fn read(words: &[String], data: Option<String>) -> Option<Result<Asked, String>> {
    let play = words.iter().any(|w| w == "--play");
    if !play && !words.iter().any(|w| w == "--prepare") {
        return None;
    }
    let value = |name: &str| value(words, name);
    let Some(data) = value("--data").or(data).map(PathBuf::from).filter(|d| d.is_absolute()) else {
        return Some(Err("Say with --data where the game is to stay: a whole path.".into()));
    };
    let level = value("--level").unwrap_or("high".into());
    if !LEVELS.contains(&level.as_str()) {
        return Some(Err(format!("--level is one of {}.", LEVELS.join(", "))));
    }
    Some(Ok(Asked { play, data, game: value("--game"), level, missions: value("--missions").unwrap_or("all".into()) }))
}

/// The game the window is for, when that was said. With `data` a launcher asked, and settings and progress lie there too.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Place {
    pub home: Option<PathBuf>,
    pub data: Option<PathBuf>,
}

fn words() -> Vec<String> {
    std::env::args_os().skip(1).map(|w| w.to_string_lossy().into()).collect()
}

pub fn place() -> Place {
    place_of(&words(), std::env::var("RECOMPLAUNCHER_DATA").ok(), in_game())
}

fn place_of(words: &[String], data: Option<String>, lies_in: Option<PathBuf>) -> Place {
    let whole = |p: &PathBuf| p.is_absolute();
    if let Some(data) = value(words, "--data").or(data).map(PathBuf::from).filter(whole) {
        return Place { home: Some(data.join("game")), data: Some(data) };
    }
    Place { home: value(words, "--home").map(PathBuf::from).filter(whole).or(lies_in), data: None }
}

/// The folder of a finished game, when this program lies in it (payload.rs, keep).
fn in_game() -> Option<PathBuf> {
    let here = system::program().ok()?.parent()?.to_path_buf();
    (here.join("prototype/project.godot").is_file() && here.join("tools/build.py").is_file()).then_some(here)
}

/// The exit code, or None when the window is wanted.
pub fn run() -> Option<i32> {
    let (words, data) = (words(), std::env::var("RECOMPLAUNCHER_DATA").ok());
    if let Some(home) = in_game().filter(|_| words.iter().any(|w| w == "--play") && value(&words, "--data").is_none()) {
        return Some(game(&home, None).and_then(|c| system::become_(c).map_err(|e| e.to_string())).unwrap_or(1));
    }
    let done = match read(&words, data)? {
        Ok(a) if a.play => play(&a),
        Ok(a) => prepare(&a).map(|_| 0),
        Err(e) => Err(e),
    };
    Some(done.unwrap_or_else(|e| {
        println!("{e}");
        1
    }))
}

fn progress(share: f64, text: &str) {
    println!("progress {:.3} {text}", share.clamp(0.0, 1.0));
}

fn rank(level: &str) -> usize {
    LEVELS.iter().position(|l| *l == level).unwrap_or(0)
}

/// Whether the build that is there has all that is asked for, from this version of the code.
fn enough(book: &Value, version: &str, a: &Asked) -> bool {
    let whole = book["version"].as_str().is_some_and(|v| payload::version(v) >= payload::version(version));
    let fine = book["level"].as_str().is_some_and(|l| rank(l) >= rank(&a.level));
    // A book from before missions could be chosen has them all.
    let all = book["missions"].as_array().is_none_or(|m| match a.missions.as_str() {
        "none" => true,
        "all" => m.len() >= tools::MISSIONS,
        some => some.split(',').all(|n| n.trim().parse::<u64>().is_ok_and(|n| m.iter().any(|x| x.as_u64() == Some(n)))),
    });
    whole && fine && all
}

fn prepare(a: &Asked) -> Result<(), String> {
    let (home, version) = (a.data.join("game"), env!("CARGO_PKG_VERSION"));
    let was = places::home(&home);
    let book: Value = std::fs::read_to_string(home.join("content/build.json")).ok().and_then(|t| serde_json::from_str(&t).ok()).unwrap_or_default();
    // The number stays where it is until something is built: launchers open their window when it moves.
    progress(0.0, "Checking what is there");
    let kept = was.game.clone().map(|g| places::game(Path::new(&g))).filter(|g| g.ok);
    // Launchers take the game for ready while this file is there (prepare.done in recomplauncher.json).
    let built = a.data.join("built");
    let done = || std::fs::write(&built, version).map_err(|e| e.to_string());
    if was.built.is_some() && enough(&book, version, a) && was.version.as_deref().is_some_and(|v| payload::version(v) >= payload::version(version)) {
        done()?;
        progress(1.0, "Already built");
        return Ok(());
    }
    // What the first build unpacked is as good as the copy it came from.
    let shown = a.game.as_ref().map(|g| places::game(Path::new(g)));
    if let Some(g) = shown.as_ref().filter(|g| !g.ok) {
        let missing: Vec<_> = g.parts.iter().filter(|p| !p.1).map(|p| p.0).collect();
        let why = g.problem.clone().unwrap_or_else(|| format!("This is not the December 2005 build of The Alliance: {} missing.", missing.join(", ")));
        println!("wrong-input game {}", why.replace('\n', " "));
        return Err(why);
    }
    let game = kept.or(shown).ok_or("Please choose your copy of the December 2005 build again: what was unpacked from it is gone.")?;
    if let Some(p) = was.problem {
        return Err(p);
    }

    let _ = std::fs::remove_file(&built);
    let part = if game.archive { 0.02 } else { 0.01 };
    let load = payload::find(beside()).map_err(|e| e.to_string())?;
    payload::unpack(&load, &home, version, |s| progress(s * 0.01, "Putting the game's code and tools in place"))
        .map_err(|e| format!("The files could not be put into the folder: {e}"))?;
    let mut at = PathBuf::from(&game.path);
    if game.archive {
        let to = home.join("original");
        original::unpack(&at, &to, |s| progress(0.01 + s * 0.01, "Unpacking the game of 2005"))
            .map_err(|e| format!("The 2005 game could not be unpacked: {e}"))?;
        at = PathBuf::from(places::game(&to).path);
    }

    // Finer textures that were built with the window are not taken away again.
    let level = was.level.filter(|l| rank(l) > rank(&a.level)).unwrap_or(a.level.clone());
    let (say, heard) = channel();
    let job = tools::start(&home, &at.to_string_lossy(), "build", &["--level", &level, "--missions", &a.missions], true, move |v| {
        let _ = say.send(v);
    })
    .map_err(|e| format!("The tools could not be started: {e}"))?;
    let (mut share, mut why) = (part, String::new());
    for v in heard {
        let text = v["text"].as_str().unwrap_or("");
        match v["kind"].as_str().unwrap_or("") {
            "begin" | "left" => {
                share = v["share"].as_f64().unwrap_or(0.0).mul_add(1.0 - part, part).max(share).min(0.999);
                // Without the time that is left: launchers count that themselves.
                progress(share, text);
            }
            "wait" | "again" => progress(share, text),
            "failed" => {
                why = text.into();
                if v["network"] == true {
                    why += "\nThe connection broke off. Set it up again: it goes on where it was.";
                }
            }
            "space" => why = text.into(),
            "over" => {
                if v["ok"] != true {
                    return Err(if why.is_empty() { text.into() } else { why });
                }
                break;
            }
            _ => {}
        }
    }
    drop(job);
    done()?;
    progress(1.0, "Ready");
    Ok(())
}

/// Where the AppImage and the .deb have their load: lib/NAME beside bin. The .exe has it at its own end.
fn beside() -> Option<PathBuf> {
    let exe = std::env::current_exe().ok()?;
    let lib = exe.parent()?.parent()?.join("lib");
    std::fs::read_dir(lib).ok()?.flatten().map(|e| e.path()).find(|p| p.join("payload.tar.gz").is_file())
}

fn play(a: &Asked) -> Result<i32, String> {
    std::fs::create_dir_all(a.data.join("saves")).map_err(|e| e.to_string())?;
    let c = game(&a.data.join("game"), Some(&a.data))?;
    system::become_(c).map_err(|e| format!("The game could not be started: {e}"))
}

/// What starts the game. It learns where the setup is, to open it for a mission that is not built (prototype/setup.gd).
pub fn game(home: &Path, data: Option<&Path>) -> Result<Command, String> {
    let mut c = system::command(&tools::engine(home).map_err(|_| "The game is not built yet. Set it up first.")?);
    c.arg("--path").arg(home.join("prototype")).current_dir(home);
    if let Ok(p) = system::program() {
        let (name, at) = if let Some(d) = data { ("--data=", d) } else { ("--home=", home) };
        let mut to = std::ffi::OsString::from(name);
        to.push(at);
        c.env("SG1_OPENER", p).env("SG1_OPENER_TO", to).env("APPIMAGELAUNCHER_DISABLE", "1");      // why: system.rs, STAY
    }
    if let Some(d) = data {
        // The engine keeps its shader cache and logs where the system keeps programs' data. This moves them here.
        c.env("SG1_SAVES", d.join("saves")).env(if cfg!(windows) { "APPDATA" } else { "XDG_DATA_HOME" }, d.join("cache"));
    }
    Ok(c)
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn asked(line: &str, data: Option<&str>) -> Option<Result<Asked, String>> {
        read(&line.split(' ').map(String::from).collect::<Vec<_>>(), data.map(String::from))
    }

    #[test]
    fn the_window_knows_its_game() {
        let of = |line: &str, data: Option<&str>, lies: Option<&str>| {
            place_of(&line.split(' ').map(String::from).collect::<Vec<_>>(), data.map(String::from), lies.map(PathBuf::from))
        };
        assert_eq!(of("", None, None), Place::default());
        assert_eq!(place_of(&["--home=/a b".into()], None, None).home, Some("/a b".into()));
        assert_eq!(of("", None, Some("/c")), Place { home: Some("/c".into()), data: None });
        assert_eq!(of("--data /d", None, Some("/c")), Place { home: Some("/d/game".into()), data: Some("/d".into()) });
        assert_eq!(of("", Some("/e"), None).data, Some("/e".into()));
        assert_eq!(of("--home=here", None, None), Place::default());
    }

    #[test]
    fn without_a_word_the_window_opens() {
        assert!(asked("", None).is_none());
        assert!(asked("--data /x", Some("/y")).is_none());
    }

    #[cfg(unix)]
    #[test]
    fn a_launchers_words_are_read() {
        let a = asked("--prepare --game=/a.7z --data /d --level high --level full --missions none", Some("/y")).unwrap().unwrap();
        assert_eq!(a, Asked { play: false, data: "/d".into(), game: Some("/a.7z".into()), level: "full".into(), missions: "none".into() });
        let b = asked("--play", Some("/y")).unwrap().unwrap();
        assert!(b.play && b.data == Path::new("/y"));
        assert!(asked("--play", None).unwrap().is_err());
        assert!(asked("--prepare --data /d --level best", None).unwrap().is_err());
    }

    #[test]
    fn a_build_is_made_again_only_when_something_is_missing() {
        let ask = |level: &str, missions: &str| Asked { play: false, data: "/d".into(), game: None, level: level.into(), missions: missions.into() };
        let some = json!({"version": "0.2.0", "level": "high", "missions": [3, 7]});
        assert!(enough(&some, "0.2.0", &ask("quick", "none")));
        assert!(enough(&some, "0.2.0", &ask("high", "7")));
        assert!(!enough(&some, "0.2.0", &ask("high", "7,9")));
        assert!(!enough(&some, "0.2.0", &ask("high", "all")));
        assert!(!enough(&some, "0.2.0", &ask("full", "none")));
        assert!(!enough(&some, "0.2.1", &ask("high", "none")));
        assert!(enough(&json!({"version": "0.2.0", "level": "high"}), "0.2.0", &ask("high", "all")));
        assert!(!enough(&json!({"level": "high"}), "0.2.0", &ask("high", "all")));
    }
}
