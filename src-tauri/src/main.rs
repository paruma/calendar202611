#![windows_subsystem = "windows"]

mod bridge;
#[cfg(windows)]
mod pipe;

use bridge::{Bridge, Envelope, Reply};
use std::sync::Arc;
use tauri::{ipc::Channel, Manager};

#[tauri::command]
fn window_action(window: tauri::WebviewWindow, action: &str) -> Result<bool, String> {
    match action {
        "pin" => window.set_always_on_top(true),
        "unpin" => window.set_always_on_top(false),
        "focus" => window
            .unminimize()
            .and_then(|_| window.show())
            .and_then(|_| window.set_focus()),
        "minimize" => window.minimize(),
        "maximize" => window.maximize(),
        "restore" => window.unminimize().and_then(|_| window.unmaximize()),
        "status" => Ok(()),
        _ => return Err("不明なウィンドウ操作".into()),
    }
    .map_err(|e| e.to_string())?;
    window.is_always_on_top().map_err(|e| e.to_string())
}

#[tauri::command]
fn connect_pipe(state: tauri::State<Arc<Bridge>>, channel: Channel<Envelope>) {
    state.connect(channel);
}

#[tauri::command]
fn complete_pipe_request(
    state: tauri::State<Arc<Bridge>>,
    id: u64,
    reply: Reply,
) -> Result<(), String> {
    state.complete(id, reply)
}

fn main() {
    let builder = tauri::Builder::default();
    #[cfg(windows)]
    let builder = builder.plugin(tauri_plugin_single_instance::init(|app, _, _| {
        if let Some(window) = app.get_webview_window("main") {
            let _ = window.unminimize();
            let _ = window.show();
            let _ = window.set_focus();
        }
    }));
    builder
        .setup(|app| {
            #[cfg(windows)]
            for config in &app.config().app.windows {
                if let Some(window) = app.get_webview_window(&config.label) {
                    // Windows が初期配置を決めた後、実際のディスプレイの DPI でサイズを計算する。
                    let logical_size = tauri::LogicalSize::new(config.width, config.height);
                    let physical_size = logical_size.to_physical::<u32>(window.scale_factor()?);
                    if window.inner_size()? != physical_size {
                        window.set_size(physical_size)?;
                    }
                }
            }

            let bridge = Arc::new(Bridge::default());
            app.manage(bridge.clone());
            #[cfg(windows)]
            pipe::start(bridge)?;
            if let Some(window) = app.get_webview_window("main") {
                window.show()?;
            }
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            window_action,
            connect_pipe,
            complete_pipe_request
        ])
        .run(tauri::generate_context!())
        .expect("Task Calendar を起動できませんでした");
}
