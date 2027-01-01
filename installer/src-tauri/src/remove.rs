//! Takes the game away again: what the setup and the build put into its folder, by name, and the shortcuts that lead there. Whatever else lies in the folder stays,
//! and so do photos, settings and progress, unless the player says so of the last two. The copy of 2005 is only touched where it is the one the setup unpacked itself.

use crate::{payload, places};
use std::fs;
use std::io;
use std::path::{Path, PathBuf};

/// All that is ours in the folder of a game. tools/ and VERSION go last: as long as they are there, the folder is known as ours, and one can try again.
const OURS: [&str; 20] = [
    "content",
    "original",
    "engine",
    "python",
    "prototype",
    "decomp",
    "assets",
    "docs",
    ".unpacking",
    "README.md",
    "HOW-IT-WORKS.md",
    "CREDITS.md",
    "LICENSE.md",
    "BASE",
    "recomplauncher.json",
    "AllianceReimagined.sh",
    "AllianceReimagined.bat",
    payload::KEPT,
    "tools",
    "VERSION",
];

/// Why this folder is not to be touched.
pub fn refused(home: &Path) -> Option<&'static str> {
    if !home.is_absolute() || !places::ours(home) {
        Some("There is no game of ours in this folder.")
    } else if home.join(".git").exists() {
        Some("This is a folder with the game's source code. The setup does not remove it.")
    } else {
        None
    }
}

fn size(at: &Path) -> u64 {
    match fs::symlink_metadata(at) {
        Ok(m) if m.is_dir() => fs::read_dir(at).map_or(0, |d| d.flatten().map(|e| size(&e.path())).sum()),
        Ok(m) => m.len(),
        Err(_) => 0,
    }
}

/// The GB that come free.
pub fn weight(home: &Path) -> f64 {
    OURS.iter().map(|n| size(&home.join(n))).sum::<u64>() as f64 / 1e9
}

/// A file or folder. A link goes, and what it leads to stays. What is not there is gone already.
fn away(at: &Path) -> io::Result<()> {
    let done = match fs::symlink_metadata(at) {
        Ok(m) if m.is_dir() => fs::remove_dir_all(at),
        Ok(_) => fs::remove_file(at),
        Err(e) => Err(e),
    };
    done.or_else(|e| if e.kind() == io::ErrorKind::NotFound { Ok(()) } else { Err(io::Error::new(e.kind(), format!("{}: {e}", at.display()))) })
}

/// Empties the folder of what is ours. `busy` is this very program when it lies there and cannot go while it runs (Windows); system::after_us takes it.
/// Answers whether the folder holds other things, and so stays.
pub fn game(home: &Path, busy: Option<&Path>) -> io::Result<bool> {
    // What an update or a copy of the setup left half done.
    for e in fs::read_dir(home)?.flatten() {
        let n = e.file_name().to_string_lossy().to_string();
        if n.starts_with(".update-") || n == format!("{}.part", payload::KEPT) {
            away(&e.path())?;
        }
    }
    for n in OURS {
        let at = home.join(n);
        if busy != Some(at.as_path()) {
            away(&at)?;
        }
    }
    let others = fs::read_dir(home)?.flatten().any(|e| busy != Some(e.path().as_path()));
    if !others && busy.is_none() {
        fs::remove_dir(home)?;
    }
    Ok(others)
}

/// The shortcuts that open this game. One of the same name for a game elsewhere stays.
pub fn shortcuts(folders: &[PathBuf], home: &Path) {
    for f in folders.iter().flat_map(|f| [f.join("alliance-reimagined.desktop"), f.join("Alliance Reimagined.lnk")]) {
        if fs::read(&f).is_ok_and(|b| leads(&b, home)) {
            let _ = fs::remove_file(f);
        }
    }
}

/// Whether a shortcut names this folder: a .desktop file as text, a .lnk in two bytes a letter.
fn leads(file: &[u8], home: &Path) -> bool {
    let word = format!("--home={}\"", home.to_string_lossy());
    let quoted = format!("--home=\"{}\"", home.to_string_lossy());
    let wide = |s: &str| s.encode_utf16().flat_map(u16::to_le_bytes).collect::<Vec<u8>>();
    #[cfg(unix)]
    let text = crate::system::quoted(&word[..word.len() - 1]).into_bytes();
    #[cfg(windows)]
    let text = word.clone().into_bytes();
    [text, wide(&quoted)].iter().any(|w| file.windows(w.len()).any(|p| p == w.as_slice()))
}

