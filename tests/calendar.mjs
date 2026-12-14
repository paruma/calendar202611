import assert from 'node:assert/strict';
import { before, after, test } from 'node:test';
import { chromium } from 'playwright';

let browser;
before(async () => { browser = await chromium.launch(); });
after(async () => { await browser?.close(); });

async function openCalendar(t) {
  const page = await browser.newPage({ timezoneId: 'Asia/Tokyo', viewport: { width: 1120, height: 760 } });
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  t.after(async () => {
    await page.close();
    assert.deepEqual(errors, []);
  });
  page.setDefaultTimeout(2000);
  await page.clock.setFixedTime(new Date('2026-12-31T11:30:00+09:00'));
  await page.goto(new URL('../index.html', import.meta.url).href);
  const grid = page.locator('#timeline');
  const box = await grid.boundingBox();
  assert.equal(await grid.evaluate(el => el.ownerDocument.defaultView.getComputedStyle(el).cursor), 'default');
  const hour = box.height / 24;
  const y = time => box.y + hour * time;
  const x = box.x + box.width / 3;
  async function drag(at, from, to) {
    await page.mouse.move(at, from);
    await page.mouse.down();
    await page.mouse.move(at, to, { steps: 8 });
    await page.mouse.up();
  }
  async function save(title) {
    await page.locator('input[type=text]:visible').first().fill(title);
    await page.keyboard.press('Enter');
    await page.locator('button.event').filter({ hasText: title }).first().waitFor();
  }
  return { page, grid, x, y, hour, drag, save, events: page.locator('button.event') };
}

test('今日を開き、空白クリックで60分登録し、年をまたいで表示と保存を確認', async t => {
  const { page, x, y, hour, events, save } = await openCalendar(t);
  assert.ok(y(11.5) > 180 && y(11.5) < 400);
  await page.mouse.click(x, y(12));
  await save('昼休み');
  assert.ok(Math.abs((await events.boundingBox()).height - hour) < 6);
  await page.locator('#next').click();
  assert.equal(await events.count(), 0);
  assert.match(await page.locator('header').innerText(), /2027年1月1日/);
  await page.locator('#prev').click();
  await events.click();
  await save('昼食');
  await page.reload();
  assert.match(await events.innerText(), /昼食/);
  await events.click();
  await page.getByRole('button', { name: '削除', exact: true }).click();
  assert.equal(await events.count(), 0);
});

test('逆向きに範囲選択し、重複する予定を並べる', async t => {
  const { page, x, y, hour, events, drag, save } = await openCalendar(t);
  await drag(x, y(12.25), y(11.75));
  await save('打ち合わせ');
  const first = await events.boundingBox();
  assert.ok(Math.abs(first.y - y(11.75)) < 4);
  assert.ok(Math.abs(first.height - hour / 2) < 5);
  await drag(x, y(11), y(12));
  await save('資料の確認');
  const [left, right] = await Promise.all([events.nth(0).boundingBox(), events.nth(1).boundingBox()]);
  assert.ok(left.x + left.width <= right.x || right.x + right.width <= left.x);
  await events.first().click({ button: 'right' });
  await page.getByRole('button', { name: '削除', exact: true }).click();
  await page.reload();
  assert.equal(await events.count(), 1);
});

test('移動・両端の伸縮は15分刻みで、Escで新規作成を中止できる', async t => {
  const { page, x, y, hour, events, drag, save } = await openCalendar(t);
  await page.mouse.click(x, y(10));
  await page.keyboard.press('Escape');
  await drag(x, y(11), y(12));
  await save('作業');
  await drag(x, y(11.5), y(12.03));
  const moved = await events.boundingBox();
  assert.ok(Math.abs(moved.y - y(11.5)) < 4);
  await drag(x, moved.y + 2, moved.y + 2 - hour / 4);
  const resized = await events.boundingBox();
  await drag(x, resized.y + resized.height - 2, resized.y + resized.height - 2 + hour / 4);
  await page.reload();
  const result = await events.boundingBox();
  assert.ok(Math.abs(result.y - y(11.25)) < 4);
  assert.ok(Math.abs(result.height - hour * 1.5) < 6);
});

