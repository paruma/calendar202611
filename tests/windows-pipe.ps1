$ErrorActionPreference = 'Stop'
function Invoke-CalendarPipe($request) {
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $pipe = [IO.Pipes.NamedPipeClientStream]::new('.', "paruma.calendar202611.$sid", [IO.Pipes.PipeDirection]::InOut)
    try {
        $pipe.Connect(5000)
        $encoding = [Text.UTF8Encoding]::new($false)
        $writer = [IO.StreamWriter]::new($pipe, $encoding, 1024, $true)
        $reader = [IO.StreamReader]::new($pipe, $encoding, $false, 1024, $true)
        $writer.WriteLine(($request | ConvertTo-Json -Depth 20 -Compress))
        $writer.Flush()
        $pending = $reader.ReadLineAsync()
        if (-not $pending.Wait(15000)) { throw 'Pipe response timed out' }
        $text = $pending.Result
        if (-not $text) { throw 'Empty pipe response' }
        return ($text | ConvertFrom-Json)
    } finally {
        if ($writer) { $writer.Dispose() }
        if ($reader) { $reader.Dispose() }
        $pipe.Dispose()
    }
}
function Assert-True($value, $label) { if (-not $value) { throw "Failed: $label" }; Write-Output "PASS: $label" }
$date = '2099-12-28'
$before = Invoke-CalendarPipe @{op='get';date=$date}
Assert-True $before.ok 'get'
if ($before.result.events.Count) { throw 'Use a free test day' }
$items = @(@{op='add';title='A';start=600;end=660},@{op='add';title='B';start=620;end=680})
$added = Invoke-CalendarPipe @{op='batch';changes=$items;date=$date}
Assert-True $added.ok 'batch'
try {
    Assert-True ($added.result.events.Count -eq 2) 'two appointments'
    Assert-True ($added.result.visibleDate -eq $before.result.visibleDate) 'unchanged date'
    $undo = Invoke-CalendarPipe @{op='undo';date=$date}
    Assert-True ($undo.ok -and !$undo.result.events.Count) 'undo'
    $redo = Invoke-CalendarPipe @{op='redo';date=$date}
    Assert-True ($redo.ok -and $redo.result.events.Count -eq 2) 'redo'
    $bad = Invoke-CalendarPipe @{op='batch';date=$date;changes=@($items[0],@{op='remove';id='unknown'})}
    Assert-True (!$bad.ok) 'reject invalid batch'
    $state = Invoke-CalendarPipe @{op='get';date=$date}
    Assert-True ($state.result.events.Count -eq 2) 'atomic batch'
    $window = Invoke-CalendarPipe @{op='window';action='status'}
    Assert-True $window.ok 'window'
} finally {
    $remove = @($added.result.events | ForEach-Object { @{op='remove';id=$_.id} })
    $result = Invoke-CalendarPipe @{op='batch';date=$date;changes=$remove}
    Assert-True ($result.ok -and !$result.result.events.Count) 'cleanup'
}
