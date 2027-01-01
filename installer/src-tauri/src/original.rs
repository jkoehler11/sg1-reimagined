//! The game of 2005 as people have it: one .7z or .zip. It is unpacked beside the new game and stays there, since a higher level or an update reads it again.

use std::collections::BTreeSet;
use std::fs::{self, File};
use std::io::{self, BufReader, BufWriter, Read, Write};
use std::path::{Path, PathBuf};

const WHOLE: &str = ".whole"; // written last: names the archive it all came from

fn end(file: &Path) -> String {
    file.extension().unwrap_or_default().to_string_lossy().to_lowercase()
}

pub fn readable(file: &Path) -> bool {
    file.is_file() && matches!(end(file).as_str(), "7z" | "zip")
}

fn wrong(e: impl std::fmt::Display) -> io::Error {
    io::Error::other(e.to_string())
}

type Seven = sevenz_rust2::ArchiveReader<BufReader<File>>;

fn seven(file: &Path) -> io::Result<Seven> {
    Seven::new(BufReader::new(File::open(file)?), sevenz_rust2::Password::empty()).map_err(|e| wrong(format!("This archive cannot be read ({e}).")))
}

fn zip(file: &Path) -> io::Result<zip::ZipArchive<BufReader<File>>> {
    zip::ZipArchive::new(BufReader::new(File::open(file)?)).map_err(|e| wrong(format!("This archive cannot be read ({e}).")))
}

fn unknown() -> io::Error {
    wrong("Only .7z and .zip archives can be read. Unpack this one yourself, then choose the folder.")
}

/// The names of all folders that hold something, wherever in the archive they are. Reads only its list.
pub fn folders(file: &Path) -> io::Result<BTreeSet<String>> {
    let names: Vec<String> = match end(file).as_str() {
        "7z" => seven(file)?.archive().files.iter().filter(|f| !f.is_directory()).map(|f| f.name().to_string()).collect(),
        "zip" => zip(file)?.file_names().filter_map(|n| n.ok()).filter(|n| !n.ends_with('/')).map(String::from).collect(),
        _ => return Err(unknown()),
    };
    let mut out = BTreeSet::new();
    for n in names {
        let n = n.replace('\\', "/");
        let mut parts: Vec<_> = n.split('/').map(String::from).collect();
        parts.pop();
        out.extend(parts);
    }
    Ok(out)
}

/// Where a file of the archive goes; None for a name that leads elsewhere.
fn inside(to: &Path, name: &str) -> Option<PathBuf> {
    let mut at = to.to_path_buf();
    for part in name.replace('\\', "/").split('/').filter(|p| !p.is_empty() && *p != ".") {
        if part == ".." || part.contains([':', '\0']) {
            return None;
        }
        at.push(part);
    }
    (at != to).then_some(at)
}

pub fn unpack(file: &Path, to: &Path, mut share: impl FnMut(f64)) -> io::Result<()> {
    let mark = format!("{} {}", file.file_name().unwrap_or_default().to_string_lossy(), file.metadata()?.len());
    if fs::read_to_string(to.join(WHOLE)).is_ok_and(|m| m == mark) {
        return Ok(());
    }
    // Only ever made by this setup, inside the game's own folder.
    if to.exists() {
        fs::remove_dir_all(to)?;
    }
    fs::create_dir_all(to)?;
    let (mut done, mut last) = (0u64, 0u64);
    let mut put = |name: &str, from: &mut dyn Read, all: u64| -> io::Result<()> {
        let Some(at) = inside(to, name) else {
            return io::copy(from, &mut io::sink()).map(|_| ());
        };
        fs::create_dir_all(at.parent().unwrap_or(to))?;
        let mut f = BufWriter::new(File::create(at)?);
        let mut piece = vec![0; 1 << 17];
        loop {
            let n = from.read(&mut piece)?;
            if n == 0 {
                return f.flush();
            }
            f.write_all(&piece[..n])?;
            done += n as u64;
            if done - last > 8 << 20 {
                last = done;
                share(done as f64 / all.max(1) as f64);
            }
        }
    };
    if end(file) == "7z" {
        let mut a = seven(file)?;
        let all = a.archive().files.iter().map(|f| f.size()).sum();
        let mut failed = None;
        let ran = a.for_each_entries(|e, from| {
            if e.is_directory() {
                return Ok(true);
            }
            let r = put(e.name(), from, all);
            let on = r.is_ok();
            failed = r.err();
            Ok(on)
        });
        if let Some(e) = failed {
            return Err(e);
        }
        ran.map_err(wrong)?;
    } else if end(file) == "zip" {
        let mut a = zip(file)?;
        let all = (0..a.len()).filter_map(|n| a.by_index_raw(n).ok().map(|f| f.size())).sum();
        for n in 0..a.len() {
            let mut f = a.by_index(n).map_err(wrong)?;
            if !f.is_dir() {
                let name = f.name().map_err(wrong)?.to_string();
                put(&name, &mut f, all)?;
            }
        }
    } else {
        return Err(unknown());
    }
    fs::write(to.join(WHOLE), mark)?;
    share(1.0);
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_stay_inside() {
        let to = Path::new("/x/original");
        assert_eq!(inside(to, "A\\Maps\\M00.umap"), Some(to.join("A/Maps/M00.umap")));
        assert_eq!(inside(to, "../../home"), None);
        assert_eq!(inside(to, "C:/Windows"), None);
        assert_eq!(inside(to, "/etc/x"), Some(to.join("etc/x")));
        assert_eq!(inside(to, "/"), None);
    }

    #[test]
    fn a_zip_becomes_a_game() {
        let d = std::env::temp_dir().join(format!("sg1-zip-{}", std::process::id()));
        let _ = fs::remove_dir_all(&d);
        fs::create_dir_all(&d).unwrap();
        let file = d.join("Alliance.zip");
        let mut z = zip::ZipWriter::new(File::create(&file).unwrap());
        for n in crate::places::NEEDED {
            z.start_file(format!("The Alliance/{n}/a"), zip::write::SimpleFileOptions::default()).unwrap();
            z.write_all(b"some").unwrap();
        }
        z.finish().unwrap();
        let g = crate::places::game(&file);
        assert!(g.ok && g.archive);
        unpack(&file, &d.join("original"), |_| ()).unwrap();
        let g = crate::places::game(&d.join("original"));
        assert!(g.ok && !g.archive && g.path.ends_with("The Alliance"));
        fs::write(d.join("x.rar"), "").unwrap();
        assert!(crate::places::game(&d.join("x.rar")).problem.is_some());
        fs::remove_dir_all(d).unwrap();
    }

    /// With the real one: SG1_ORIGINAL=FILE cargo test --release -- --ignored
    #[test]
    #[ignore]
    fn the_real_archive() {
        let file = PathBuf::from(std::env::var("SG1_ORIGINAL").unwrap());
        assert!(crate::places::game(&file).ok);
        let to = std::env::temp_dir().join("sg1-original");
        let from = std::time::Instant::now();
        unpack(&file, &to, |s| println!("{:.0}% {:?}", s * 100.0, from.elapsed())).unwrap();
        assert!(crate::places::game(&to).ok);
    }
}