test('最終枠は24時に収まり、日付をまたぐ入力や不正な時刻は保存しない', async t => {
  const { page, grid, x, hour, events, save } = await openCalendar(t);
  await grid.evaluate(el => el.parentElement.scrollTop = el.parentElement.scrollHeight);
  const bottom = (await grid.boundingBox()).y + 24 * hour;
  await page.mouse.click(x, bottom - hour / 4);
  await page.locator('#title-input').fill('読書');
  for (const value of ['00:15', '24:15', '23:60']) {
    await page.locator('#end-input').fill(value);
    await page.locator('#save').click();
    assert.equal(await events.count(), 0);
  }
  await page.locator('#start-input').fill('23:45');
  await page.locator('#end-input').fill('24:00');
  await save('読書');
  const result = await events.boundingBox();
  assert.ok(Math.abs(result.y + result.height - bottom) < 4);
  assert.ok(Math.abs(result.height - hour / 4) < 4);
});

test('重なりに出入りしてもドラッグ中は各列が動かず、離した時だけ並べ直す', async t => {
  const { page, x, y, events, save } = await openCalendar(t);
  await page.mouse.click(x, y(10));
  await save('移動元');
  await page.mouse.click(x, y(12));
  await save('固定');
  const moving = events.filter({hasText: '移動元'});
  const still = events.filter({hasText: '固定'});
  async function columns() {
    return Promise.all([moving, still].map(async el => {
      const { x, width } = await el.boundingBox();
      return [x, width];
    }));
  }
  const full = await columns();
  await page.mouse.move(x, y(10.5));
  await page.mouse.down();
  for (const time of [12.25, 12.75, 14, 12.75]) {
    await page.mouse.move(x, y(time), { steps: 3 });
    assert.deepEqual(await columns(), full);
    assert.ok(Math.abs((await moving.boundingBox()).y - y(time - 0.5)) < 3);
  }
  await page.mouse.up();
  const split = await columns();
  assert.ok(split[0][0] > split[1][0] && split[0][1] < full[0][1]);
  const right = split[0][0] + 20;
  await page.mouse.move(right, y(12.75));
  await page.mouse.down();
  await page.mouse.move(right, y(10.5), { steps: 4 });
  assert.deepEqual(await columns(), split);
  await page.mouse.up();
  assert.deepEqual(await columns(), full);
  await page.keyboard.press('Control+z');
  assert.deepEqual(await columns(), split);
  await page.keyboard.press('Control+y');
  assert.deepEqual(await columns(), full);
});

test('登録・編集・伸縮・右クリック削除を順に取り消し、再実行する', async t => {
  const { page, x, y, hour, events, drag, save } = await openCalendar(t);
  await page.mouse.click(x, y(11));
  await save('作業');
  await events.click();
  await page.keyboard.type('abc');
  await page.keyboard.press('Control+z');
  assert.equal(await page.locator('#title-input').inputValue(), '作業');
  await save('仕上げ');
  const box = await events.boundingBox();
  await drag(x, box.y + box.height - 2, box.y + box.height - 2 + hour / 2);
  await events.click({button: 'right'});
  await page.getByRole('button', {name: '削除'}).click();
  const undo = () => page.keyboard.press('Control+z');
  const redo = () => page.keyboard.press('Control+y');
  await undo();
  assert.match(await events.innerText(), /12:30/);
  await undo();
  assert.match(await events.innerText(), /12:00/);
  await undo();
  assert.match(await events.innerText(), /作業/);
  await undo();
  assert.equal(await events.count(), 0);
  await redo();
  await redo();
  await redo();
  assert.match(await events.innerText(), /仕上げ[\s\S]*12:30/);
  await redo();
  assert.equal(await events.count(), 0);
  await undo();
  await page.locator('#next').click();
  await undo();
  assert.equal(await events.count(), 0);
  await page.locator('#prev').click();
  await page.mouse.click(x, y(14));
  await save('確認');
  await redo();
  assert.equal(await events.count(), 2);
  await undo();
  await page.reload();
  assert.equal(await events.count(), 1);
  assert.match(await events.innerText(), /仕上げ/);
});

