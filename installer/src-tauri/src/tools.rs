//! Runs tools/build.py of the installed copy and passes on what it says, one JSON object a line. It says it into a file, so a build does not break when this window is gone.

use crate::system::{command, kill, Awake};
use serde_json::{json, Value};
use std::fs::{self, File};
use std::io::{self, Read, Seek, SeekFrom};
use std::path::{Path, PathBuf};
use std::process::{Child, Stdio};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;
use std::time::{Duration, Instant};

/// How many missions can be chosen (CHOICE in tools/build.py).
pub const MISSIONS: usize = 18;

pub struct Job {
    home: PathBuf,
    pub building: bool,
    stopping: Arc<AtomicBool>,
    over: Arc<AtomicBool>,
}

pub fn python(home: &Path) -> PathBuf {
    home.join(if cfg!(windows) { "python/python.exe" } else { "python/bin/python3" })
}

pub fn engine(home: &Path) -> io::Result<PathBuf> {
    let end = if cfg!(windows) { "win64.exe" } else { "linux.x86_64" };
    fs::read_dir(home.join("engine"))?
        .flatten()
        .map(|e| e.path())
        .find(|p| p.file_name().is_some_and(|n| n.to_string_lossy().starts_with("Godot") && n.to_string_lossy().ends_with(end)))
        .ok_or_else(|| io::Error::other("The game's engine is missing in this folder."))
}

/// A `bound` build ends when this program is gone, however that went: a launcher may just kill it. Else it goes on.
/// `what` is "estimate", "list" or "build"; `tell` gets each thing said, and at the end {"kind": "over", "what", "ok", "stopped", "text"}.
pub fn start(home: &Path, game: &str, what: &str, more: &[&str], bound: bool, tell: impl Fn(Value) + Send + 'static) -> io::Result<Job> {
    let work = home.join("content/build");
    fs::create_dir_all(&work)?;
    let (said, log) = (work.join(format!("said-{what}.txt")), work.join(format!("setup-{what}.log")));
    File::create(&said)?;
    let out = File::create(&log)?;
    let mut c = command(&python(home));
    c.arg(home.join("tools/build.py")).args(["--game", game, "--json", "--say"]).arg(&said).args(more);
    c.current_dir(home).env("PYTHONUTF8", "1").stdout(out.try_clone()?).stderr(Stdio::from(out));
    if bound {
        // Nothing is ever written there. build.py notices when it closes.
        c.env("SG1_BOUND", "1").stdin(Stdio::piped());
    }
    let child = c.spawn()?;
    let job = Job { home: home.into(), building: what == "build", stopping: Arc::default(), over: Arc::default() };
    let (stopping, over, what, building) = (job.stopping.clone(), job.over.clone(), what.to_string(), job.building);
    std::thread::spawn(move || {
        let _awake = building.then(Awake::new);
        let ok = follow(child, &said, &stopping, building, &tell);
        let text = fs::read_to_string(&log).unwrap_or_default();
        let last = text.lines().rfind(|l| !l.trim().is_empty()).unwrap_or("").to_string();
        over.store(true, Ordering::SeqCst);
        tell(json!({"kind": "over", "what": what, "ok": ok, "stopped": stopping.load(Ordering::SeqCst), "text": last}));
    });
    Ok(job)
}

fn follow(mut child: Child, said: &Path, stopping: &AtomicBool, building: bool, tell: &impl Fn(Value)) -> bool {
    let (mut at, mut asked) = (0, None::<Instant>);
    loop {
        // Asked first, so that its last words are not missed.
        let ended = child.try_wait().ok().flatten();
        for line in new_lines(said, &mut at).unwrap_or_default().lines() {
            if let Ok(mut v) = serde_json::from_str::<Value>(line) {
                if v["kind"] == "failed" {
                    v["network"] = json!(broke_off(said.parent().unwrap_or(said), &v));
                }
                tell(v);
            }
        }
        if let Some(status) = ended {
            return status.success();
        }
        if stopping.load(Ordering::SeqCst) {
            // A build ends its own tools when it is asked to (stop()). To kill it at once could leave files half written.
            let since = asked.get_or_insert_with(Instant::now).elapsed();
            if !building || since > Duration::from_secs(30) {
                kill(&mut child);
                return false;
            }
        }
        std::thread::sleep(Duration::from_millis(150));
    }
}

/// Whether a step failed for the network, so that trying again may be all it needs. A tool's own words are at the end of its log.
fn broke_off(work: &Path, failed: &Value) -> bool {
    let name = failed["name"].as_str().unwrap_or("").replace(['/', '\\'], "");
    let log = fs::read(work.join(name + ".log")).unwrap_or_default();
    let end = String::from_utf8_lossy(&log[log.len().saturating_sub(3000)..]).to_string() + failed["text"].as_str().unwrap_or("");
    let end = end.to_lowercase();
    ["urlopen", "urllib.error", "connectionreset", "connection reset", "incompleteread", "timed out", "getaddrinfo", "remotedisconnected", "contenttooshort"]
        .iter()
        .any(|w| end.contains(w))
}

/// Whole lines only: the last may still be being written.
fn new_lines(file: &Path, at: &mut u64) -> io::Result<String> {
    let mut f = File::open(file)?;
    f.seek(SeekFrom::Start(*at))?;
    let mut data = Vec::new();
    f.read_to_end(&mut data)?;
    data.truncate(data.iter().rposition(|b| *b == b'\n').map_or(0, |n| n + 1));
    *at += data.len() as u64;
    Ok(String::from_utf8_lossy(&data).into())
}

impl Job {
    pub fn running(&self) -> bool {
        !self.over.load(Ordering::SeqCst)
    }

    /// Asks it to stop; "over" comes when it has.
    pub fn stop(&self) {
        if self.building {
            let _ = fs::write(self.home.join("content/build/turn"), "stop");
        }
        self.stopping.store(true, Ordering::SeqCst);
    }

    /// Stops it and waits, for the end of the program.
    pub fn end(&self) {
        self.stop();
        let from = Instant::now();
        while self.running() && from.elapsed() < Duration::from_secs(40) {
            std::thread::sleep(Duration::from_millis(100));
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_lost_connection_is_told_from_other_failures() {
        let d = std::env::temp_dir().join(format!("sg1-net-{}", std::process::id()));
        fs::create_dir_all(&d).unwrap();
        fs::write(d.join("free.log"), "Traceback\nurllib.error.URLError: <urlopen error [Errno 104]>\n").unwrap();
        fs::write(d.join("rocks.log"), "ValueError: no rocks\n").unwrap();
        assert!(broke_off(&d, &json!({"name": "free", "text": "stopped with 1"})));
        assert!(broke_off(&d, &json!({"name": "heads", "text": "<urlopen error [Errno 104] Connection reset by peer>"})));
        assert!(!broke_off(&d, &json!({"name": "rocks", "text": "stopped with 1"})));
        fs::remove_dir_all(d).unwrap();
    }

    #[test]
    fn half_a_line_waits() {
        let f = std::env::temp_dir().join(format!("sg1-lines-{}", std::process::id()));
        let mut at = 0;
        fs::write(&f, "{\"a\": 1}\n{\"b\"").unwrap();
        assert_eq!(new_lines(&f, &mut at).unwrap(), "{\"a\": 1}\n");
        fs::write(&f, "{\"a\": 1}\n{\"b\": 2}\n").unwrap();
        assert_eq!(new_lines(&f, &mut at).unwrap(), "{\"b\": 2}\n");
        assert_eq!(new_lines(&f, &mut at).unwrap(), "");
        fs::remove_file(f).unwrap();
    }
}
