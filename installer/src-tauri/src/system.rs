//! What differs between Linux and Windows: starting other programs, keeping the computer awake, entries in the menu.

use std::io;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};

/// What an AppImage puts into its own environment. The engine and Python would load our libraries instead of their own.
#[cfg(unix)]
const OURS: [&str; 9] = ["LD_LIBRARY_PATH", "LD_PRELOAD", "APPDIR", "APPIMAGE", "ARGV0", "OWD", "PYTHONHOME", "PYTHONPATH", "GDK_BACKEND"];

/// The value without the parts that point into our AppImage; None when nothing is left.
#[cfg(unix)]
fn without(value: &str, bundle: &str) -> Option<String> {
    let rest: Vec<_> = value.split(':').filter(|p| !p.starts_with(bundle)).collect();
    let rest = rest.join(":");
    (!rest.is_empty()).then_some(rest)
}

/// A command with a clean environment, without a console window, in a group of its own.
pub fn command(program: &Path) -> Command {
    let mut c = Command::new(program);
    c.stdin(Stdio::null());
    #[cfg(unix)]
    {
        use std::os::unix::process::CommandExt;
        if let Ok(bundle) = std::env::var("APPDIR") {
            for (name, value) in std::env::vars_os() {
                let Some(value) = value.to_str().filter(|v| v.contains(&bundle)) else {
                    continue;
                };
                match without(value, &bundle) {
                    Some(rest) => c.env(name, rest),
                    None => c.env_remove(name),
                };
            }
            for name in OURS {
                c.env_remove(name);
            }
        }
        c.process_group(0);
    }
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        c.creation_flags(0x0800_0000 | 0x0000_0200); // CREATE_NO_WINDOW, CREATE_NEW_PROCESS_GROUP
    }
    c
}

/// Where this program lies. An AppImage runs from a folder that goes away again, so there it is the file itself.
pub fn program() -> io::Result<PathBuf> {
    match std::env::var_os("APPIMAGE").filter(|_| cfg!(unix) && std::env::var_os("APPDIR").is_some()) {
        Some(p) => Ok(p.into()),
        None => std::env::current_exe(),
    }
}

/// Turns into that program, or waits for it: who started us then sees how long it runs and how it ends.
pub fn become_(mut c: Command) -> io::Result<i32> {
    #[cfg(unix)]
    {
        use std::os::unix::process::CommandExt;
        // It stays in our group: a launcher that ends us ends the game.
        // SAFETY: getpgrp only reads.
        c.process_group(unsafe { libc::getpgrp() });
        Err(c.exec())
    }
    #[cfg(windows)]
    Ok(c.status()?.code().unwrap_or(1))
}

/// A program and what it started.
pub fn kill(child: &mut Child) {
    #[cfg(unix)]
    // SAFETY: a signal to the group that command() made for this child, which is not waited for yet.
    unsafe {
        libc::kill(-(child.id() as i32), libc::SIGTERM);
    }
    #[cfg(windows)]
    let _ = command(Path::new("taskkill")).args(["/T", "/F", "/PID", &child.id().to_string()]).status();
    let _ = child.wait();
}

