import 'dotenv/config';
import express from 'express';
import multer from 'multer';
import admin from 'firebase-admin';

// Optional backend. Never place the ElevenLabs secret or Firebase Admin
// service account in Flutter or check them into Git.
if (!process.env.ELEVENLABS_API_KEY || !process.env.FIREBASE_PROJECT_ID) {
  throw new Error('Set ELEVENLABS_API_KEY and FIREBASE_PROJECT_ID in your server environment.');
}
admin.initializeApp({credential: admin.credential.applicationDefault(),
  projectId: process.env.FIREBASE_PROJECT_ID});
const db = admin.firestore();
const api = express();
api.disable('x-powered-by');
api.use(express.json({limit: '32kb'}));
const upload = multer({storage: multer.memoryStorage(), limits: {fileSize: 8 * 1024 * 1024},
  fileFilter: (req, file, next) => {
    if (!['audio/mp4', 'audio/m4a', 'audio/x-m4a', 'audio/mpeg', 'audio/wav',
      'audio/aac', 'application/octet-stream'].includes(file.mimetype)) {
      return next(new Error('Audio file format unsupported.'));
    }
    next(null, true);
  }});

const accessTimes = new Map();
async function authenticate(req, res, next) {
  try {
    const header = req.headers.authorization || '';
    if (!header.startsWith('Bearer ')) return res.status(401).json({error: 'Sign in required'});
    const decoded = await admin.auth().verifyIdToken(header.slice(7), true);
    req.uid = decoded.uid;
    const key = decoded.uid + ':' + new Date().toISOString().slice(0, 13);
    const used = (accessTimes.get(key) || 0) + 1;
    accessTimes.set(key, used);
    if (used > 40) return res.status(429).json({error: 'Hourly request limit reached'});
    next();
  } catch (_) { return res.status(401).json({error: 'Unauthorized'}); }
}

async function provider(path, options = {}) {
  const response = await fetch('https://api.elevenlabs.io/v1' + path, {
    ...options, headers: {'xi-api-key': process.env.ELEVENLABS_API_KEY,
      ...options.headers}, signal: AbortSignal.timeout(60000),
  });
  if (!response.ok) {
    const message = (await response.text()).slice(0, 1000);
    throw new Error(`Voice provider returned ${response.status}: ${message}`);
  }
  return response;
}

api.get('/health', (_req, res) => res.json({status: 'ok'}));
api.use('/api', authenticate);

api.get('/api/voices', async (req, res) => {
  try {
    const snapshot = await db.collection('users').doc(req.uid).collection('voice_profiles').get();
    res.json({voices: snapshot.docs.map(d => ({id: d.id, name: d.data().name}))});
  } catch (_) { res.status(500).json({error: 'Cannot load voices'}); }
});

api.post('/api/voices', upload.single('audio'), async (req, res) => {
  try {
    if (req.body.consent !== 'true' || req.body.isOwnVoice !== 'true') {
      return res.status(400).json({error: 'Explicit own-voice consent is required'});
    }
    if (!req.file) return res.status(400).json({error: 'Missing audio file'});
    const name = (req.body.name || '').toString().trim().slice(0, 80);
    if (!name) return res.status(400).json({error: 'Missing voice name'});
    const form = new FormData();
    form.append('name', name);
    form.append('description', 'VoiceFlow AI: user-submitted own voice with explicit consent');
    form.append('files', new Blob([req.file.buffer], {type: req.file.mimetype || 'audio/mp4'}),
      req.file.originalname || 'recording.m4a');
    const response = await provider('/voices/add', {method: 'POST', body: form});
    const data = await response.json();
    if (!data.voice_id) return res.status(502).json({error: 'Provider did not return a voice ID'});
    await db.collection('users').doc(req.uid).collection('voice_profiles').doc(data.voice_id).set({
      name, createdAt: admin.firestore.FieldValue.serverTimestamp(),
      consentAt: admin.firestore.FieldValue.serverTimestamp(), provider: 'elevenlabs'});
    res.json({id: data.voice_id, name});
  } catch (e) { res.status(502).json({error: String(e.message || e).slice(0, 300)}); }
});

api.post('/api/tts', async (req, res) => {
  try {
    const {text, voiceId} = req.body;
    if (typeof text !== 'string' || !text.trim() || text.length > 4000 ||
        typeof voiceId !== 'string' || !/^[a-zA-Z0-9]+$/.test(voiceId)) {
      return res.status(400).json({error: 'Invalid text or voice ID'});
    }
    const doc = await db.collection('users').doc(req.uid).collection('voice_profiles').doc(voiceId).get();
    if (!doc.exists) return res.status(403).json({error: 'This voice does not belong to you'});
    const response = await provider('/text-to-speech/' + voiceId, {
      method: 'POST', headers: {'Content-Type': 'application/json', 'Accept': 'audio/mpeg'},
      body: JSON.stringify({text, model_id: 'eleven_multilingual_v2'})});
    const bytes = Buffer.from(await response.arrayBuffer());
    res.type('audio/mpeg').send(bytes);
  } catch (e) { res.status(502).json({error: String(e.message || e).slice(0, 300)}); }
});

api.delete('/api/voices/:voiceId', async (req, res) => {
  try {
    const voiceId = req.params.voiceId;
    if (!/^[a-zA-Z0-9]+$/.test(voiceId)) return res.status(400).json({error: 'Invalid ID'});
    const doc = db.collection('users').doc(req.uid).collection('voice_profiles').doc(voiceId);
    if (!(await doc.get()).exists) return res.status(404).json({error: 'Not found'});
    await provider('/voices/' + voiceId, {method: 'DELETE'});
    await doc.delete();
    res.json({ok: true});
  } catch (e) { res.status(502).json({error: String(e.message || e).slice(0, 300)}); }
});

api.use((error, _req, res, _next) => res.status(400).json({error: error.message || 'Invalid request'}));
api.listen(Number(process.env.PORT) || 8080, '0.0.0.0', () =>
  process.stdout.write('VoiceFlow optional API running\n'));
