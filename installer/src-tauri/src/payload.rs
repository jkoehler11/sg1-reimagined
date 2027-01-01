//! The game's code, engine and tools as tools/package.py packs them, and how they get to where the game is to stay.
//! In the AppImage and the .deb it is a file beside the program. The .exe has it at its own end: the archive, its length (8 bytes), MARK.

use std::fs::{self, File};
use std::io::{self, Read, Seek, SeekFrom};
use std::path::{Path, PathBuf};

const MARK: &[u8; 16] = b"SG1-SETUP-LOAD-1";
/// All archives have the files in this folder.
const TOP: &str = "AllianceReimagined";
/// Parts that are replaced as a whole. engine/ is not: a build puts the models of the heads into it.
const PARTS: [&str; 5] = ["prototype", "tools", "decomp", "assets", "python"];

pub struct Payload {
    file: PathBuf,
    from: u64,
    pub size: u64,
}

pub fn find(resources: Option<PathBuf>) -> io::Result<Payload> {
    let beside = std::env::var_os("SG1_PAYLOAD").map(PathBuf::from).or_else(|| resources.map(|r| r.join("payload.tar.gz"))).filter(|p| p.is_file());
    if let Some(file) = beside {
        let size = file.metadata()?.len();
        return Ok(Payload { file, from: 0, size });
    }
    at_end(std::env::current_exe()?)
}

fn at_end(file: PathBuf) -> io::Result<Payload> {
    let missing = || io::Error::other("This setup is not complete. Please download it again.");
    let mut f = File::open(&file)?;
    let all = f.metadata()?.len();
    let mut tail = [0u8; 24];
    if all < 24 {
        return Err(missing());
    }
    f.seek(SeekFrom::End(-24))?;
    f.read_exact(&mut tail)?;
    let size = u64::from_le_bytes(tail[..8].try_into().unwrap());
    if &tail[8..] != MARK || size > all - 24 {
        return Err(missing());
    }
    Ok(Payload { file, from: all - 24 - size, size })
}

/// Counts what went through, for the bar.
struct Counted<R, F: FnMut(u64)>(R, u64, F);

impl<R: Read, F: FnMut(u64)> Read for Counted<R, F> {
    fn read(&mut self, to: &mut [u8]) -> io::Result<usize> {
        let n = self.0.read(to)?;
        self.1 += n as u64;
        (self.2)(self.1);
        Ok(n)
    }
}

/// "0.10.2" as numbers.
pub fn version(text: &str) -> Vec<u32> {
    text.trim().trim_start_matches('v').split('.').map(|p| p.parse().unwrap_or(0)).collect()
}

pub fn there(home: &Path) -> Option<String> {
    let v = fs::read_to_string(home.join("VERSION")).ok()?;
    Some(v.trim().to_string())
}

/// Puts everything into `home`. What was built there stays, and so does a newer version: the game updates its own code.
pub fn unpack(load: &Payload, home: &Path, ours: &str, mut share: impl FnMut(f64)) -> io::Result<()> {
    if there(home).is_some_and(|v| version(&v) >= version(ours)) {
        return Ok(());
    }
    fs::create_dir_all(home)?;
    let new = home.join(".unpacking");
    if new.exists() {
        fs::remove_dir_all(&new)?;
    }
    let mut f = File::open(&load.file)?;
    f.seek(SeekFrom::Start(load.from))?;
    let (size, mut last) = (load.size as f64, 0);
    let through = Counted(f.take(load.size), 0, |n| {
        if n - last > 1 << 20 {
            last = n;
            share(n as f64 / size);
        }
    });
    // unpack() refuses names that lead out of the folder.
    tar::Archive::new(flate2::read::GzDecoder::new(through)).unpack(&new)?;
    let from = new.join(TOP);
    if !from.join("tools/build.py").is_file() || !from.join("VERSION").is_file() {
        return Err(io::Error::other("The setup's archive is damaged. Please download it again."));
    }
    for part in PARTS {
        let to = home.join(part);
        if to.exists() {
            fs::remove_dir_all(&to)?;
        }
        fs::rename(from.join(part), to)?;
    }
    lay(&from.join("engine"), &home.join("engine"))?;
    // VERSION goes last: without it the next start unpacks again.
    let mut rest: Vec<_> = fs::read_dir(&from)?.collect::<Result<_, _>>()?;
    rest.sort_by_key(|e| e.file_name() == "VERSION");
    for e in rest.into_iter().filter(|e| e.path().is_file()) {
        fs::rename(e.path(), home.join(e.file_name()))?;
    }
    fs::remove_dir_all(&new)?;
    share(1.0);
    Ok(())
}