/// While this lives, the computer does not go to sleep by itself.
pub struct Awake(#[cfg(unix)] Option<Child>);

impl Awake {
    #[cfg(unix)]
    pub fn new() -> Self {
        Awake(
            command(Path::new("systemd-inhibit"))
                .args(["--what=idle:sleep", "--who=Alliance Reimagined Setup"])
                // It ends with this program, also when somebody kills it.
                .args(["--why=The game is being built", "tail", "-s", "5", "-f", "/dev/null"])
                .arg(format!("--pid={}", std::process::id()))
                .stdout(Stdio::null())
                .stderr(Stdio::null())
                .spawn()
                .ok(),
        )
    }

    /// Windows counts this for the thread that asks, so it has to live on the one that watches the build.
    #[cfg(windows)]
    pub fn new() -> Self {
        use windows_sys::Win32::System::Power::*;
        // SAFETY: only sets flags for this thread.
        unsafe { SetThreadExecutionState(ES_CONTINUOUS | ES_SYSTEM_REQUIRED) };
        Awake()
    }
}

impl Drop for Awake {
    fn drop(&mut self) {
        #[cfg(unix)]
        if let Some(c) = &mut self.0 {
            kill(c);
        }
        #[cfg(windows)]
        // SAFETY: as above.
        unsafe {
            use windows_sys::Win32::System::Power::*;
            SetThreadExecutionState(ES_CONTINUOUS);
        }
    }
}

/// One word of a .desktop file's Exec line.
#[cfg(unix)]
pub fn quoted(path: &str) -> String {
    let mut s = String::from("\"");
    for c in path.chars() {
        match c {
            // The file's own escapes come first, then those of Exec.
            '\\' => s.push_str("\\\\\\\\"),
            '"' | '`' | '$' => {
                s.push_str("\\\\");
                s.push(c);
            }
            '%' => s.push_str("%%"),
            c => s.push(c),
        }
    }
    s + "\""
}

/// It opens the setup for that game.
#[cfg(unix)]
pub fn shortcut(folder: &Path, home: &Path, program: &Path, on_desktop: bool) -> io::Result<()> {
    use std::os::unix::fs::PermissionsExt;
    std::fs::create_dir_all(folder)?;
    let text = format!(
        "[Desktop Entry]\nType=Application\nName=Alliance Reimagined\nComment=Stargate SG-1: Alliance Reimagined\nExec=env {STAY} {} {}\nIcon={}\nCategories=Game;\nTerminal=false\n",
        quoted(&program.to_string_lossy()),
        quoted(&format!("--home={}", home.to_string_lossy())),
        home.join("prototype/icon.png").to_string_lossy().replace('\\', "\\\\"),
    );
    let to = folder.join("alliance-reimagined.desktop");
    std::fs::write(&to, text)?;
    // Desktops start one that lies on them only when it may be run.
    std::fs::set_permissions(&to, std::fs::Permissions::from_mode(if on_desktop { 0o755 } else { 0o644 }))
}

/// AppImageLauncher offers to move an AppImage elsewhere when it is started. The copy in the game's folder has to stay, or this shortcut leads nowhere.
#[cfg(unix)]
const STAY: &str = "APPIMAGELAUNCHER_DISABLE=1";

/// It opens the setup for that game.
#[cfg(windows)]
pub fn shortcut(folder: &Path, home: &Path, program: &Path, _on_desktop: bool) -> io::Result<()> {
    // The names go through the environment, so that no sign in them means anything to PowerShell.
    let script = "$s = (New-Object -ComObject WScript.Shell).CreateShortcut($env:SG1_LINK); $s.TargetPath = $env:SG1_PROGRAM; \
        $s.Arguments = '--home=\"' + $env:SG1_HOME + '\"'; $s.WorkingDirectory = $env:SG1_HOME; $s.IconLocation = $env:SG1_ICON; $s.Save()";
    std::fs::create_dir_all(folder)?;
    let ran = command(Path::new("powershell"))
        .args(["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-Command", script])
        .env("SG1_LINK", folder.join("Alliance Reimagined.lnk"))
        .env("SG1_PROGRAM", program)
        .env("SG1_HOME", home)
        .env("SG1_ICON", home.join("prototype").join("icon.ico"))
        .status()?;
    ran.success().then_some(()).ok_or_else(|| io::Error::other("Windows did not make the shortcut"))
}

/// Windows keeps a program that runs, and the folder its window works in. So a small script waits until we have ended and takes them: our program, the game's folder when it is empty then, and `rest`.
#[cfg(windows)]
pub fn after_us(program: Option<&Path>, home: &Path, rest: &[PathBuf]) -> io::Result<()> {
    let script = "Wait-Process -Id $env:SG1_US -ErrorAction SilentlyContinue; Start-Sleep 2; \
        if ($env:SG1_PROGRAM) { Remove-Item -LiteralPath $env:SG1_PROGRAM -Force; if (-not (Get-ChildItem -LiteralPath $env:SG1_HOME -Force)) { Remove-Item -LiteralPath $env:SG1_HOME } }; \
        foreach ($r in ($env:SG1_REST -split '\\|')) { if ($r) { Remove-Item -LiteralPath $r -Recurse -Force } }";
    command(Path::new("powershell"))
        .args(["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-Command", script])
        .current_dir(std::env::temp_dir())
        .env("SG1_US", std::process::id().to_string())
        .env("SG1_PROGRAM", program.unwrap_or(Path::new("")))
        .env("SG1_HOME", home)
        .env("SG1_REST", rest.iter().map(|p| p.to_string_lossy()).collect::<Vec<_>>().join("|"))
        .spawn()
        .map(|_| ())
}

/// Shows a folder in the file manager.
pub fn show(folder: &Path) -> io::Result<()> {
    let with = if cfg!(windows) { "explorer" } else { "xdg-open" };
    command(Path::new(with)).arg(folder).spawn().map(|_| ())
}

#[cfg(all(test, unix))]
mod tests {
    use super::*;

    #[test]
    fn our_own_parts_of_a_path_go() {
        assert_eq!(without("/tmp/.mount_x/usr/bin:/usr/bin", "/tmp/.mount_x").as_deref(), Some("/usr/bin"));
        assert_eq!(without("/tmp/.mount_x/usr", "/tmp/.mount_x"), None);
    }

    #[test]
    fn a_name_in_exec_is_safe() {
        assert_eq!(quoted("/a b/100%"), "\"/a b/100%%\"");
        assert_eq!(quoted("/a$b"), "\"/a\\\\$b\"");
    }
}
