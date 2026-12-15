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

ael.Decision("personal_calendar") {
    title = "個人のタスクを予定として登録するカレンダーを自作する"
    statement = "個人の予定は Task Calendar 内に保存し、Google カレンダーには登録しない。画面には一日の予定を組むために必要な操作だけを置く。"
    rationale = "個人のタスクをほかの人に共有せずに予定として扱いたい。作業中に画面の端に置く小さなウィンドウでは、用途に関係のない表示や操作が少ないほうが使いやすい。"
    governs = [ref.component("calendar")]
}

ael.Decision("daily_focus") {
    title = "一度に表示するのは一日分に絞る"
    statement = "長期的な予定は Google カレンダーで管理する。Task Calendar では一日の全体像を確認しながら、作業の進み具合に合わせて予定を組み替える。"
    rationale = "今日やることに集中したい。一日分に絞ると、小さなウィンドウにも予定を収めやすい。"
    governs = [ref.component("calendar")]
}

ael.Decision("task_tree") {
    title = "Task Tree と Task Calendar を独立させる"
    statement = "Task Tree にタスクを蓄積し、何をやるかを木構造で管理する。Task Calendar では、それをいつやるかを管理する。現時点では両アプリを直接連携させない。"
    rationale = "直接連携すると実装が複雑になる。必要なときは AI に両方のアプリを操作してもらえる。この判断はこの二つのアプリに限る。"
    governs = [ref.component("calendar"), ref.component("desktop")]
}

ael.Decision("scope") {
    title = "使いながら必要な機能を見極める"
    statement = "まずは時間の決まった予定を扱う。完了管理や実績の記録は、実際に使って必要になった段階で追加を検討する。"
    rationale = "最初の実装をシンプルに保ち、日々の作業で必要かどうかを確かめたい。"
    governs = [ref.component("calendar")]
}

ael.Decision("overlap") {
    title = "同じ時間帯に複数の予定を登録できるようにする"
    statement = "予定の重複を許し、重なる予定は横に並べる。"
    rationale = "使い慣れた Google カレンダーと同じ感覚で操作したい。AI を使った作業など、並行して進められるタスクもある。"
    governs = [ref.component("calendar")]
}

ael.Decision("popup") {
    title = "予定の登録と編集をポップアップに統一する"
    statement = "タイトル、開始、終了をポップアップで確認して保存する。"
    rationale = "ポップアップなら、ドラッグで選んだ開始・終了時刻を保存前に調整できる。"
    governs = [ref.component("calendar")]
}

ael.Decision("settings") {
    title = "右クリックで表示と操作の単位を変更する"
    statement = "1時間の高さとマウス操作の時間単位（1・5・10・15分）を localStorage に保存する。手入力は常に1分単位とする。設定を変更しても既存の予定の時刻は変えない。移動・伸縮時はドラッグによる時刻の変化量を、設定した時間単位に丸める。"
    rationale = "1時間の表示を高くすると短いタスクを扱いやすく、直近の1〜2時間に集中できる。一日の全体を見渡したいときは高さを抑えられる。操作の単位を粗くしても、細かい単位で登録した予定はそのまま扱いたい。"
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
    title = "普段は Tauri 版を使い、Web 版で手軽に試せるようにする"
    statement = "Windows では独立したウィンドウで起動し、右クリックで最前面表示を切り替えられるようにする。同じ画面を GitHub Pages に公開し、ダウンロードせずに操作を試せるようにする。"
    rationale = "ブラウザのタブに埋もれず、アドレスバーやブックマークバーに場所を取られずに、画面の端で予定を確認したい。最前面表示や AI からの操作も使いたい。"
    governs = [ref.component("calendar"), ref.component("desktop")]
}

ael.Decision("ai_access") {
    title = "AI から予定を操作できるようにする"
    statement = "起動中の Windows 版は名前付きパイプで操作を受け付ける。別の日の予定を変更しても表示日は維持する。手動操作と同じ日別の履歴を使い、一括変更は一度で取り消せるようにする。"
    rationale = "具体的な使い方はまだ決めていない。必要になったときに AI に操作を頼めるようにしておきたい。"
    governs = [ref.component("desktop")]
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
