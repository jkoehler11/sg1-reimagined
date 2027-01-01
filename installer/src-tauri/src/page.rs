//! Keeps the window alive. The page is drawn by a process of its own, which can crash during hours of building: then the page is read again and begin() tells it where it was.

use tauri::WebviewWindow;

/// The web view of Linux paints on the graphics card, and there its store of textures once broke after two hours. On the processor that store is not used.
#[cfg(target_os = "linux")]
pub fn paint_safely() {
    if std::env::var_os("WEBKIT_SKIA_ENABLE_CPU_RENDERING").is_none() {
        std::env::set_var("WEBKIT_SKIA_ENABLE_CPU_RENDERING", "1");
    }
}

/// A page that crashes each time would otherwise be read again for ever.
const MOST: u32 = 50;

pub fn come_back(window: &WebviewWindow) {
    #[cfg(target_os = "linux")]
    let _ = window.with_webview(move |w| {
        use webkit2gtk::WebViewExt;
        let times = std::cell::Cell::new(0);
        w.inner().connect_web_process_terminated(move |view, _| {
            times.set(times.get() + 1);
            if times.get() <= MOST {
                view.reload();
            }
        });
    });
    #[cfg(windows)]
    let _ = window.with_webview(move |w| {
        use webview2_com::Microsoft::Web::WebView2::Win32::*;
        use webview2_com::ProcessFailedEventHandler;
        let mut times = 0;
        let on_end = ProcessFailedEventHandler::create(Box::new(move |view, what| {
            let mut kind = COREWEBVIEW2_PROCESS_FAILED_KIND::default();
            if let (Some(view), Some(what)) = (view, what) {
                // SAFETY: both are alive while this is called, on the window's own thread.
                unsafe {
                    what.ProcessFailedKind(&mut kind)?;
                    times += 1;
                    if kind == COREWEBVIEW2_PROCESS_FAILED_KIND_RENDER_PROCESS_EXITED && times <= MOST {
                        view.Reload()?;
                    }
                }
            }
            Ok(())
        }));
        let mut token = Default::default();
        // SAFETY: called on the window's own thread, where the web view lives.
        unsafe {
            if let Ok(view) = w.controller().CoreWebView2() {
                let _ = view.add_ProcessFailed(&on_end, &mut token);
            }
        }
    });
}
