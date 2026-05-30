const express = require('express');
const cors = require('cors');
const admin = require('firebase-admin');

const app = express();
const PORT = process.env.PORT || 8080;

app.use(cors());
app.use(express.json());

if (admin.apps.length === 0) {
  admin.initializeApp({
    credential: admin.credential.applicationDefault(),
  });
}

const db = admin.firestore();
const entriesCollection = db.collection('diary_entries');

app.get('/health', (req, res) => {
  res.json({ status: 'ok' });
});

app.get('/api/entries', async (req, res) => {
  try {
    const snapshot = await entriesCollection.orderBy('createdAt', 'desc').get();
    const entries = snapshot.docs.map(doc => ({ id: doc.id, ...doc.data() }));
    res.json(entries);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.post('/api/entries', async (req, res) => {
  try {
    const { title, content, mood, isFavorite, createdAt } = req.body;
    const doc = await entriesCollection.add({
      title,
      content,
      mood,
      isFavorite: isFavorite || false,
      createdAt: createdAt || new Date().toISOString(),
      updatedAt: new Date().toISOString(),
    });
    res.status(201).json({ id: doc.id });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.put('/api/entries/:id', async (req, res) => {
  try {
    const { title, content, mood, isFavorite } = req.body;
    await entriesCollection.doc(req.params.id).update({
      ...(title !== undefined && { title }),
      ...(content !== undefined && { content }),
      ...(mood !== undefined && { mood }),
      ...(isFavorite !== undefined && { isFavorite }),
      updatedAt: new Date().toISOString(),
    });
    res.json({ success: true });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.delete('/api/entries/:id', async (req, res) => {
  try {
    await entriesCollection.doc(req.params.id).delete();
    res.json({ success: true });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.listen(PORT, () => {
  console.log(`Server running on port ${PORT}`);
});
