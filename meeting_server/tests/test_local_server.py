from fastapi.testclient import TestClient
from local_server import create_app, MAX_AUDIO_BYTES


def stub_transcriber(path, language):
    assert path.exists()
    assert language in ('mn', 'en', 'auto')
    return [
        {'start': 0, 'end': 2, 'text': 'Өнөөдрийн хурлаар төсвийг баталлаа.'},
        {'start': 5, 'end': 8, 'text': 'Ирэх мягмар гарагт тайлан бэлтгэхээр шийдлээ.'},
    ]


def post(client, consent='true', filename='meeting.m4a', audio=b'fake', language='mn', token=None):
    return client.post('/api/meeting/transcribe', data={'consent': consent, 'language': language},
                       files={'audio': (filename, audio, 'audio/mp4')},
                       headers={'X-VoiceFlow-Token': token} if token else {})


def test_health_does_not_require_download(monkeypatch):
    monkeypatch.setenv('CLEANUP_MODE', 'rules')
    with TestClient(create_app(transcriber=stub_transcriber)) as client:
        result = client.get('/health')
        assert result.status_code == 200
        assert result.json()['backend'] == 'faster-whisper-local'
        assert result.json()['service'] == 'meeting-transcription'


def test_same_flutter_json_contract(monkeypatch):
    monkeypatch.setenv('CLEANUP_MODE', 'rules')
    monkeypatch.delenv('MEETING_API_TOKEN', raising=False)
    with TestClient(create_app(transcriber=stub_transcriber)) as client:
        response = post(client)
        assert response.status_code == 200, response.text
        body = response.json()
        assert set(body) == {'rawText', 'cleanText', 'minutesText', 'warning'}
        assert 'төсвийг баталлаа' in body['rawText']
        assert '\n\n' in body['cleanText']
        assert 'ХУРЛЫН ТЭМДЭГЛЭЛ' in body['minutesText']
        assert 'тайлан бэлтгэхээр' in body['minutesText']
        assert body['warning']


def test_consent_required(monkeypatch):
    monkeypatch.delenv('MEETING_API_TOKEN', raising=False)
    with TestClient(create_app(transcriber=stub_transcriber)) as client:
        r = post(client, consent='false')
        assert r.status_code == 400
        assert 'зөвшөөрөл' in r.json()['error']


def test_token_and_file_validation(monkeypatch):
    monkeypatch.setenv('MEETING_API_TOKEN', 'secret-test')
    with TestClient(create_app(transcriber=stub_transcriber)) as client:
        assert post(client).status_code == 401
        assert post(client, token='secret-test', filename='virus.exe').status_code == 400
        assert post(client, token='secret-test', audio=b'').status_code == 400
        assert post(client, token='secret-test', language='fr').status_code == 400
        assert post(client, token='secret-test', audio=b'x'*(MAX_AUDIO_BYTES+1)).status_code == 413


def test_empty_audio_transcript(monkeypatch):
    monkeypatch.delenv('MEETING_API_TOKEN', raising=False)
    with TestClient(create_app(transcriber=lambda *_: [])) as client:
        assert post(client).status_code == 422


def test_transcriber_error_is_safe(monkeypatch):
    monkeypatch.delenv('MEETING_API_TOKEN', raising=False)
    def broken(*_):
        raise RuntimeError('secret internal detail')
    with TestClient(create_app(transcriber=broken)) as client:
        r = post(client)
        assert r.status_code == 503
        assert 'secret' not in r.text