test('右クリックで高さと刻みを設定し、下端の内側で伸縮する', async t => {
  const {page, grid, x, events, save, drag} = await openCalendar(t);
  async function configure(step) {
    await page.mouse.click(x, 110, {button: 'right'});
    await page.getByRole('button', {name:'設定'}).click();
    await page.locator('#height').fill('120');
    await page.locator('#interval').selectOption(String(step));
    await page.locator('#settings button[type=submit]').click();
  }
  await configure(1);
  await page.reload();
  const box = await grid.boundingBox();
  assert.equal(box.height, 24 * 120);
  await drag(x, box.y + 11 * 120, box.y + 11 * 120 + 62);
  await save('試験');
  assert.match(await events.innerText(), /11:31/);
  for (const step of [5,10,15]) {
    await configure(step);
    const rect = await events.boundingBox();
    const bottom = rect.y + rect.height;
    const cursor = offset => page.evaluate(([x,y]) => globalThis.getComputedStyle(globalThis.document.elementFromPoint(x,y)).cursor,[x,bottom + offset]);
    assert.equal(await cursor(-1), 'ns-resize');
    assert.equal(await cursor(-6), 'ns-resize');
    assert.equal(await cursor(1), 'default');
    await drag(x, bottom - 1, bottom - 1 + step * 2);
    assert.match(await events.innerText(), /11:00/);
  }
  assert.match(await events.innerText(), /12:01/);
  await events.click();
  await save('変更');
  await page.reload();
  assert.match(await events.innerText(), /12:01/);
});

test('ドラッグ中は端に静止しても上下にスクロールし、確定とEscで停止する', async t => {
  const {page, x, y, events, save} = await openCalendar(t);
  const port = page.locator('#scrollport');
  const box = await port.boundingBox();
  const position = () => port.evaluate(el => el.scrollTop);
  async function hold(from, direction) {
    const start = await position();
    await page.mouse.move(x, from);
    await page.mouse.down();
    await page.mouse.move(x, box.y + (direction > 0 ? box.height - 4 : 4));
    await page.waitForFunction(([start, direction]) =>
      (globalThis.document.querySelector('#scrollport').scrollTop - start) * direction > 90,
      [start, direction]);
  }
  async function stopped() {
    const value = await position();
    await page.waitForTimeout(100);
    assert.equal(await position(), value);
  }
  await hold(y(12), 1);
  await page.mouse.up();
  await stopped();
  await save('長い予定');
  assert.ok((await events.boundingBox()).height > box.y + box.height - y(12) + 60);
  await hold((await events.boundingBox()).y + 2, -1);
  await page.keyboard.press('Escape');
  await stopped();
  await page.mouse.up();
  assert.match(await events.innerText(), /12:00/);
  await hold((await events.boundingBox()).y + 30, 1);
  await page.mouse.up();
  await stopped();
  assert.doesNotMatch(await events.innerText(), /12:00/);
});

test('手入力は1分単位で、移動と伸縮は元の時刻から15分刻み', async t => {
  const {page, x, y, hour, events, drag, save} = await openCalendar(t);
  await page.mouse.click(x, y(10));
  await page.locator('#start-input').fill('10:07');
  await page.locator('#end-input').fill('10:43');
  await save('打合せ');
  await events.click();
  await page.locator('#end-input').fill('10:44');
  await save('打合せ');
  await drag(x, y(10.5), y(10.76));
  assert.match(await events.innerText(), /10:22 – 10:59/);
  const box = await events.boundingBox();
  const edge = box.y + box.height - 2;
  await drag(x, edge, edge + hour / 4);
  await page.reload();
  assert.match(await events.innerText(), /10:22 – 11:14/);
});
