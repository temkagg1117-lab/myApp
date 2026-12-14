import test from 'node:test';
import assert from 'node:assert/strict';
import {createMeetingApp, audioExtension, MAX_AUDIO_BYTES} from '../index.js';

async function start(app) {
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  return {server, base: `http://127.0.0.1:${server.address().port}`};
}

test('audio extension allowlist', () => {
  assert.equal(audioExtension('Meeting.M4A'), 'm4a');
  assert.equal(audioExtension('meeting.exe'), null);
  assert.equal(MAX_AUDIO_BYTES, 24_000_000);
});

test('health endpoint and consent requirement', async () => {
  const {server, base} = await start(createMeetingApp({apiKey: 'test'}));
  try {
    const health = await (await fetch(`${base}/health`)).json();
    assert.equal(health.status, 'ok');
    const form = new FormData();
    form.append('audio', new Blob(['fake-audio'], {type: 'audio/mp4'}), 'meeting.m4a');
    const response = await fetch(`${base}/api/meeting/transcribe`, {method: 'POST', body: form});
    assert.equal(response.status, 400);
    assert.match((await response.json()).error, /зөвшөөрөл/);
  } finally {server.close();}
});

test('STT + structured cleanup + JSON response (mock provider)', async () => {
  const seen = [];
  const provider = async (url, options) => {
    seen.push({url, options});
    if (url.endsWith('/audio/transcriptions')) {
      assert.equal(options.body.get('language'), 'mn');
      assert.equal(options.body.get('model'), 'whisper-1');
      return Response.json({text: 'өнөөдөр бид төсөв баталлаа ирэх мягмар тайлан өгнө'});
    }
    assert.ok(url.endsWith('/chat/completions'));
    return Response.json({choices: [{message: {content: JSON.stringify({
      cleanText: 'Өнөөдөр бид төсөв баталлаа. Ирэх мягмар гарагт тайлан өгнө.',
      minutesText: 'ХУРЛЫН ТЭМДЭГЛЭЛ\nШийдвэр: Төсөв баталсан.\nХийх ажил: Тайлан өгөх.',
    })}}]});
  };
  const {server, base} = await start(createMeetingApp({apiKey: 'test', fetchImpl: provider}));
  try {
    const form = new FormData();
    form.append('audio', new Blob(['fake-audio'], {type: 'audio/mp4'}), 'meeting.m4a');
    form.append('consent', 'true');
    form.append('language', 'mn');
    const response = await fetch(`${base}/api/meeting/transcribe`, {method: 'POST', body: form});
    assert.equal(response.status, 200);
    const result = await response.json();
    assert.equal(result.rawText, 'өнөөдөр бид төсөв баталлаа ирэх мягмар тайлан өгнө');
    assert.match(result.cleanText, /Өнөөдөр/);
    assert.match(result.minutesText, /ХУРЛЫН ТЭМДЭГЛЭЛ/);
    assert.equal(result.warning, null);
    assert.equal(seen.length, 2);
  } finally {server.close();}
});

test('cleanup failure returns raw transcript and warning (not fabricated minutes)', async () => {
  const provider = async (url) => url.endsWith('/audio/transcriptions')
    ? Response.json({text: 'эх бичвэр'}) : Response.json({choices: [{message: {content: '{}'}}]});
  const {server, base} = await start(createMeetingApp({apiKey: 'test', fetchImpl: provider}));
  try {
    const form = new FormData();
    form.append('audio', new Blob(['fake-audio'], {type: 'audio/mp4'}), 'meeting.m4a');
    form.append('consent', 'true');
    const response = await fetch(`${base}/api/meeting/transcribe`, {method: 'POST', body: form});
    const result = await response.json();
    assert.equal(result.cleanText, result.rawText);
    assert.equal(result.minutesText, '');
    assert.match(result.warning, /амжилтгүй/);
  } finally {server.close();}
});

test('token is checked before upload', async () => {
  const {server, base} = await start(createMeetingApp({apiKey: 'test', accessToken: 'secret'}));
  try {
    const response = await fetch(`${base}/api/meeting/transcribe`, {method: 'POST'});
    assert.equal(response.status, 401);
  } finally {server.close();}
});