/// Settings and progress, which the engine keeps in a folder with the game's name (session.gd).
pub fn saves(data: &Path) -> io::Result<()> {
    away(&data.join(if cfg!(windows) { "Godot" } else { "godot" }).join("app_userdata").join("Alliance Reimagined"))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn folder(name: &str) -> PathBuf {
        let d = std::env::temp_dir().join(format!("sg1-remove-{name}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&d);
        fs::create_dir_all(&d).unwrap();
        d
    }

    fn built(home: &Path) {
        for n in OURS {
            if n.contains('.') && !n.starts_with('.') || ["VERSION", "BASE"].contains(&n) {
                fs::write(home.join(n), "x").unwrap();
            } else {
                fs::create_dir_all(home.join(n).join("deep")).unwrap();
                fs::write(home.join(n).join("deep/file"), "1234").unwrap();
            }
        }
        fs::write(home.join("tools/build.py"), "").unwrap();
    }

    #[test]
    fn all_of_ours_goes_and_the_folder_too() {
        let d = folder("all");
        let home = d.join("a home");
        fs::create_dir(&home).unwrap();
        assert!(refused(&home).is_some());
        built(&home);
        fs::create_dir(home.join(".update-x1")).unwrap();
        assert!(refused(&home).is_none() && weight(&home) > 0.0);
        assert!(!game(&home, None).unwrap());
        assert!(!home.exists() && d.exists());
        fs::remove_dir_all(d).unwrap();
    }

    #[test]
    fn what_is_not_ours_stays() {
        let d = folder("others");
        built(&d);
        fs::write(d.join("my letter.txt"), "").unwrap();
        fs::create_dir(d.join("Alliance 2005")).unwrap();
        assert!(game(&d, None).unwrap());
        let mut left: Vec<_> = fs::read_dir(&d).unwrap().flatten().map(|e| e.file_name()).collect();
        left.sort();
        assert_eq!(left, ["Alliance 2005", "my letter.txt"]);
        assert!(refused(&d).is_some());
        fs::remove_dir_all(d).unwrap();
    }

    #[test]
    fn a_folder_with_the_source_is_refused() {
        let d = folder("source");
        built(&d);
        fs::create_dir(d.join(".git")).unwrap();
        assert!(refused(&d).is_some());
        fs::remove_dir_all(d).unwrap();
    }

    #[test]
    fn the_program_that_runs_waits() {
        let d = folder("busy");
        built(&d);
        let us = d.join(payload::KEPT);
        assert!(!game(&d, Some(&us)).unwrap());
        assert_eq!(fs::read_dir(&d).unwrap().count(), 1);
        fs::remove_dir_all(d).unwrap();
    }

    #[cfg(unix)]
    #[test]
    fn a_link_goes_and_its_end_stays() {
        let d = folder("link");
        let (home, far) = (d.join("home"), d.join("far"));
        for p in [&home, &far] {
            fs::create_dir(p).unwrap();
        }
        fs::write(far.join("kept"), "").unwrap();
        fs::create_dir(home.join("tools")).unwrap();
        fs::write(home.join("tools/build.py"), "").unwrap();
        std::os::unix::fs::symlink(&far, home.join("content")).unwrap();
        assert!(!game(&home, None).unwrap());
        assert!(far.join("kept").exists() && !home.exists());
        fs::remove_dir_all(d).unwrap();
    }

    #[cfg(unix)]
    #[test]
    fn only_shortcuts_to_this_game_go() {
        let d = folder("links");
        let home = d.join("games $1/Alliance");
        crate::system::shortcut(&d, &home, Path::new("/opt/setup"), false).unwrap();
        let link = d.join("alliance-reimagined.desktop");
        shortcuts(std::slice::from_ref(&d), &d.join("games $1/Alli"));
        assert!(link.exists());
        shortcuts(std::slice::from_ref(&d), &home);
        assert!(!link.exists());
        fs::remove_dir_all(d).unwrap();
    }

    #[test]
    fn a_windows_shortcut_is_read() {
        let wide = |s: &str| s.encode_utf16().flat_map(u16::to_le_bytes).collect::<Vec<u8>>();
        let file = [vec![76, 0, 1], wide("--home=\"C:\\Games\\Alliance\"")].concat();
        assert!(leads(&file, Path::new("C:\\Games\\Alliance")) && !leads(&file, Path::new("C:\\Games\\All")));
    }
}
