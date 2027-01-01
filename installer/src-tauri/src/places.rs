//! The two folders the player shows: the game of 2005, and where the new one is to stay.

use serde::Serialize;
use std::fs;
use std::path::{Path, PathBuf};

pub const NEEDED: [&str; 5] = ["Maps", "System", "Textures", "Sounds", "Speech"];
const NAME: &str = "AllianceReimagined";

#[derive(Serialize)]
pub struct Game {
    /// The folder, or the archive as it was downloaded (original.rs).
    pub path: String,
    pub archive: bool,
    /// Why an archive cannot be read.
    pub problem: Option<String>,
    /// Each folder the build needs, and whether it is there.
    pub parts: Vec<(&'static str, bool)>,
    pub ok: bool,
}

/// Many copies have the game a few folders further in. So the folder that has the most of it is taken, the nearest first.
pub fn game(at: &Path) -> Game {
    if at.is_file() {
        let (parts, problem) = match crate::original::folders(at) {
            Ok(has) => (NEEDED.iter().map(|n| (*n, has.iter().any(|h| h == n))).collect(), None),
            Err(e) => (NEEDED.iter().map(|n| (*n, false)).collect::<Vec<_>>(), Some(e.to_string())),
        };
        return Game { path: at.to_string_lossy().into(), archive: true, ok: parts.iter().all(|p| p.1), parts, problem };
    }
    let count = |p: &Path| NEEDED.iter().filter(|n| p.join(n).is_dir()).count();
    let (mut best, mut most, mut row) = (at.to_path_buf(), count(at), vec![at.to_path_buf()]);
    for _ in 0..3 {
        if most == NEEDED.len() {
            break;
        }
        let mut next: Vec<PathBuf> =
            row.iter().filter_map(|p| fs::read_dir(p).ok()).flat_map(|d| d.flatten().take(200)).map(|e| e.path()).filter(|p| p.is_dir()).take(400).collect();
        next.sort();
        for p in &next {
            if count(p) > most {
                (best, most) = (p.clone(), count(p));
            }
        }
        row = next;
    }
    Game {
        parts: NEEDED.iter().map(|n| (*n, best.join(n).is_dir())).collect(),
        path: best.to_string_lossy().into(),
        ok: most == NEEDED.len(),
        archive: false,
        problem: None,
    }
}

#[derive(Serialize)]
pub struct Home {
    pub path: String,
    /// GB on that disk.
    pub free: f64,
    /// The version that is there already.
    pub version: Option<String>,
    /// An update of the code came since it was built.
    pub due: bool,
    /// The level that was finished there.
    pub built: Option<String>,
    /// The last level that was begun, and the 2005 game it was made from.
    pub level: Option<String>,
    pub game: Option<String>,
    pub problem: Option<String>,
}

pub fn ours(p: &Path) -> bool {
    p.join("VERSION").is_file() && p.join("tools/build.py").is_file() || p.join(".unpacking").is_dir()
}

/// A folder with other things in it gets one of its own for the game: a setup that writes over somebody's files would be a bad one.
pub fn home(at: &Path) -> Home {
    let full = fs::read_dir(at).is_ok_and(|mut d| d.next().is_some());
    let path = if full && !ours(at) { at.join(NAME) } else { at.to_path_buf() };
    let mut problem = None;
    if path != at && !ours(&path) && fs::read_dir(&path).is_ok_and(|mut d| d.next().is_some()) {
        problem = Some("There is a folder with this name already, and it holds something else. Please choose another.".into());
    }
    if path.join(".git").exists() {
        problem = Some("This is a folder with the game's source code. Please choose another.".into());
    }
    if !path.is_absolute() {
        problem = Some("Please choose a folder.".into());
    }
    let mut on = path.as_path();
    while !on.exists() {
        match on.parent() {
            Some(p) => on = p,
            None => break,
        }
    }
    if problem.is_none() && !writable(on) {
        problem = Some("The setup may not write there. Please choose another folder.".into());
    }
    let book: serde_json::Value = fs::read_to_string(path.join("content/build.json")).ok().and_then(|t| serde_json::from_str(&t).ok()).unwrap_or_default();
    let text = |k: &str| book[k].as_str().map(String::from);
    let version = crate::payload::there(&path);
    // build.py writes the version down when all is finished, and says "level" as soon as it begins.
    let whole = text("version").is_some() && path.join("content/MainMenu/level.gltf").is_file();
    Home {
        free: fs4::available_space(on).unwrap_or(0) as f64 / 1e9,
        due: whole && version.as_ref().is_some_and(|v| text("version").as_deref() != Some(v.as_str())),
        built: text("level").filter(|_| whole),
        level: text("level"),
        game: text("game"),
        version,
        problem,
        path: path.to_string_lossy().into(),
    }
}

/// A download that looks like the game of 2005, to offer it without being asked.
pub fn downloaded(folder: &Path) -> Option<Game> {
    fs::read_dir(folder)
        .ok()?
        .flatten()
        .map(|e| e.path())
        .filter(|p| {
            let n = p.file_name().unwrap_or_default().to_string_lossy().to_lowercase();
            n.contains("alliance") && (n.contains("sg-1") || n.contains("sg1") || n.contains("stargate")) && !n.contains("reimagined")
        })
        .filter(|p| p.is_dir() || crate::original::readable(p))
        .map(|p| game(&p))
        .find(|g| g.ok)
}

fn writable(folder: &Path) -> bool {
    let probe = folder.join(format!(".sg1-setup-{}", std::process::id()));
    let yes = fs::write(&probe, "").is_ok();
    let _ = fs::remove_file(probe);
    yes
}

#[cfg(test)]
mod tests {
    use super::*;

