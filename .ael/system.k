import ael
import ael.impl
import ael.ref

ael.Requirement("plan_day") {
    title = "一日の予定をマウスで組む"
    statement = "今日の現在時刻付近を開く。前日と翌日に移動できる。空白のクリックで原則60分、ドラッグで選択範囲を提案し、重なる予定は横に並べる。本体で移動、上下端で伸縮、クリックで編集と削除、右クリックメニューからも削除できる。"
}

ael.Component("calendar") {
    aliases = ["index.html"]
    title = "日表示カレンダー"
    statement = "単一のHTMLで、日付ごとにタイトル、開始・終了時刻を表示し、ブラウザのlocalStorageに保存する。"
    satisfies = [ref.requirement("plan_day")]
    preserves = [ref.invariant("day_range")]
}

ael.Invariant("day_range") {
    title = "日付をまたがない分単位の予定"
    statement = "開始と終了は当日0時からの分数で、どちらも整数とする。0 ≦ 開始 < 終了 ≦ 1440 を満たす。"
    scope = [ref.component("calendar")]
}

ael.Decision("popup") {
    title = "予定の登録と編集をポップアップに統一する"
    statement = "タイトル、開始、終了をポップアップで確認して保存する。"
    rationale = "枠内入力との比較後、利用者が時刻も調整できる方式Bを選んだ。"
    governs = [ref.component("calendar")]
}

ael.Decision("settings") {
    title = "右クリックで表示と操作の単位を変更する"
    statement = "1時間の高さとマウス操作の時間単位（1・5・10・15分）を localStorage に保存する。手入力は常に1分単位とする。設定を変更しても既存の予定の時刻は変えない。移動・伸縮時はドラッグによる時刻の変化量を、設定した時間単位に丸める。"
    rationale = "細かい単位で作成した予定を、後から粗い単位に変更しても読み込めるようにする。"
    governs = [ref.component("calendar")]
}

ael.Decision("stable_drag") {
    title = "予定の列をドラッグ中は固定する"
    statement = "移動や伸縮ではドラッグ中に縦方向の位置と長さだけを変更し、マウスを離してから重なる予定を並べ直す。登録・移動・伸縮中は表示領域の上下端で自動スクロールする。"
    rationale = "重なりが変化するたびに予定が左右に動いたり幅が変わったりすると、つかんだ予定を見失いやすい。"
    governs = [ref.component("calendar")]
}

ael.Decision("history") {
    title = "表示中の日の変更を取り消す"
    statement = "登録・編集・移動・伸縮・削除を保存ごとに記録し、Ctrl+Zで取り消し、Ctrl+Yでやり直す。文字入力中はブラウザの編集操作を優先する。"
    rationale = "表示していない日の予定や、別のタブで行った変更を上書きしないようにする。"
    governs = [ref.component("calendar")]
}

ael.Decision("desktop_plan") {
    title = "Tauri版の操作"
    statement = "Web版はブラウザだけで動かす。Tauri版では右クリックメニューによる最前面表示の切り替えと、AIが予定を操作するための名前付きパイプを提供する。"
    rationale = "TaskTreeと同じ操作感でウィンドウを扱い、AIからも操作できるようにする。OSに依存する処理はデスクトップ版で扱う。"
    governs = [ref.component("calendar")]
}

impl.Bind(ref.component("calendar")) {
    code = [impl.file("index.html")]
}

impl.Bind(ref.invariant("day_range")) {
    verified_by = [impl.file("tests/calendar.mjs")]
}

ael.Component("desktop") {
    title = "Windows版"
    statement = "単一起動で標準のタイトルバーを使い、常に最前面の設定だけを復元する。起動中に同じユーザーから届く名前付きパイプ要求を画面に渡す。"
    uses = [ael.Use(ref.component("calendar")) { purpose = "同じ保存処理と日別履歴で手動操作と一括操作を扱う。" }]
    preserves = [ref.invariant("pipe_requests")]
}

ael.Invariant("pipe_requests") {
    title = "要求形式の制限"
    statement = "定義した操作とフィールドのみを受け付ける。"
    scope = [ref.component("desktop")]
}

impl.Bind(ref.component("desktop")) {
    owns = [impl.glob("src-tauri/src/*.rs")]
    code = [impl.symbol("Operation", file="src-tauri/src/bridge.rs")]
}

impl.Bind(ref.invariant("pipe_requests")) {
    verified_by = [impl.symbol("accepts_only_known_operations_and_fields", file="src-tauri/src/bridge.rs")]
}

ael.Component("build") {
    title = "Windows版の配布"
    statement = "Web版を同梱してビルドし、実行ファイルとライセンス資料をまとめる。"
}

impl.Bind(ref.component("build")) {
    owns = [impl.glob("scripts/*.mjs"), impl.glob("src-tauri/build.rs")]
}