/// What the setup is called in the folder of a game.
pub const KEPT: &str = if cfg!(windows) { "AllianceReimagined.exe" } else { "AllianceReimagined-setup.AppImage" };

/// The setup comes along into the folder of the game, because the shortcuts open it and downloads get thrown away. On Windows it goes without its load:
/// the code is there by then, and an update brings its own. The .deb stays where the system has it. Answers which program the shortcuts are to open.
pub fn keep(home: &Path, ours: &str) -> io::Result<PathBuf> {
    let program = crate::system::program()?;
    let to = home.join(KEPT);
    if program == to || to.exists() && there(home).is_some_and(|v| version(&v) > version(ours)) {
        return Ok(to);
    }
    let load = if cfg!(windows) { at_end(program.clone()).ok() } else { None };
    if load.is_none() && std::env::var_os("APPDIR").is_none() {
        return Ok(if to.exists() { to } else { program });
    }
    let new = home.join(format!("{KEPT}.part"));
    match load {
        Some(l) => io::copy(&mut File::open(&program)?.take(l.from), &mut File::create(&new)?).map(|_| ())?,
        None => fs::copy(&program, &new).map(|_| ())?,
    }
    fs::rename(&new, &to)?;
    Ok(to)
}

/// Moves files over what is there.
fn lay(from: &Path, to: &Path) -> io::Result<()> {
    fs::create_dir_all(to)?;
    for e in fs::read_dir(from)? {
        let (e, at) = e.map(|e| (e.path(), to.join(e.file_name())))?;
        if e.is_dir() {
            lay(&e, &at)?;
        } else {
            fs::rename(e, at)?;
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Write;

    fn archive(version: &str) -> Vec<u8> {
        let mut t = tar::Builder::new(flate2::write::GzEncoder::new(Vec::new(), flate2::Compression::fast()));
        let mut put = |name: &str, text: &str| {
            let mut h = tar::Header::new_gnu();
            h.set_size(text.len() as u64);
            h.set_mode(0o755);
            h.set_cksum();
            t.append_data(&mut h, format!("{TOP}/{name}"), text.as_bytes()).unwrap();
        };
        for p in PARTS {
            put(&format!("{p}/new.txt"), version);
        }
        put("tools/build.py", "");
        put("engine/upscaler/tool", version);
        put("VERSION", version);
        t.into_inner().unwrap().finish().unwrap()
    }

    fn folder(name: &str) -> PathBuf {
        let d = std::env::temp_dir().join(format!("sg1-setup-{name}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&d);
        fs::create_dir_all(&d).unwrap();
        d
    }

    #[test]
    fn an_update_keeps_what_was_built() {
        let d = folder("update");
        let (exe, home) = (d.join("setup.exe"), d.join("a home"));
        let data = archive("0.3.0");
        let mut f = File::create(&exe).unwrap();
        f.write_all(b"the program").unwrap();
        f.write_all(&data).unwrap();
        f.write_all(&(data.len() as u64).to_le_bytes()).unwrap();
        f.write_all(MARK).unwrap();
        drop(f);
        for (file, text) in [("VERSION", "0.2.9"), ("tools/old.py", ""), ("content/x", "built"), ("engine/facekit/m", "head")] {
            fs::create_dir_all(home.join(file).parent().unwrap()).unwrap();
            fs::write(home.join(file), text).unwrap();
        }
        unpack(&at_end(exe).unwrap(), &home, "0.3.0", |_| ()).unwrap();
        assert_eq!(there(&home).as_deref(), Some("0.3.0"));
        assert!(!home.join("tools/old.py").exists() && home.join("tools/new.txt").exists());
        assert!(home.join("content/x").exists() && home.join("engine/facekit/m").exists());
        assert!(home.join("engine/upscaler/tool").exists() && !home.join(".unpacking").exists());
        fs::remove_dir_all(d).unwrap();
    }

    #[test]
    fn a_newer_game_stays() {
        let d = folder("newer");
        fs::write(d.join("VERSION"), "0.10.0\n").unwrap();
        let none = Payload { file: d.join("none"), from: 0, size: 0 };
        unpack(&none, &d, "0.9.0", |_| ()).unwrap();
        fs::remove_dir_all(d).unwrap();
    }

    #[test]
    fn a_program_without_its_load_says_so() {
        let d = folder("bare");
        fs::write(d.join("x"), [0u8; 100]).unwrap();
        assert!(at_end(d.join("x")).is_err());
        fs::remove_dir_all(d).unwrap();
    }
}