    fn folder(name: &str) -> PathBuf {
        let d = std::env::temp_dir().join(format!("sg1-places-{name}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&d);
        fs::create_dir_all(&d).unwrap();
        d
    }

    #[test]
    fn the_game_is_found_further_in() {
        let d = folder("game");
        assert!(!game(&d).ok);
        fs::create_dir_all(d.join("A/Saves")).unwrap();
        for n in NEEDED {
            fs::create_dir_all(d.join("Disc 1/Alliance").join(n)).unwrap();
        }
        let g = game(&d);
        assert!(g.ok && g.path.ends_with("Alliance"));
        fs::remove_dir(d.join("Disc 1/Alliance/Speech")).unwrap();
        let g = game(&d);
        assert!(!g.ok && g.path.ends_with("Alliance") && g.parts.contains(&("Speech", false)));
        fs::remove_dir_all(d).unwrap();
    }

    #[test]
    fn a_folder_with_other_things_stays_as_it_is() {
        let d = folder("home");
        assert_eq!(home(&d).path, d.to_string_lossy());
        fs::write(d.join("letter.txt"), "").unwrap();
        let h = home(&d);
        assert!(h.path.ends_with(NAME) && h.problem.is_none() && h.free > 0.0);
        fs::create_dir(d.join(NAME)).unwrap();
        fs::write(d.join(NAME).join("other"), "").unwrap();
        assert!(home(&d).problem.is_some());
        fs::remove_dir_all(d).unwrap();
    }

    #[test]
    fn a_build_that_was_stopped_is_not_a_finished_one() {
        let d = folder("half");
        for p in ["tools", "content/MainMenu"] {
            fs::create_dir_all(d.join(p)).unwrap();
        }
        for p in ["tools/build.py", "content/MainMenu/level.gltf"] {
            fs::write(d.join(p), "").unwrap();
        }
        fs::write(d.join("VERSION"), "0.2.0\n").unwrap();
        fs::write(d.join("content/build.json"), r#"{"level": "high", "game": "/g"}"#).unwrap();
        let h = home(&d);
        assert_eq!((h.built, h.level.as_deref(), h.game.as_deref()), (None, Some("high"), Some("/g")));
        fs::write(d.join("content/build.json"), r#"{"level": "high", "version": "0.2.0"}"#).unwrap();
        assert_eq!(home(&d).built.as_deref(), Some("high"));
        fs::remove_dir_all(d).unwrap();
    }
}
